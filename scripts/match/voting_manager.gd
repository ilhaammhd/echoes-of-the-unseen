extends Node
## Server-authoritative round state machine for one complete deception round:
## INVESTIGATION -> DISCUSSION (with accusations & chat) -> VOTING -> OUTCOME
##
## Hardening:
## - Broadcasts go only to registered peers via NetBroadcast.
## - Discussion messages and accusations are rate-limited per peer on the host.
## - Self-votes are rejected; `local_has_voted` only locks after server acknowledgement.
## - Rematch resets room & player spawn positions via `round_restarted`.

enum Phase {
	INACTIVE = 0,
	INVESTIGATION = 1,
	DISCUSSION = 2,
	VOTING = 3,
	OUTCOME = 4
}

signal phase_changed(new_phase: int, time_remaining: int, headline: String)
signal timer_ticked(time_remaining: int)
signal discussion_message_added(sender_name: String, message: String, is_accusation: bool)
signal vote_progress_updated(votes_cast: int, total_eligible: int)
signal local_vote_confirmed(suspect_peer_id: int)
signal vote_rejected(reason: String)
signal outcome_revealed(result_data: Dictionary)
signal round_restarted

const INVESTIGATION_SECONDS: int = 75
const DISCUSSION_SECONDS: int = 45
const VOTING_SECONDS: int = 35
const MAX_CHAT_LEN: int = 200
const MAX_DISCUSSION_LOG: int = 120

var current_phase: int = Phase.INACTIVE
var phase_time_left: int = 0
var local_has_voted: bool = false
var last_outcome: Dictionary = {}
var discussion_log: Array[Dictionary] = []

# Host-only authoritative state
var _server_timer_accum: float = 0.0
var _server_interactions_count: int = 0
var _server_distinct_actors: Dictionary = {} # peer_id -> true
var _server_votes: Dictionary = {} # int voter_id -> int suspect_id (0 = skip)
var _server_accusations: Array[Dictionary] = []
var _chat_limiter := RateLimiter.new(4, 5.0)
var _accuse_limiter := RateLimiter.new(2, 8.0)

func clear_voting_state() -> void:
	current_phase = Phase.INACTIVE
	phase_time_left = 0
	local_has_voted = false
	last_outcome.clear()
	discussion_log.clear()
	_server_votes.clear()
	_server_accusations.clear()
	_server_interactions_count = 0
	_server_distinct_actors.clear()
	_chat_limiter.clear()
	_accuse_limiter.clear()

func server_initialize_round(_peer_ids: Array[int]) -> void:
	if not NetworkManager.is_host():
		return
	_server_interactions_count = 0
	_server_distinct_actors.clear()
	_server_votes.clear()
	_server_accusations.clear()
	discussion_log.clear()
	last_outcome.clear()
	_chat_limiter.clear()
	_accuse_limiter.clear()
	_server_set_phase(Phase.INVESTIGATION, INVESTIGATION_SECONDS, "Investigate Room 404 objects (E). Gather clues or approach the Door to convene Discussion.")

func server_record_prop_interaction(actor_peer_id: int) -> void:
	if not NetworkManager.is_host():
		return
	_server_interactions_count += 1
	_server_distinct_actors[actor_peer_id] = true

func server_try_trigger_discussion_from_door(caller_peer_id: int) -> String:
	if not NetworkManager.is_host():
		return ""
	if current_phase != Phase.INVESTIGATION:
		return "Council phase is already active."
	if _server_interactions_count < 2:
		return "Examine at least two objects in Room 404 before convening Discussion at the threshold."
	var caller_name := LobbyManager.get_player_name(caller_peer_id)
	_server_set_phase(Phase.DISCUSSION, DISCUSSION_SECONDS, "%s convened a Discussion at the Room 404 threshold. Compare clues and make accusations." % caller_name)
	return ""

func request_advance_to_voting() -> void:
	if not NetworkManager.is_host() or current_phase != Phase.DISCUSSION:
		return
	_server_set_phase(Phase.VOTING, VOTING_SECONDS, "Voting has begun. Cast your secret ballot for who you believe is the Manipulator.")

