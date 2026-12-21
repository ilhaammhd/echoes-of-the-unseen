extends Node
## Server-authoritative hidden role assignment and asymmetric psychological clue generator.
##
## Deception integrity guarantees:
## - Hidden roles live exclusively in `_server_roles` on the host and are delivered privately
##   via `rpc_id(peer_id, ...)`. No client ever receives another player's role before Outcome.
## - Room anomalies (flickers, mirror ripples, radio bursts) are DECOUPLED from prop
##   interaction timing: tampering queues a delayed, unattributed anomaly and the host also
##   emits occasional decoy ambient anomalies so actors cannot be fingerprinted from effects.
## - Protector shielding is validated on the server to Discussion/Voting phases only.

signal private_role_assigned(role_id: String, role_title: String, instructions: String)
signal private_clue_received(target_id: String, clue_text: String, is_unsettling: bool)
signal shield_confirmed(target_peer_id: int, target_name: String)
signal shield_rejected(reason: String)

const ROLE_OBSERVER := "OBSERVER"
const ROLE_WITNESS := "WITNESS"
const ROLE_MANIPULATOR := "MANIPULATOR"
const ROLE_PROTECTOR := "PROTECTOR"
const ROLE_UNKNOWN := "UNKNOWN"

var role_definitions: Dictionary = {
	ROLE_OBSERVER: {
		"title": "Observer",
		"alignment": "INVESTIGATOR",
		"instructions": "Inspect objects to see touch counts and tampering traces. As room tension rises from tampered props, perceptual blur can invert a reading. Cross-check with others to expose the Manipulator."
	},
	ROLE_WITNESS: {
		"title": "Witness",
		"alignment": "INVESTIGATOR",
		"instructions": "Gather authentic fragments of the 03:17 incident. If the Manipulator tampers with an object before you inspect it, your clue from that object will be falsified."
	},
	ROLE_MANIPULATOR: {
		"title": "Manipulator",
		"alignment": "DECEPTION",
		"instructions": "Inspecting an object secretly plants a false echo framing another sleeper and builds delayed anomaly tension. Cast doubt during Discussion and survive the vote."
	},
	ROLE_PROTECTOR: {
		"title": "Protector",
		"alignment": "INVESTIGATOR",
		"instructions": "Inspecting a tampered object purges its false echo. During Discussion or Voting, you may secretly shield one player to absorb one vote against them."
	},
	ROLE_UNKNOWN: {
		"title": "Unknown",
		"alignment": "UNCERTAIN",
		"instructions": "Your memory is fractured and your clues contradict the room. Inspect at least 2 distinct objects to anchor your memory and survive the vote to claim an Unknown survival bonus."
	}
}

# Client-local private knowledge ONLY
var my_role_id: String = ""
var my_role_title: String = ""
var my_role_instructions: String = ""
var my_clue_history: Array[String] = []
var my_shield_used: bool = false

# Host-only authoritative secret state
var _server_roles: Dictionary = {} # int peer_id -> String role_id
var _server_prop_state: Dictionary = {} # String target_id -> Dictionary
var _server_player_inspected: Dictionary = {} # int peer_id -> Array[String]
var _server_protector_shields: Dictionary = {} # int protector_id -> int target_peer_id
var _server_rng := RandomNumberGenerator.new()

const PROP_AUTHENTIC_CLUES: Dictionary = {
	"phone": "Telephone Log: Incoming line stayed open from inside Room 404 at 03:17.",
	"mirror": "Mirror Backing: Silvering intact; fingerprints match someone standing near the desk.",
	"journal": "Journal Entry: 'Only one voice in this room is fabricating contradictions.'",
	"clock": "Wall Clock: Escapement jammed deliberately at 03:17.",
	"radio": "Tube Radio: Carrier wave locked to 104.4 MHz — clean magnetic tape.",
	"photograph": "Torn Photograph: Back inscription confirms 03:17 and 104.4 MHz match."
}

