class_name PuzzleLogic
extends RefCounted
## Pure, deterministic puzzle definitions for the twelve Experiment 017 laps.
##
## - generate(puzzle_id, seed) builds a seeded variant. The variant contains an "answer"
##   field that only the local authority (the offline campaign) reads.
## - public_view(variant) strips the answer before anything reaches the UI.
## - validate(variant, submission) checks a submission; it never mutates state.
## - hint(variant, stage) returns progressively clearer, always-fair hints.
##
## Submission formats by kind:
##   "sequence": Array[String] of item ids in the chosen order.
##   "classify": Dictionary item_id -> category id.
##   "rounds"  : Array[String] with one chosen option id per round.

const KIND_SEQUENCE := "sequence"
const KIND_CLASSIFY := "classify"
const KIND_ROUNDS := "rounds"

const PUZZLE_IDS: Array[String] = [
	"lap01_sequence", "lap02_comparison", "lap03_timeline", "lap04_provenance",
	"lap05_power", "lap06_pattern", "lap07_identity", "lap08_release",
	"lap09_corroboration", "lap10_anchors", "lap11_authorization", "lap12_final_seal"
]

const MARA_PUZZLE_IDS: Array[String] = [
	"mara01_vault_seals", "mara02_camera_cut", "mara03_wiring", "mara04_stop_order", "mara05_blast_bolt"
]

const SEAL_GAPS: Array[String] = ["NORTH", "EAST", "SOUTH", "WEST"]
const SYMBOLS: Array[String] = ["TRIANGLE", "CIRCLE", "SQUARE", "CROSS", "WAVE", "STAR"]

