class_name TrustExperiment
extends RefCounted
## Host-authoritative rules and seeded match generator for "The Trust Experiment"
## (2–5 player local Wi-Fi multiplayer, 7 stages, count-appropriate roles, no early elimination).
##
## Privacy invariant:
## - `generate_match()` lives ONLY on the host.
## - `private_packet_for(match_data, peer_id)` extracts ONLY what that specific peer is
##   authorized to see (their role, private notes, local clock, private cards, separation half).
## - Never sends the full role table or canonical truth to clients until DEBRIEF.

enum Stage {
	INACTIVE = 0,
	ISOLATION = 1,
	REUNION = 2,
	INVESTIGATION = 3,
	MANIPULATION = 4,
	SEPARATION = 5,
	ACCUSATION = 6,
	FINAL_DECISION = 7,
	DEBRIEF = 8
}

const STAGE_NAMES: Dictionary = {
	Stage.ISOLATION: "1. ISOLATION",
	Stage.REUNION: "2. REUNION",
	Stage.INVESTIGATION: "3. INVESTIGATION",
	Stage.MANIPULATION: "4. MANIPULATION",
	Stage.SEPARATION: "5. SEPARATION",
	Stage.ACCUSATION: "6. ACCUSATION",
	Stage.FINAL_DECISION: "7. FINAL DECISION",
	Stage.DEBRIEF: "DEBRIEF"
}

const STAGE_HEADLINES: Dictionary = {
	Stage.ISOLATION: "Read your private notes and verify your isolation symbol check to open the reunion hall.",
	Stage.REUNION: "Compare your local clock observation against the shared mechanical printer counter on the board.",
	Stage.INVESTIGATION: "Inspect Room 404 props and share genuine evidence cards to establish the true counter chronology.",
	Stage.MANIPULATION: "ECHO has intervened. Cross-check provenance seals before trusting any new memo.",
	Stage.SEPARATION: "Relay your zone's serial fragment to authenticate the stop order, then signal READY.",
	Stage.ACCUSATION: "Vote for the theory supported by independent evidence (optional: nominate suspected Manipulator).",
	Stage.FINAL_DECISION: "Vote on the archive's fate: Preserve Independent Record, Escape, or Authorize New Trial.",
	Stage.DEBRIEF: "Match complete. Canonical chronology, hidden roles, and individual outcomes revealed."
}

const THEORIES: Array[Dictionary] = [
	{"id": "authorized", "label": "Authorized Continuation — Experiment 017 consent remained valid."},
	{"id": "unauthorized", "label": "Unauthorized Continuation — Dr. Vale's stop order expired all trials."},
	{"id": "fabricated", "label": "Fabricated Archive — The physical records were forged after 2009."}
]

const FINAL_ACTIONS: Array[Dictionary] = [
	{"id": "preserve", "label": "Preserve Independent Archive (seal records outside ECHO)"},
	{"id": "escape", "label": "Escape Immediately (leave archive unresolved)"},
	{"id": "trial", "label": "Authorize Another Trial (reset Experiment 017)"}
]

const LOCAL_CLOCKS: Array[String] = ["03:17", "05:42", "01:09", "04:33", "02:51"]
const ISOLATION_NOTES: Array[Array] = [
	["Invitation A: \"You signed the shutdown log on 11 JAN 2009.\"", "Invitation B: \"You never worked in the archive wing.\""],
	["Invitation A: \"Your badge opened the relay cabinet.\"", "Invitation B: \"The relay tripped before you arrived.\""],
	["Invitation A: \"Four others agreed to return.\"", "Invitation B: \"No one remembers who sent the letters.\""],
	["Invitation A: \"Protect the witness carrying serial VS-017.\"", "Invitation B: \"ECHO says the archive is corrupted.\""],
	["Invitation A: \"One personnel card in this room is fabricated.\"", "Invitation B: \"Check the broken-circle seal, not the name.\""]
]