func _ready() -> void:
	_server_rng.randomize()

func register_custom_role(role_id: String, title: String, alignment: String, instructions: String) -> void:
	role_definitions[role_id] = {
		"title": title,
		"alignment": alignment,
		"instructions": instructions
	}

func clear_role_state() -> void:
	my_role_id = ""
	my_role_title = ""
	my_role_instructions = ""
	my_clue_history.clear()
	my_shield_used = false
	_server_roles.clear()
	_server_prop_state.clear()
	_server_player_inspected.clear()
	_server_protector_shields.clear()

func server_forget_peer(peer_id: int) -> void:
	if not NetworkManager.is_host():
		return
	_server_protector_shields.erase(peer_id)

func server_assign_roles(peer_ids: Array[int], optional_seed: int = 0) -> void:
	if not NetworkManager.is_host():
		return
	_server_roles.clear()
	_server_prop_state.clear()
	_server_player_inspected.clear()
	_server_protector_shields.clear()

	if optional_seed != 0:
		_server_rng.seed = optional_seed
	else:
		_server_rng.randomize()

	for prop_id in PROP_AUTHENTIC_CLUES.keys():
		_server_prop_state[prop_id] = {
			"tampered": false,
			"decoy_name": "",
			"touch_count": 0,
			"last_actor_id": 0
		}

	var shuffled_peers: Array[int] = peer_ids.duplicate()
	_shuffle_ints(shuffled_peers)

	var secondary_pool: Array[String] = [ROLE_OBSERVER, ROLE_WITNESS, ROLE_PROTECTOR, ROLE_UNKNOWN]
	_shuffle_strings(secondary_pool)

	for i in range(shuffled_peers.size()):
		var pid: int = shuffled_peers[i]
		var assigned: String = ROLE_MANIPULATOR if i == 0 else secondary_pool[(i - 1) % secondary_pool.size()]
		_server_roles[pid] = assigned
		_server_player_inspected[pid] = []

	for pid in peer_ids:
		var r_id: String = _server_roles[pid]
		var def: Dictionary = role_definitions.get(r_id, {})
		var title := str(def.get("title", r_id))
		var instr := str(def.get("instructions", ""))
		if pid == 1:
			_apply_local_private_role(r_id, title, instr)
		else:
			_rpc_deliver_private_role.rpc_id(pid, r_id, title, instr)

func server_get_role(peer_id: int) -> String:
	return str(_server_roles.get(peer_id, "")) if NetworkManager.is_host() else ""

func server_get_manipulator_id() -> int:
	if not NetworkManager.is_host():
		return 0
	for pid in _server_roles.keys():
		if _server_roles[pid] == ROLE_MANIPULATOR:
			return int(pid)
	return 0

func server_get_tampered_count() -> int:
	var count := 0
	for pstate in _server_prop_state.values():
		if bool((pstate as Dictionary).get("tampered", false)):
			count += 1
	return count

func server_get_all_roles_for_reveal() -> Dictionary:
	if not NetworkManager.is_host():
		return {}
	var reveal: Dictionary = {}
	for pid in _server_roles.keys():
		var r_id: String = _server_roles[pid]
		var def: Dictionary = role_definitions.get(r_id, {})
		var inspected: Array = _server_player_inspected.get(pid, [])
		reveal[pid] = {
			"role_id": r_id,
			"title": str(def.get("title", r_id)),
			"alignment": str(def.get("alignment", "")),
			"inspected_count": inspected.size()
		}
	return reveal

func server_get_shielded_targets() -> Dictionary:
	var counts: Dictionary = {}
	for target_id in _server_protector_shields.values():
		var tid := int(target_id)
		counts[tid] = int(counts.get(tid, 0)) + 1
	return counts