static func _rng_for(campaign_seed: int, salt: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d|%s" % [campaign_seed, salt])
	return rng

static func _shuffled(arr: Array, rng: RandomNumberGenerator) -> Array:
	var out := arr.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out

## Physical anchors shared across laps (seal in Lap 1/12, counter in Lap 3/10, ledger in Lap 4/10).
## Derived only from the campaign seed so every lap agrees and a reload never changes them.
static func anchors(campaign_seed: int) -> Dictionary:
	var rng := _rng_for(campaign_seed, "anchors")
	return {
		"seal_gap": SEAL_GAPS[rng.randi_range(0, 3)],
		"counter": 43 + rng.randi_range(0, 14),
		"ledger_code": "V-%d%d%d" % [rng.randi_range(1, 9), rng.randi_range(0, 9), rng.randi_range(0, 9)]
	}

static func is_known(puzzle_id: String) -> bool:
	return PUZZLE_IDS.has(puzzle_id) or MARA_PUZZLE_IDS.has(puzzle_id)

# ------------------------------------------------------------------ generation

static func generate(puzzle_id: String, campaign_seed: int) -> Dictionary:
	var rng := _rng_for(campaign_seed, puzzle_id)
	var anc := anchors(campaign_seed)
	var v: Dictionary
	match puzzle_id:
		"lap01_sequence": v = _gen_lap01(rng)
		"lap02_comparison": v = _gen_lap02(rng)
		"lap03_timeline": v = _gen_lap03(rng, anc)
		"lap04_provenance": v = _gen_lap04(rng, anc)
		"lap05_power": v = _gen_lap05(rng)
		"lap06_pattern": v = _gen_lap06(rng)
		"lap07_identity": v = _gen_lap07(rng)
		"lap08_release": v = _gen_lap08(rng)
		"lap09_corroboration": v = _gen_lap09(rng)
		"lap10_anchors": v = _gen_lap10(rng, anc)
		"lap11_authorization": v = _gen_lap11(rng)
		"lap12_final_seal": v = _gen_lap12(rng, anc)
		"mara01_vault_seals": v = _gen_mara01(rng)
		"mara02_camera_cut": v = _gen_mara02(anc)
		"mara03_wiring": v = _gen_mara03()
		"mara04_stop_order": v = _gen_mara04()
		"mara05_blast_bolt": v = _gen_mara05(anc)
		_:
			push_error("PuzzleLogic: unknown puzzle id '%s'." % puzzle_id)
			return {}
	v["id"] = puzzle_id
	return v

static func _gen_lap01(rng: RandomNumberGenerator) -> Dictionary:
	var notches: Array = _shuffled([1, 2, 3], rng)
	var plates := ["A", "B", "C"]
	var items: Array = []
	var by_notch: Dictionary = {}
	for i in range(3):
		var n := int(notches[i])
		by_notch[n] = plates[i]
		items.append({"id": plates[i], "label": "PLATE %s   |   %d EMBOSSED NOTCH%s" % [plates[i], n, "" if n == 1 else "ES"]})
	var answer: Array = [by_notch[1], by_notch[2], by_notch[3]]
	# The telephone always suggests a plausible but wrong order: the register is authoritative.
	var phone: Array = ["A", "B", "C"] if answer != ["A", "B", "C"] else ["B", "A", "C"]
	return {
		"kind": KIND_SEQUENCE,
		"title": "WALL PLATES A / B / C",
		"prompt": "Count the notches on each plate. Pick the plate with one notch first, then two, then three.",
		"items": items,
		"length": 3,
		"answer": answer,
		"context": {"phone_order": "-".join(phone), "true_order": "-".join(answer)},
		"hints": [
			"The voice on the telephone is not the register. Re-read the register beside the door.",
			"Count the notches on each plate. Fewest notches first.",
			"Start with the plate that has exactly one notch."
		]
	}

static func _corridor_desc(chair_ok: bool, clock_ok: bool, plaque_ok: bool, rng: RandomNumberGenerator) -> String:
	var chair := "chair faces the exit" if chair_ok else "chair faces the wall"
	var wrong_times := ["03:71", "05:17", "03:11"]
	var clock := "clock reads 03:17" if clock_ok else "clock reads %s" % wrong_times[rng.randi_range(0, 2)]
	var plaque := "plaque: triangle above circle" if plaque_ok else "plaque: circle above triangle"
	return "%s, %s, %s" % [chair, clock, plaque]

static func _gen_lap02(rng: RandomNumberGenerator) -> Dictionary:
	var rounds: Array = []
	var answers: Array = []
	var names := ["LEFT", "CENTER", "RIGHT"]
	for r in range(3):
		var correct := rng.randi_range(0, 2)
		var opts: Array = []
		var wrong_props: Array = _shuffled([0, 1, 2], rng)
		var w := 0
		for i in range(3):
			var desc: String
			if i == correct:
				desc = _corridor_desc(true, true, true, rng)
			else:
				var bad := int(wrong_props[w]); w += 1
				desc = _corridor_desc(bad != 0, bad != 1, bad != 2, rng)
			opts.append({"id": "c%d_%s" % [r, names[i].to_lower()], "label": "%s CORRIDOR — %s" % [names[i], desc]})
		rounds.append({"prompt": "Comparison %d of 3. Which corridor matches the reference photograph exactly?" % (r + 1), "options": opts})
		answers.append("c%d_%s" % [r, names[correct].to_lower()])
	return {
		"kind": KIND_ROUNDS,
		"title": "CORRIDOR COMPARISON",
		"prompt": "Use this photo for all three doors. The chair faces the exit, the clock reads 03:17, and the triangle sits above the circle.",
		"rounds": rounds,
		"answer": answers,
		"hints": [
			"All three details must match. One wrong detail means the corridor is a reconstruction.",
			"Check the plaque order carefully: triangle ABOVE circle.",
			"The clock must read exactly 03:17. 05:17 and 03:71 are not the same."
		]
	}

static func _gen_lap03(rng: RandomNumberGenerator, anc: Dictionary) -> Dictionary:
	var top := int(anc["counter"])
	var counters: Array = _shuffled([top - 2, top - 1, top], rng)
	var events := [
		{"id": "seal", "name": "DOOR SEAL BREAKS"},
		{"id": "drawer", "name": "ARCHIVE DRAWER OPENS"},
		{"id": "relay", "name": "EMERGENCY RELAY TRIPS"}
	]
	var items: Array = []
	var pairs: Array = []
	for i in range(3):
		var c := int(counters[i])
		items.append({"id": events[i]["id"], "label": "%s   |   PRINTER COUNTER %d   |   SERIAL PR-%04d" % [events[i]["name"], c, 7100 + c]})
		pairs.append([c, events[i]["id"]])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	var answer: Array = []
	for p in pairs:
		answer.append(p[1])
	var footage: Array = answer.duplicate()
	footage.reverse()
	return {
		"kind": KIND_SEQUENCE,
		"title": "SECURITY TIMELINE",
		"prompt": "What happened first? Pick the event with the lowest printer number, then pick the other two in order.",
		"items": items,
		"length": 3,
		"answer": answer,
		"context": {"footage_order": " -> ".join(footage), "final_counter": str(top)},
		"hints": [
			"Footage can be re-cut. A mechanical counter cannot be edited after it is printed.",
			"Order the events by printer counter, lowest first.",
			"The event stamped %d happened first." % (top - 2)
		]
	}

static func _gen_lap04(rng: RandomNumberGenerator, anc: Dictionary) -> Dictionary:
	var objects := [
		{"id": "music_box", "name": "MUSIC BOX"},
		{"id": "ribbon", "name": "SCHOOL RIBBON"},
		{"id": "postcard", "name": "KITCHEN POSTCARD"}
	]
	var fake := rng.randi_range(0, 2)
	var code := str(anc["ledger_code"])
	var halves := [code.substr(0, 3), code.substr(3)]
	var items: Array = []
	var answer: Dictionary = {}
	var half_i := 0
	for i in range(3):
		var label: String
		if i == fake:
			label = "%s   |   receipt dated 14 MAR 2009, object stamped 02 NOV 2011   |   source mark: red ECHO tag" % objects[i]["name"]
			answer[objects[i]["id"]] = "generated"
		else:
			label = "%s   |   receipt and object both dated 14 MAR 2009   |   broken-circle source mark   |   card fragment \"%s\"" % [objects[i]["name"], halves[half_i]]
			half_i += 1
			answer[objects[i]["id"]] = "verified"
		items.append({"id": objects[i]["id"], "label": label})
	return {
		"kind": KIND_CLASSIFY,
		"title": "MEMORY AUTHENTICITY CHECK",
		"prompt": "Which objects have matching dates? Mark each one VERIFIED if its receipt matches, or GENERATED if the dates differ.",
		"items": items,
		"categories": [{"id": "verified", "label": "VERIFIED"}, {"id": "generated", "label": "GENERATED"}],
		"answer": answer,
		"context": {"ledger_code": code},
		"hints": [
			"A verified object has a matching receipt date AND a broken-circle source mark.",
			"A red ECHO tag means the machine authored it. That is not proof of truth.",
			"Exactly one object is generated: the one whose dates do not match."
		]
	}

static func _gen_lap05(rng: RandomNumberGenerator) -> Dictionary:
	var switches := [
		{"id": "archive", "label": "ARCHIVE BUS   |   prerequisite: none"},
		{"id": "intercom", "label": "INTERCOM   |   prerequisite: archive bus live"},
		{"id": "door", "label": "MAINTENANCE DOOR   |   prerequisite: intercom handshake"},
		{"id": "override", "label": "ECHO OVERRIDE   |   red machine label, no prerequisite listed"}
	]
	return {
		"kind": KIND_SEQUENCE,
		"title": "POWER RESTORATION PANEL",
		"prompt": "Which circuit needs power first? Read what each switch needs, then turn on all three in order.",
		"items": _shuffled(switches, rng),
		"length": 3,
		"answer": ["archive", "intercom", "door"],
		"hints": [
			"Each circuit lists what must already be live before it can start.",
			"The ECHO override is not on Mara's diagram. You do not need it.",
			"Archive bus first, because it has no prerequisite."
		]
	}

static func _gen_lap06(rng: RandomNumberGenerator) -> Dictionary:
	var pattern: Array = _shuffled(SYMBOLS, rng).slice(0, 4)
	var answer: Array = pattern.duplicate()
	answer.reverse()
	var items: Array = []
	for s in SYMBOLS:
		items.append({"id": s, "label": s})
	return {
		"kind": KIND_SEQUENCE,
		"title": "OPTICAL PANEL",
		"prompt": "The glass shows %s from left to right. The panel faces the opposite way. Enter the symbols starting at the right end of the glass." % "  |  ".join(pattern),
		"items": items,
		"length": 4,
		"answer": answer,
		"context": {"reflection_pattern": " ".join(pattern)},
		"hints": [
			"Trust the frame label, not the Double's gestures.",
			"The panel order is the glass order read from right to left.",
			"Panel slot 1 is the symbol in glass slot 4: %s." % pattern[3]
		]
	}

static func _gen_lap07(rng: RandomNumberGenerator) -> Dictionary:
	var cards := [
		{"id": "chief", "label": "CHIEF SCIENTIST — YOUR PHOTO   |   issuer VEIL-HQ   |   serial VX-0917   |   issued 03 JUN 2012 (facility sealed 2009)   |   seal: full circle", "truth": "forged"},
		{"id": "technician", "label": "ARCHIVE TECHNICIAN — YOUR PHOTO   |   issuer VEIL-ARCHIVE   |   serial VA-0017   |   issued 11 JAN 2009   |   seal: broken circle", "truth": "authentic"},
		{"id": "engineer", "label": "MAINTENANCE ENGINEER — M. ORLOV   |   issuer VEIL-ARCHIVE   |   serial VA-0022   |   issued 02 FEB 2009   |   seal: broken circle", "truth": "authentic"}
	]
	var shuffled := _shuffled(cards, rng)
	var items: Array = []
	var answer: Dictionary = {}
	for c in shuffled:
		items.append({"id": c["id"], "label": c["label"]})
		answer[c["id"]] = c["truth"]
	return {
		"kind": KIND_CLASSIFY,
		"title": "IDENTITY RECORDS",
		"prompt": "Which ID cards can you trust? Check who issued each one, its number and its seal against your admission record and ledger.",
		"items": items,
		"categories": [{"id": "authentic", "label": "AUTHENTIC"}, {"id": "forged", "label": "FORGED"}],
		"answer": answer,
		"hints": [
			"Every authentic archive record carries the broken-circle seal.",
			"A card cannot be issued after the facility was sealed in 2009.",
			"Only the chief-scientist card conflicts with the seal and the issue date."
		]
	}

static func _gen_lap08(rng: RandomNumberGenerator) -> Dictionary:
	var keys: Array = _shuffled(["K1", "K2", "K3", "K4"], rng)
	var answer: Array = keys.slice(0, 3)
	var items: Array = []
	for k in ["K1", "K2", "K3", "K4"]:
		items.append({"id": k, "label": "AUXILIARY SWITCH %s" % k})
	return {
		"kind": KIND_SEQUENCE,
		"title": "AUXILIARY RELEASE",
		"prompt": "Open the gate. Press the switches in the order painted on the wall: %s." % " -> ".join(answer),
		"items": items,
		"length": 3,
		"answer": answer,
		"context": {"diagram_order": " -> ".join(answer)},
		"hints": [
			"The diagram is printed on the wall itself. It is not an ECHO display.",
			"Only three switches are used; one is a spare.",
			"Begin with %s." % answer[0]
		]
	}

static func _gen_lap09(rng: RandomNumberGenerator) -> Dictionary:
	var statements := [
		{"id": "s_consent", "label": "ECHO: \"All participants consented to permanent trials.\" (red ECHO label)", "truth": "claim"},
		{"id": "s_agree", "label": "Five reconstructed witnesses describe the same memory word for word.", "truth": "claim"},
		{"id": "s_stop", "label": "Dr. Vale's signed stop order, broken-circle seal intact, expiry clause dated 2009.", "truth": "source"},
		{"id": "s_ledger", "label": "Mara's physical ledger entry citing the stop order's serial VS-017.", "truth": "corroboration"}
	]
	var shuffled := _shuffled(statements, rng)
	var items: Array = []
	var answer: Dictionary = {}
	for s in shuffled:
		items.append({"id": s["id"], "label": s["label"]})
		answer[s["id"]] = s["truth"]
	return {
		"kind": KIND_CLASSIFY,
		"title": "CORROBORATION BOARD",
		"prompt": "Give each item a label. A claim tells you what someone says happened. A source is the original record. Corroboration is a second record that backs it up.",
		"items": items,
		"categories": [{"id": "claim", "label": "CLAIM"}, {"id": "source", "label": "SOURCE"}, {"id": "corroboration", "label": "CORROBORATION"}],
		"answer": answer,
		"hints": [
			"Agreement is not evidence. Many matching voices are still claims.",
			"The original sealed document is the source.",
			"An independent physical record that cites the source's serial is the corroboration."
		]
	}

static func _gen_lap10(rng: RandomNumberGenerator, anc: Dictionary) -> Dictionary:
	var rounds: Array = []
	var answers: Array = []
	# Junction 1: seal gap
	var gaps: Array = _shuffled(SEAL_GAPS, rng).slice(0, 3)
	if not gaps.has(anc["seal_gap"]):
		gaps[rng.randi_range(0, 2)] = anc["seal_gap"]
	var o1: Array = []
	for g in gaps:
		o1.append({"id": "seal_" + str(g).to_lower(), "label": "EXIT SIGN with broken-circle seal, gap facing %s" % g})
	rounds.append({"prompt": "Junction 1 of 3 — the Lap 1 seal (see fragment F1).", "options": o1})
	answers.append("seal_" + str(anc["seal_gap"]).to_lower())
	# Junction 2: mechanical counter
	var top := int(anc["counter"])
	var cvals: Array = _shuffled([top, top + 1, top - 3], rng)
	var o2: Array = []
	for c in cvals:
		o2.append({"id": "counter_%d" % int(c), "label": "EXIT SIGN beside a mechanical counter reading %d" % int(c)})
	rounds.append({"prompt": "Junction 2 of 3 — the last stamped printer counter (see fragment F2).", "options": o2})
	answers.append("counter_%d" % top)
	# Junction 3: ledger code
	var code := str(anc["ledger_code"])
	var fake_a := "V-%d%d%d" % [(int(code.substr(2, 1)) % 9) + 1, rng.randi_range(0, 9), rng.randi_range(0, 9)]
	var fake_b := code.substr(0, 3) + str((int(code.substr(3, 1)) + 1) % 10) + code.substr(4)
	var codes: Array = _shuffled([code, fake_a, fake_b], rng)
	var o3: Array = []
	var used: Dictionary = {}
	for k in codes:
		var kk := str(k)
		if used.has(kk):
			kk = kk + "*"
		used[kk] = true
		o3.append({"id": "ledger_" + kk, "label": "EXIT SIGN stamped with ledger code %s" % kk})
	rounds.append({"prompt": "Junction 3 of 3 — the authentic cabinet ledger code (see fragment F3).", "options": o3})
	answers.append("ledger_" + code)
	return {
		"kind": KIND_ROUNDS,
		"title": "STABLE ANCHORS",
		"prompt": "Find the real exit at each crossing. Match the sign to the seal, printer number or ledger code in your clues.",
		"rounds": rounds,
		"answer": answers,
		"hints": [
			"Open the journal: F1 records the seal, F2 the last counter, F3 the ledger code.",
			"Ignore how bright or recent a sign looks. Only the anchor value matters.",
			"Seal gap %s, counter %d, ledger %s." % [anc["seal_gap"], top, code]
		]
	}

static func _gen_lap11(rng: RandomNumberGenerator) -> Dictionary:
	var opts: Array = _shuffled([
		{"id": "expired", "label": "The authorization expired."},
		{"id": "agreed", "label": "All people agreed."},
		{"id": "fake", "label": "The archive is fake."}
	], rng)
	return {
		"kind": KIND_ROUNDS,
		"title": "CENTRAL TERMINAL",
		"prompt": "What do the five records tell you about ECHO’s permission to keep running the trials?",
		"rounds": [{"prompt": "Choose what the signed stop order proves.", "options": opts}],
		"answer": ["expired"],
		"hints": [
			"Agreement between reconstructions is not corroboration.",
			"Every fragment carries a broken-circle seal; the archive is cross-verified, not fake.",
			"F5 contains the stop order and its expiry clause."
		]
	}

static func _gen_lap12(rng: RandomNumberGenerator, anc: Dictionary) -> Dictionary:
	var opts: Array = []
	for g in _shuffled(SEAL_GAPS, rng):
		opts.append({"id": "gap_" + str(g).to_lower(), "label": "Broken-circle seal, gap facing %s" % g})
	return {
		"kind": KIND_ROUNDS,
		"title": "FINAL SEAL",
		"prompt": "Find the seal you saw behind the mirror. Which way did its gap point?",
		"rounds": [{"prompt": "Which seal matches F1?", "options": opts}],
		"answer": ["gap_" + str(anc["seal_gap"]).to_lower()],
		"hints": [
			"Open the journal and read fragment F1.",
			"The gap direction is the only detail that matters.",
			"F1's seal gap faces %s." % anc["seal_gap"]
		]
	}

# ------------------------------------------------------------------ Mara's Night (2009 Prequel) puzzles

static func _gen_mara01(rng: RandomNumberGenerator) -> Dictionary:
	var dates := _shuffled(["2006", "2008", "2009"], rng)
	var ids := ["A", "B", "C"]
	var items: Array[Dictionary] = []
	var pairs: Array = []
	for i in range(3):
		items.append({"id": ids[i], "label": "Seal %s  |  Physical Ink Stamp: %s" % [ids[i], dates[i]]})
		pairs.append([int(dates[i]), ids[i]])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	var ans: Array[String] = [str(pairs[0][1]), str(pairs[1][1]), str(pairs[2][1])]
	return {
		"kind": KIND_SEQUENCE, "length": 3,
		"title": "VAULT SEAL LOCK (02:41 AM)",
		"prompt": "ECHO PA says C-B-A. The Paper Binder says oldest ink stamp to newest. Select the 3 seals in true order:",
		"items": items, "answer": ans,
		"context": {"mara_stamp_hint": "OLDEST -> NEWEST"},
		"hints": [
			"Ignore ECHO's C-B-A broadcast. Look at the physical ink stamp year on each seal.",
			"Order the three seals from 2006 -> 2008 -> 2009.",
			"Exact order: %s -> %s -> %s." % [ans[0], ans[1], ans[2]]
		]
	}

static func _gen_mara02(anc: Dictionary) -> Dictionary:
	var c := int(anc["counter"])
	return {
		"kind": KIND_CLASSIFY,
		"title": "CCTV TIMELINE FILTER (02:54 AM)",
		"prompt": "Classify each log entry as AUTHENTIC (PR-7100 mechanical stamp) or FORGED (ECHO re-cut):",
		"categories": [
			{"id": "real", "label": "AUTHENTIC (PR-7100)"},
			{"id": "fake", "label": "FORGED (ECHO RE-CUT)"}
		],
		"items": [
			{"id": "e1", "label": "PR-7100 #%d — Door seal broken at 02:49 AM" % c},
			{"id": "e2", "label": "[ECHO RE-CUT] Drawer opened 4 minutes before seal broke (no counter)"},
			{"id": "e3", "label": "PR-7100 #%d — Archive drawer checked at 02:51 AM" % (c + 1)},
			{"id": "e4", "label": "[ECHO SUMMARY] Mara Orlov entered Vault B alone at 02:30 AM (unverified)"}
		],
		"answer": {"e1": "real", "e2": "fake", "e3": "real", "e4": "fake"},
		"context": {"counter_plus1": str(c + 1), "counter_plus2": str(c + 2)},
		"hints": [
			"Check the thermal printer strip rule: authentic records carry a PR-7100 counter number.",
			"Mark entries with PR-7100 as AUTHENTIC, and [ECHO RE-CUT] / [ECHO SUMMARY] as FORGED.",
			"e1 & e3 = AUTHENTIC; e2 & e4 = FORGED."
		]
	}

static func _gen_mara03() -> Dictionary:
	return {
		"kind": KIND_SEQUENCE, "length": 3,
		"title": "RELAY BREAKER BYPASS (03:06 AM)",
		"prompt": "Throw the 3 breakers in Mara's schematic order to unlock the Fire Door (skip ECHO Override):",
		"items": [
			{"id": "intercom", "label": "INTERCOM RELAY (2nd on schematic)"},
			{"id": "echo_ovr", "label": "ECHO OVERRIDE SWITCH [RED — DO NOT USE]"},
			{"id": "archive_bus", "label": "ARCHIVE BUS (1st on schematic)"},
			{"id": "fire_door", "label": "STAIRWELL FIRE DOOR (3rd on schematic)"}
		],
		"answer": ["archive_bus", "intercom", "fire_door"],
		"hints": [
			"Follow Mara's own wiring diagram on the workbench — never route through ECHO Override.",
			"Order: Archive Bus first, then Intercom, then Fire Door.",
			"Select: archive_bus -> intercom -> fire_door."
		]
	}

static func _gen_mara04() -> Dictionary:
	return {
		"kind": KIND_ROUNDS,
		"title": "SHUTDOWN AUTHENTICATION (03:12 AM)",
		"prompt": "Verify Dr. Vale's shutdown authority before smuggling the archive:",
		"rounds": [
			{
				"prompt": "1. Which document legally terminated Experiment 017 on 11 JAN 2009?",
				"options": [
					{"id": "vs017", "label": "Dr. Vale's signed Stop Order VS-017"},
					{"id": "echo_memo", "label": "ECHO Auto-Renewal Memo (unsigned)"}
				]
			},
			{
				"prompt": "2. Why must the five paper files leave the building physically?",
				"options": [
					{"id": "paper_safe", "label": "ECHO can rewrite digital footage, but cannot alter physical paper off-network"},
					{"id": "cloud", "label": "To upload them back into ECHO's main server"}
				]
			}
		],
		"answer": ["vs017", "paper_safe"],
		"hints": [
			"Check Dr. Vale's Stop Order on the desk (serial VS-017).",
			"Physical paper off-network is the only record ECHO cannot edit.",
			"Pick 'Stop Order VS-017' and 'ECHO can rewrite digital footage...'."
		]
	}

static func _gen_mara05(anc: Dictionary) -> Dictionary:
	var gap := str(anc["seal_gap"])
	return {
		"kind": KIND_SEQUENCE, "length": 3,
		"title": "MANUAL BLAST BOLT (03:17 AM)",
		"prompt": "Release the outer Service Exit bolt in mechanical fail-safe order (1 -> 2 -> 3):",
		"items": [
			{"id": "bolt_3", "label": "3. Pull Mechanical Release Lever (Gap Facing %s)" % gap},
			{"id": "bolt_1", "label": "1. Cut ECHO Solenoid Power"},
			{"id": "bolt_2", "label": "2. Verify Broken-Circle Seal Lock"}
		],
		"answer": ["bolt_1", "bolt_2", "bolt_3"],
		"hints": [
			"Follow the mechanical fail-safe steps numbered 1, 2, 3.",
			"Cut solenoid power first, verify the seal second, pull the lever third.",
			"Select: 1 -> 2 -> 3."
		]
	}

# ------------------------------------------------------------------ validation

static func public_view(variant: Dictionary) -> Dictionary:
	var v := variant.duplicate(true)
	v.erase("answer")
	v.erase("hints")
	return v

static func validate(variant: Dictionary, submission: Variant) -> bool:
	if variant.is_empty() or not variant.has("answer"):
		return false
	match str(variant.get("kind", "")):
		KIND_SEQUENCE, KIND_ROUNDS:
			if typeof(submission) != TYPE_ARRAY:
				return false
			var ans: Array = variant["answer"]
			var sub: Array = submission
			if sub.size() != ans.size():
				return false
			for i in range(ans.size()):
				if str(sub[i]) != str(ans[i]):
					return false
			return true
		KIND_CLASSIFY:
			if typeof(submission) != TYPE_DICTIONARY:
				return false
			var ans_d: Dictionary = variant["answer"]
			var sub_d: Dictionary = submission
			if sub_d.size() != ans_d.size():
				return false
			for k in ans_d.keys():
				if str(sub_d.get(k, "")) != str(ans_d[k]):
					return false
			return true
	return false

## Number of items/rounds the player got right; used for partial feedback, never to reveal answers.
static func score(variant: Dictionary, submission: Variant) -> int:
	var correct := 0
	match str(variant.get("kind", "")):
		KIND_SEQUENCE, KIND_ROUNDS:
			if typeof(submission) == TYPE_ARRAY:
				var ans: Array = variant["answer"]
				for i in range(mini(ans.size(), (submission as Array).size())):
					if str(submission[i]) == str(ans[i]):
						correct += 1
		KIND_CLASSIFY:
			if typeof(submission) == TYPE_DICTIONARY:
				var ans_d: Dictionary = variant["answer"]
				for k in ans_d.keys():
					if str((submission as Dictionary).get(k, "")) == str(ans_d[k]):
						correct += 1
	return correct

static func hint(variant: Dictionary, stage: int) -> String:
	var hints: Array = variant.get("hints", [])
	if hints.is_empty():
		return ""
	return str(hints[clampi(stage, 0, hints.size() - 1)])