## Count-appropriate role scaling per MULTIPLAYER_DESIGN.md:
## 2: Witness + Observer (no mandatory traitor)
## 3: Witness + Observer + Manipulator
## 4: + Protector
## 5: + Unknown
static func role_pool_for_count(player_count: int) -> Array[String]:
	match clampi(player_count, 2, 5):
		2:
			return [RoleManager.ROLE_WITNESS, RoleManager.ROLE_OBSERVER]
		3:
			return [RoleManager.ROLE_WITNESS, RoleManager.ROLE_OBSERVER, RoleManager.ROLE_MANIPULATOR]
		4:
			return [RoleManager.ROLE_WITNESS, RoleManager.ROLE_OBSERVER, RoleManager.ROLE_MANIPULATOR, RoleManager.ROLE_PROTECTOR]
		_:
			return [RoleManager.ROLE_WITNESS, RoleManager.ROLE_OBSERVER, RoleManager.ROLE_MANIPULATOR, RoleManager.ROLE_PROTECTOR, RoleManager.ROLE_UNKNOWN]

static func _rng_for(match_seed: int, salt: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d|trust|%s" % [match_seed, salt])
	return rng

static func _shuffled(arr: Array, rng: RandomNumberGenerator) -> Array:
	var out := arr.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out

static func assign_roles(peer_ids: Array[int], match_seed: int) -> Dictionary:
	var rng := _rng_for(match_seed, "roles")
	var sorted_peers := peer_ids.duplicate()
	sorted_peers.sort()
	var pool := _shuffled(role_pool_for_count(sorted_peers.size()), rng)
	var out: Dictionary = {}
	for i in range(sorted_peers.size()):
		out[int(sorted_peers[i])] = str(pool[i % pool.size()])
	return out

## Generates the complete host-only seeded match blueprint.
static func generate_match(peer_ids: Array[int], match_seed: int) -> Dictionary:
	var rng := _rng_for(match_seed, "blueprint")
	var sorted_peers := peer_ids.duplicate()
	sorted_peers.sort()
	var roles := assign_roles(sorted_peers, match_seed)

	var base_counter := 41 + rng.randi_range(0, 12)
	var events := _shuffled(["DOOR SEAL BREAKS", "ARCHIVE DRAWER OPENS", "EMERGENCY RELAY TRIPS"], rng)
	var canonical_order: Array[String] = [
		"%s (Counter %d)" % [events[0], base_counter],
		"%s (Counter %d)" % [events[1], base_counter + 1],
		"%s (Counter %d)" % [events[2], base_counter + 2]
	]
	var footage_order: Array[String] = [events[2], events[1], events[0]]

	var stop_serial := "VS-%03d" % (17 + rng.randi_range(0, 70))
	var sym_choices := _shuffled(["TRIANGLE", "CIRCLE", "SQUARE", "CROSS"], rng)
	var iso_answer := "%s-%s" % [sym_choices[0], sym_choices[1]]

	# Separation split: 1+1, 1+2, 2+2, 2+3
	var split_idx := maxi(1, sorted_peers.size() / 2)
	var peer_views: Dictionary = {}
	var clocks := _shuffled(LOCAL_CLOCKS, rng)

	var protector_target := 0
	for pid in sorted_peers:
		if roles[pid] != RoleManager.ROLE_PROTECTOR and roles[pid] != RoleManager.ROLE_MANIPULATOR:
			protector_target = pid
			break

	var fabricated_card_id := "CARD-VX-%03d" % (900 + rng.randi_range(1, 90))

	for i in range(sorted_peers.size()):
		var pid: int = sorted_peers[i]
		var role_id: String = roles[pid]
		var zone := "ZONE A (ARCHIVE)" if i < split_idx else "ZONE B (RELAY)"
		var sep_clue := "Stop-Order Prefix: %s  |  Seal: BROKEN CIRCLE" % stop_serial.substr(0, 3) if i < split_idx else "Stop-Order Suffix: %s  |  Signed: DR. VALE (2009)" % stop_serial.substr(3)
		var cards: Array[Dictionary] = [
			{
				"id": "card_counter_%d" % i,
				"title": "Printer Tape #%d" % (base_counter + (i % 3)),
				"body": "%s — Stamped Counter %d (Physical Printer, broken-circle seal)." % [events[i % 3], base_counter + (i % 3)],
				"authentic": true,
				"echo": false
			}
		]
		if role_id == RoleManager.ROLE_OBSERVER:
			cards.append({
				"id": "card_obs_diff",
				"title": "Source ID Audit",
				"body": "Video footage claims order %s, contradicting printer counter %d." % [" -> ".join(footage_order), base_counter],
				"authentic": true,
				"echo": false
			})
		elif role_id == RoleManager.ROLE_MANIPULATOR:
			cards.append({
				"id": "card_manip_memo",
				"title": "ECHO Consensus Brief",
				"body": "[RED ECHO LABEL] Target False Theory: 'Authorized Continuation'. Convince the group without destroying public anchors.",
				"authentic": false,
				"echo": true
			})
		elif role_id == RoleManager.ROLE_UNKNOWN:
			cards.append({
				"id": "card_unknown_id",
				"title": "Archived Personnel Batch",
				"body": "Two cards carry broken-circle seals (2009). One card (%s) carries a full-circle seal dated 2012." % fabricated_card_id,
				"authentic": true,
				"echo": false
			})

		peer_views[pid] = {
			"role_id": role_id,
			"notes": ISOLATION_NOTES[i % ISOLATION_NOTES.size()],
			"isolation_reference": iso_answer,
			"local_clock": str(clocks[i % clocks.size()]),
			"private_cards": cards,
			"separation_zone": zone,
			"separation_clue": sep_clue,
			"protector_target": protector_target if role_id == RoleManager.ROLE_PROTECTOR else 0,
			"fabricated_card_id": fabricated_card_id if role_id == RoleManager.ROLE_UNKNOWN else ""
		}

	return {
		"seed": match_seed,
		"roles": roles,
		"base_counter": base_counter,
		"canonical_order": canonical_order,
		"footage_order": footage_order,
		"stop_serial": stop_serial,
		"true_theory": "unauthorized",
		"false_theory": "authorized",
		"fabricated_card_id": fabricated_card_id,
		"protector_target": protector_target,
		"peer_views": peer_views,
		"director_events": [],
		"public_anchor": {
			"id": "anchor_printer",
			"title": "Shared Mechanical Printer",
			"body": "Independent physical counter starts at %d. Local wall clocks differ per reconstruction and cannot establish chronology." % base_counter,
			"authentic": true,
			"echo": false
		}
	}

## Returns ONLY the private packet authorized for `peer_id` (never leaks other roles or truth).
static func private_packet_for(match_data: Dictionary, peer_id: int) -> Dictionary:
	var views: Dictionary = match_data.get("peer_views", {})
	if not views.has(peer_id):
		return {}
	var v: Dictionary = (views[peer_id] as Dictionary).duplicate(true)
	v["public_anchor"] = (match_data.get("public_anchor", {}) as Dictionary).duplicate(true)
	return v

## Evaluates Stage 6 Accusation theory votes. Ties NEVER pick randomly: returns `tie = true`.
static func evaluate_accusation(theory_votes: Dictionary) -> Dictionary:
	var counts: Dictionary = {"authorized": 0, "unauthorized": 0, "fabricated": 0}
	for v in theory_votes.values():
		var tid := str(v)
		if counts.has(tid):
			counts[tid] = int(counts[tid]) + 1
	var top_id := ""
	var top_count := -1
	var is_tie := false
	for tid in counts.keys():
		var c := int(counts[tid])
		if c > top_count:
			top_count = c
			top_id = tid
			is_tie = false
		elif c == top_count and c > 0:
			is_tie = true
	if top_count <= 0:
		is_tie = true
	return {"counts": counts, "winner": "" if is_tie else top_id, "tie": is_tie}

## Evaluates Stage 7 Final Decision votes. Per spec, ties default to "preserve".
static func evaluate_final_decision(action_votes: Dictionary) -> Dictionary:
	var counts: Dictionary = {"preserve": 0, "escape": 0, "trial": 0}
	for v in action_votes.values():
		var aid := str(v)
		if counts.has(aid):
			counts[aid] = int(counts[aid]) + 1
	var top_id := "preserve"
	var top_count := -1
	var is_tie := false
	for aid in ["preserve", "escape", "trial"]:
		var c := int(counts[aid])
		if c > top_count:
			top_count = c
			top_id = aid
			is_tie = false
		elif c == top_count and c > 0:
			is_tie = true
	return {"counts": counts, "action": "preserve" if (is_tie or top_count <= 0) else top_id, "tie": is_tie}

## Builds the full Stage 8 Debrief separating Group Outcome from Individual Role Outcomes.
static func build_debrief(match_data: Dictionary, peer_names: Dictionary, accusation_winner: String, final_action: String, completed_peers: Array) -> Dictionary:
	var true_theory := str(match_data.get("true_theory", "unauthorized"))
	var false_theory := str(match_data.get("false_theory", "authorized"))
	var group_truth := (accusation_winner == true_theory)
	var group_summary := ""
	if group_truth and final_action == "preserve":
		group_summary = "GROUP VICTORY — The team proved Experiment 017's authorization expired and sealed the independent archive outside ECHO."
	elif final_action == "trial":
		group_summary = "CYCLE REPEATED — The group authorized another trial. ECHO resets the reconstruction."
	elif final_action == "escape":
		group_summary = "UNRESOLVED ESCAPE — The team left the facility without sealing the independent record."
	else:
		group_summary = "CONTESTED RECORD — The archive was preserved, though the group's chosen theory (%s) did not match the physical counters." % accusation_winner.to_upper()

	var roles: Dictionary = match_data.get("roles", {})
	var prot_target := int(match_data.get("protector_target", 0))
	var role_results: Array[Dictionary] = []
	for pid in roles.keys():
		var r_id := str(roles[pid])
		var pname := str(peer_names.get(pid, "Sleeper"))
		var won := false
		var note := ""
		match r_id:
			RoleManager.ROLE_WITNESS:
				won = group_truth
				note = "Verified true counter chronology." if won else "True chronology was not adopted."
			RoleManager.ROLE_OBSERVER:
				won = group_truth
				note = "Exposed footage vs counter contradiction." if won else "Contradiction remained unresolved."
			RoleManager.ROLE_MANIPULATOR:
				won = (accusation_winner == false_theory) or (final_action == "trial")
				note = "Steered the group toward a false theory or new cycle." if won else "Independent anchors defeated the bluff."
			RoleManager.ROLE_PROTECTOR:
				won = completed_peers.has(prot_target) or group_truth
				note = "Guided nominated teammate through core tasks." if won else "Protected teammate could not finish tasks."
			RoleManager.ROLE_UNKNOWN:
				won = completed_peers.has(pid)
				note = "Identified fabricated card %s." % str(match_data.get("fabricated_card_id", "")) if won else "Fabricated identity remained unconfirmed."
		role_results.append({"peer_id": pid, "name": pname, "role": r_id, "success": won, "note": note})

	return {
		"group_success": group_truth and final_action == "preserve",
		"group_summary": group_summary,
		"canonical_order": match_data.get("canonical_order", []),
		"footage_order": match_data.get("footage_order", []),
		"stop_serial": str(match_data.get("stop_serial", "")),
		"accusation_winner": accusation_winner,
		"final_action": final_action,
		"role_results": role_results,
		"director_events": match_data.get("director_events", [])
	}