func request_send_discussion(text: String) -> void:
	if not NetworkManager.has_active_connection():
		return
	var cleaned := _sanitize_chat(text)
	if cleaned.is_empty():
		return
	if multiplayer.is_server():
		_server_handle_chat(1, cleaned)
	else:
		_rpc_submit_discussion.rpc_id(1, cleaned)

func request_accuse_player(suspect_peer_id: int) -> void:
	if not NetworkManager.has_active_connection():
		return
	if current_phase not in [Phase.DISCUSSION, Phase.VOTING]:
		return
	if multiplayer.is_server():
		_server_handle_accusation(1, suspect_peer_id)
	else:
		_rpc_submit_accusation.rpc_id(1, suspect_peer_id)

func request_cast_vote(suspect_peer_id: int) -> void:
	if not NetworkManager.has_active_connection() or current_phase != Phase.VOTING or local_has_voted:
		return
	if suspect_peer_id == NetworkManager.get_local_peer_id():
		vote_rejected.emit("You cannot vote for yourself.")
		return
	if multiplayer.is_server():
		_server_record_vote(1, suspect_peer_id)
	else:
		_rpc_submit_vote.rpc_id(1, suspect_peer_id)

func host_restart_round() -> void:
	if not NetworkManager.is_host() or current_phase != Phase.OUTCOME:
		return
	var peer_ids := LobbyManager.get_sorted_peer_ids()
	if peer_ids.size() < 2:
		return
	LobbyManager.match_seed = LobbyManager._choose_match_seed()
	RoleManager.server_assign_roles(peer_ids, LobbyManager.match_seed)
	NetBroadcast.to_registered(self, &"_rpc_round_restarted", [], true)
	server_initialize_round(peer_ids)

func server_handle_player_disconnected(peer_id: int, player_name: String) -> void:
	if not NetworkManager.is_host() or current_phase in [Phase.INACTIVE, Phase.OUTCOME]:
		return
	_server_votes.erase(peer_id)
	_chat_limiter.forget(peer_id)
	_accuse_limiter.forget(peer_id)
	NetBroadcast.to_registered(self, &"_rpc_broadcast_discussion", ["SYSTEM", "%s disconnected from the room." % player_name, false], true)

	if LobbyManager.players.size() < 2:
		_server_conclude_round("ABORTED", "Insufficient players remaining in the Wi-Fi session to continue the round.", 0, {})
		return
	if RoleManager.server_get_role(peer_id) == RoleManager.ROLE_MANIPULATOR:
		_server_conclude_round("INVESTIGATORS", "%s (the Manipulator) severed connection and fled Room 404." % player_name, peer_id, {})
		return
	if current_phase == Phase.VOTING:
		_check_all_votes_in()

func _process(delta: float) -> void:
	if not NetworkManager.is_host():
		return
	if current_phase in [Phase.INVESTIGATION, Phase.DISCUSSION, Phase.VOTING]:
		_server_timer_accum += delta
		if _server_timer_accum >= 1.0:
			_server_timer_accum -= 1.0
			phase_time_left = maxi(0, phase_time_left - 1)
			NetBroadcast.to_registered(self, &"_rpc_sync_timer", [phase_time_left], true)
			if phase_time_left <= 0:
				_on_server_phase_expired()

func _on_server_phase_expired() -> void:
	match current_phase:
		Phase.INVESTIGATION:
			_server_set_phase(Phase.DISCUSSION, DISCUSSION_SECONDS, "Time is up. Compare testimonies and challenge contradictions.")
		Phase.DISCUSSION:
			_server_set_phase(Phase.VOTING, VOTING_SECONDS, "Discussion ended. Cast your vote to unmask the Manipulator.")
		Phase.VOTING:
			_server_tally_and_finish()

func _server_set_phase(new_phase: int, duration_sec: int, headline: String) -> void:
	_server_timer_accum = 0.0
	if new_phase == Phase.VOTING:
		_server_votes.clear()
	NetBroadcast.to_registered(self, &"_rpc_sync_phase", [new_phase, duration_sec, headline], true)

static func _sanitize_chat(raw: String) -> String:
	return raw.replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges().substr(0, MAX_CHAT_LEN)