func request_protector_shield(target_peer_id: int) -> void:
	if not NetworkManager.has_active_connection() or my_role_id != ROLE_PROTECTOR or my_shield_used:
		return
	if VotingManager.current_phase not in [VotingManager.Phase.DISCUSSION, VotingManager.Phase.VOTING]:
		shield_rejected.emit("Shield can only be used during Discussion or Voting.")
		return
	if multiplayer.is_server():
		_server_apply_shield(1, target_peer_id)
	else:
		_rpc_request_protector_shield.rpc_id(1, target_peer_id)

## Resolves an object interaction on the host and privately delivers the resulting clue.
## Returns {"clue": String, "unsettling": bool, "queue_delayed_anomaly": String}.
func server_process_interaction(peer_id: int, target_id: String) -> Dictionary:
	if not NetworkManager.is_host():
		return {}
	if not _server_prop_state.has(target_id):
		return {"clue": "Nothing unusual.", "unsettling": false, "queue_delayed_anomaly": ""}

	var role := server_get_role(peer_id)
	var pstate: Dictionary = _server_prop_state[target_id]
	pstate["touch_count"] = int(pstate.get("touch_count", 0)) + 1
	var prev_actor_id := int(pstate.get("last_actor_id", 0))
	pstate["last_actor_id"] = peer_id

	var inspected: Array = _server_player_inspected.get(peer_id, [])
	if not inspected.has(target_id):
		inspected.append(target_id)
		_server_player_inspected[peer_id] = inspected

	var clue := ""
	var unsettling := false
	var queued_anomaly := ""

	match role:
		ROLE_MANIPULATOR:
			pstate["tampered"] = true
			pstate["decoy_name"] = _pick_decoy_name(peer_id)
			unsettling = true
			var anomalies: Array[String] = ["flicker", "mirror_ripple", "radio_burst"]
			queued_anomaly = anomalies[_server_rng.randi_range(0, anomalies.size() - 1)]
			clue = "[DECEPTION] False echo planted in %s framing '%s'." % [target_id.to_upper(), str(pstate["decoy_name"])]

		ROLE_PROTECTOR:
			if bool(pstate.get("tampered", false)):
				pstate["tampered"] = false
				pstate["decoy_name"] = ""
				clue = "[PROTECTOR] You detected and purged a fabricated echo from the %s." % target_id.to_upper()
			else:
				clue = "%s (Verified untampered.)" % str(PROP_AUTHENTIC_CLUES.get(target_id, ""))

		ROLE_OBSERVER:
			var touches := int(pstate.get("touch_count", 1))
			var tampered := bool(pstate.get("tampered", false))
			# Tension-scaled perceptual blur: 0% at 0 tampered props, 10% at 1, up to 35% at 3+.
			var blur_chance := clampf(float(server_get_tampered_count()) * 0.10, 0.0, 0.35)
			var blurred := tampered and (_server_rng.randf() < blur_chance)
			var reported_state := (not tampered) if blurred else tampered
			if reported_state:
				unsettling = true
				clue = "[OBSERVER] %s examined %d time(s). ANOMALY RESIDUE DETECTED — someone altered this object." % [target_id.to_upper(), touches]
			else:
				var prev_str := (" Last touched by %s." % LobbyManager.get_player_name(prev_actor_id)) if prev_actor_id > 0 and prev_actor_id != peer_id else ""
				clue = "[OBSERVER] %s examined %d time(s). Surface appears undisturbed.%s" % [target_id.to_upper(), touches, prev_str]

		ROLE_UNKNOWN:
			unsettling = true
			var other_name := _pick_decoy_name(peer_id)
			clue = "[UNKNOWN] Contradictory memory on %s: clock reads 07:13 instead of 03:17, and you hear %s whispering your name. (Anchored %d/2)" % [target_id.to_upper(), other_name, inspected.size()]

		_:
			if bool(pstate.get("tampered", false)):
				unsettling = true
				var decoy := str(pstate.get("decoy_name", "someone nearby"))
				clue = "[ALTERED FRAGMENT?] %s suggests the recording started at 04:04 — and bears traces linked to %s." % [target_id.to_upper(), decoy]
			else:
				clue = str(PROP_AUTHENTIC_CLUES.get(target_id, "Authentic trace verified."))

	_server_prop_state[target_id] = pstate

	if peer_id == 1:
		_deliver_local_clue(target_id, clue, unsettling)
	else:
		_rpc_deliver_private_clue.rpc_id(peer_id, target_id, clue, unsettling)

	return {"clue": clue, "unsettling": unsettling, "queue_delayed_anomaly": queued_anomaly}