func _server_handle_chat(sender_id: int, raw_message: String) -> void:
	if not LobbyManager.players.has(sender_id):
		return
	if not _chat_limiter.allow(sender_id):
		return
	var cleaned := _sanitize_chat(raw_message)
	if cleaned.is_empty():
		return
	var sname := LobbyManager.get_player_name(sender_id)
	NetBroadcast.to_registered(self, &"_rpc_broadcast_discussion", [sname, cleaned, false], true)

func _server_handle_accusation(accuser_id: int, target_id: int) -> void:
	if current_phase not in [Phase.DISCUSSION, Phase.VOTING]:
		return
	if not LobbyManager.players.has(accuser_id) or not LobbyManager.players.has(target_id) or accuser_id == target_id:
		return
	if not _accuse_limiter.allow(accuser_id):
		return
	var accuser_name := LobbyManager.get_player_name(accuser_id)
	var target_name := LobbyManager.get_player_name(target_id)
	_server_accusations.append({"accuser": accuser_name, "target": target_name})
	NetBroadcast.to_registered(self, &"_rpc_broadcast_discussion", ["ACCUSATION", "%s formally accuses %s of distorting Room 404!" % [accuser_name, target_name], true], true)

func _server_record_vote(voter_id: int, suspect_id: int) -> void:
	if current_phase != Phase.VOTING:
		_send_vote_rejected(voter_id, "Voting is not currently open.")
		return
	if not LobbyManager.players.has(voter_id) or _server_votes.has(voter_id):
		_send_vote_rejected(voter_id, "Your vote has already been recorded.")
		return
	if suspect_id == voter_id:
		_send_vote_rejected(voter_id, "You cannot vote for yourself.")
		return
	if suspect_id != 0 and not LobbyManager.players.has(suspect_id):
		_send_vote_rejected(voter_id, "Invalid vote target.")
		return
	_server_votes[voter_id] = suspect_id
	if voter_id == 1:
		_on_local_vote_accepted(suspect_id)
	else:
		_rpc_vote_accepted.rpc_id(voter_id, suspect_id)
	NetBroadcast.to_registered(self, &"_rpc_sync_vote_progress", [_server_votes.size(), LobbyManager.players.size()], true)
	_check_all_votes_in()

func _send_vote_rejected(peer_id: int, reason: String) -> void:
	if peer_id == 1:
		vote_rejected.emit(reason)
	else:
		_rpc_vote_rejected.rpc_id(peer_id, reason)

func _check_all_votes_in() -> void:
	for pid in LobbyManager.players.keys():
		if not _server_votes.has(int(pid)):
			return
	if LobbyManager.players.size() > 0:
		_server_tally_and_finish()

func _server_tally_and_finish() -> void:
	var raw_counts: Dictionary = {}
	for choice in _server_votes.values():
		var cid := int(choice)
		raw_counts[cid] = int(raw_counts.get(cid, 0)) + 1

	var shields := RoleManager.server_get_shielded_targets()
	for shielded_pid in shields.keys():
		if raw_counts.has(shielded_pid) and int(raw_counts[shielded_pid]) > 0:
			raw_counts[shielded_pid] = maxi(0, int(raw_counts[shielded_pid]) - int(shields[shielded_pid]))

	var top_suspect: int = 0
	var top_votes: int = 0
	var is_tie: bool = false
	for target_var in raw_counts.keys():
		var tid := int(target_var)
		var cnt := int(raw_counts[tid])
		if cnt > top_votes:
			top_votes = cnt
			top_suspect = tid
			is_tie = false
		elif cnt == top_votes and cnt > 0:
			is_tie = true

	var manipulator_id := RoleManager.server_get_manipulator_id()
	if is_tie or top_suspect == 0 or not LobbyManager.players.has(top_suspect):
		_server_conclude_round("MANIPULATOR", "No player received a decisive majority. In the uncertainty, the Manipulator keeps control of Room 404.", 0, raw_counts)
		return

	var accused_name := LobbyManager.get_player_name(top_suspect)
	if top_suspect == manipulator_id:
		_server_conclude_round("INVESTIGATORS", "%s was unmasked as the Manipulator! The fabricated echoes dissolve." % accused_name, top_suspect, raw_counts)
	else:
		_server_conclude_round("MANIPULATOR", "%s was condemned, but they were innocent. The Manipulator deceived the group." % accused_name, top_suspect, raw_counts)