func server_pick_ambient_anomaly() -> String:
	var anomalies: Array[String] = ["flicker", "mirror_ripple", "radio_burst"]
	return anomalies[_server_rng.randi_range(0, anomalies.size() - 1)]

func _pick_decoy_name(exclude_peer_id: int) -> String:
	var candidates: Array[String] = []
	for pid in LobbyManager.get_sorted_peer_ids():
		if pid != exclude_peer_id:
			candidates.append(LobbyManager.get_player_name(pid))
	if candidates.is_empty():
		return "an unseen figure"
	return candidates[_server_rng.randi_range(0, candidates.size() - 1)]

func _shuffle_ints(arr: Array[int]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _server_rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

func _shuffle_strings(arr: Array[String]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _server_rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

func _apply_local_private_role(role_id: String, title: String, instructions: String) -> void:
	my_role_id = role_id
	my_role_title = title
	my_role_instructions = instructions
	my_clue_history.clear()
	my_shield_used = false
	private_role_assigned.emit(my_role_id, my_role_title, my_role_instructions)

func _deliver_local_clue(target_id: String, clue_text: String, unsettling: bool) -> void:
	my_clue_history.append(clue_text)
	private_clue_received.emit(target_id, clue_text, unsettling)

func _server_apply_shield(protector_id: int, target_id: int) -> void:
	if _server_roles.get(protector_id, "") != ROLE_PROTECTOR:
		return
	if VotingManager.current_phase not in [VotingManager.Phase.DISCUSSION, VotingManager.Phase.VOTING]:
		_notify_shield_rejected(protector_id, "Shield is only active during Discussion or Voting.")
		return
	if _server_protector_shields.has(protector_id):
		_notify_shield_rejected(protector_id, "You have already used your shield this round.")
		return
	if not LobbyManager.players.has(target_id) or target_id == protector_id:
		_notify_shield_rejected(protector_id, "Choose another connected player to shield.")
		return
	_server_protector_shields[protector_id] = target_id
	var tname := LobbyManager.get_player_name(target_id)
	if protector_id == 1:
		my_shield_used = true
		shield_confirmed.emit(target_id, tname)
	else:
		_rpc_confirm_shield.rpc_id(protector_id, target_id, tname)

func _notify_shield_rejected(peer_id: int, reason: String) -> void:
	if peer_id == 1:
		shield_rejected.emit(reason)
	else:
		_rpc_shield_rejected.rpc_id(peer_id, reason)

@rpc("authority", "call_remote", "reliable")
func _rpc_deliver_private_role(role_id: String, title: String, instructions: String) -> void:
	_apply_local_private_role(role_id, title, instructions)

@rpc("authority", "call_remote", "reliable")
func _rpc_deliver_private_clue(target_id: String, clue_text: String, unsettling: bool) -> void:
	_deliver_local_clue(target_id, clue_text, unsettling)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_protector_shield(target_peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	_server_apply_shield(multiplayer.get_remote_sender_id(), target_peer_id)

@rpc("authority", "call_remote", "reliable")
func _rpc_confirm_shield(target_peer_id: int, target_name: String) -> void:
	my_shield_used = true
	shield_confirmed.emit(target_peer_id, target_name)

@rpc("authority", "call_remote", "reliable")
func _rpc_shield_rejected(reason: String) -> void:
	shield_rejected.emit(reason)