func _server_conclude_round(winner: String, summary: String, condemned_peer_id: int, tally: Dictionary) -> void:
	var roles_reveal := RoleManager.server_get_all_roles_for_reveal()
	var player_summaries: Array[Dictionary] = []
	var unknown_co_winners: Array[String] = []
	for pid in roles_reveal.keys():
		var rinfo: Dictionary = roles_reveal[pid]
		var pname := LobbyManager.get_player_name(int(pid))
		var r_id := str(rinfo.get("role_id", ""))
		var unknown_anchored := (r_id == RoleManager.ROLE_UNKNOWN and int(rinfo.get("inspected_count", 0)) >= 2 and int(pid) != condemned_peer_id)
		if unknown_anchored:
			unknown_co_winners.append(pname)
		player_summaries.append({
			"peer_id": int(pid),
			"name": pname,
			"role_title": str(rinfo.get("title", r_id)),
			"role_id": r_id,
			"votes_received": int(tally.get(int(pid), 0)),
			"unknown_survived": unknown_anchored
		})

	var final_summary := summary
	if not unknown_co_winners.is_empty():
		final_summary += " Unknown survival objective achieved by: %s." % ", ".join(unknown_co_winners)

	var result := {
		"winner": winner,
		"summary": final_summary,
		"condemned_peer_id": condemned_peer_id,
		"players": player_summaries
	}
	NetBroadcast.to_registered(self, &"_rpc_sync_phase", [Phase.OUTCOME, 0, "ROUND COMPLETE — %s OUTCOME" % winner], true)
	NetBroadcast.to_registered(self, &"_rpc_reveal_outcome", [result], true)

func _on_local_vote_accepted(suspect_peer_id: int) -> void:
	local_has_voted = true
	local_vote_confirmed.emit(suspect_peer_id)

# ------------------------------------------------------------------ RPCs

@rpc("authority", "call_local", "reliable")
func _rpc_sync_phase(new_phase: int, duration_sec: int, headline: String) -> void:
	current_phase = new_phase
	phase_time_left = duration_sec
	if new_phase == Phase.VOTING:
		local_has_voted = false
	phase_changed.emit(current_phase, phase_time_left, headline)

@rpc("authority", "call_local", "unreliable_ordered")
func _rpc_sync_timer(seconds_left: int) -> void:
	phase_time_left = seconds_left
	timer_ticked.emit(phase_time_left)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_submit_discussion(message: String) -> void:
	if multiplayer.is_server():
		_server_handle_chat(multiplayer.get_remote_sender_id(), message)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_submit_accusation(suspect_peer_id: int) -> void:
	if multiplayer.is_server():
		_server_handle_accusation(multiplayer.get_remote_sender_id(), suspect_peer_id)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_submit_vote(suspect_peer_id: int) -> void:
	if multiplayer.is_server():
		_server_record_vote(multiplayer.get_remote_sender_id(), suspect_peer_id)

@rpc("authority", "call_remote", "reliable")
func _rpc_vote_accepted(suspect_peer_id: int) -> void:
	_on_local_vote_accepted(suspect_peer_id)

@rpc("authority", "call_remote", "reliable")
func _rpc_vote_rejected(reason: String) -> void:
	vote_rejected.emit(reason)

@rpc("authority", "call_local", "reliable")
func _rpc_broadcast_discussion(sender_name: String, message: String, is_accusation: bool) -> void:
	discussion_log.append({"sender": sender_name, "text": message, "accusation": is_accusation})
	if discussion_log.size() > MAX_DISCUSSION_LOG:
		discussion_log.pop_front()
	discussion_message_added.emit(sender_name, message, is_accusation)

@rpc("authority", "call_local", "reliable")
func _rpc_sync_vote_progress(votes_cast: int, total_eligible: int) -> void:
	vote_progress_updated.emit(votes_cast, total_eligible)

@rpc("authority", "call_local", "reliable")
func _rpc_reveal_outcome(result_data: Dictionary) -> void:
	last_outcome = result_data.duplicate(true)
	outcome_revealed.emit(last_outcome)

@rpc("authority", "call_local", "reliable")
func _rpc_round_restarted() -> void:
	discussion_log.clear()
	last_outcome.clear()
	local_has_voted = false
	round_restarted.emit()
