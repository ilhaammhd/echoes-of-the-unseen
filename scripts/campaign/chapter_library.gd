class_name ChapterLibrary
extends RefCounted
## Authored content for the Experiment 017 campaign (canonical source: docs/story_expansion).
##
## Each lap definition is plain data consumed by ChapterWorld (geometry), CampaignSession
## (interaction rules) and ContentLoader (validation). Text may contain {placeholders} that
## are filled from the seeded puzzle variant and the campaign anchors.
##
## Interactable "stages": the first stage whose `requires` are all set and whose `sets` are
## not all already set is played. When every stage is done, `repeat` is shown instead.
## Kinds: "read" (stages), "puzzle" (opens the lap puzzle), "choice" (opens the lap choice),
## "final_choice" (Lap 11 decision), "exit" (leaves the lap when exit flags are set).

const ENDING_IDS: Array[String] = [
	"ending_truth", "ending_hidden", "ending_escape", "ending_betrayal",
	"ending_replacement", "ending_director", "ending_loop"
]
const FRAGMENTS: Array[String] = ["F1", "F2", "F3", "F4", "F5"]
const CORROBORATIONS: Array[String] = ["C1", "C2", "C3"]

# ------------------------------------------------------------------ evidence

static func evidence_library() -> Dictionary:
	return {
		"F1": {"title": "F1 — Admission Record", "source_type": "physical seal", "issuer": "VEIL-ARCHIVE", "serial": "VA-F1",
			"payload": "Admission 11 JAN 2009, archive technician intake. Broken-circle seal, gap facing {seal_gap}.", "authentic": true, "echo": false},
		"F2": {"title": "F2 — Authentic Sequence", "source_type": "mechanical printer tape", "issuer": "SECURITY PRINTER", "serial": "PR-7100",
			"payload": "Events in true counter order: {true_order}. Last stamped counter: {counter}. The footage was re-cut.", "authentic": true, "echo": false},
		"F3": {"title": "F3 — Identity Provenance Ledger", "source_type": "cabinet ledger", "issuer": "VEIL-ARCHIVE", "serial": "{ledger_code}",
			"payload": "Ledger {ledger_code}: the participant's identifying memories were masked at their own request, to return as an unbiased witness.", "authentic": true, "echo": false},
		"F4": {"title": "F4 — Authenticated Identity", "source_type": "personnel card", "issuer": "VEIL-ARCHIVE", "serial": "VA-0017",
			"payload": "Archive Technician card VA-0017, broken-circle seal. You safeguarded the independent record. You were never the chief scientist.", "authentic": true, "echo": false},
		"F5": {"title": "F5 — Stop Order and Expired Authorization", "source_type": "signed order", "issuer": "DR. VALE", "serial": "VS-017",
			"payload": "Dr. Vale's stop order VS-017. Trial authorization expired at the 2009 shutdown. Continuing the experiment is unauthorized.", "authentic": true, "echo": false},
		"C1": {"title": "C1 — Maintenance Log", "source_type": "paper log", "issuer": "MAINTENANCE", "serial": "ML-2209",
			"payload": "Reconstruction cycles are scheduled. Footstep replays begin 4 seconds before the participant moves.", "authentic": true, "echo": false},
		"C2": {"title": "C2 — Work Order", "source_type": "work order", "issuer": "MAINTENANCE", "serial": "WO-0022",
			"payload": "Work order signed M. Orlov, maintenance engineer: relocate physical archive outside ECHO's network.", "authentic": true, "echo": false},
		"C3": {"title": "C3 — Witness Annotation", "source_type": "handwritten note", "issuer": "UNSIGNED", "serial": "HN-03",
			"payload": "\"No single witness holds the whole event. Keep the independent record apart from the machine.\"", "authentic": true, "echo": false},
		"X_SIGNATURE": {"title": "Register Signature", "source_type": "paper register", "issuer": "ISOLATION WING", "serial": "RG-404",
			"payload": "The last signature in the register is dated yesterday. It is in your handwriting.", "authentic": true, "echo": false},
		"X_ECHO_SUMMARY": {"title": "ECHO Incident Summary", "source_type": "machine summary", "issuer": "ECHO", "serial": "E-SUM-03",
			"payload": "\"Participant opened the archive drawer before the seal broke.\" Footage order: {footage_order}.", "authentic": false, "echo": true},
		"X_COMFORT": {"title": "Comforting Reconstruction", "source_type": "memory object", "issuer": "ECHO", "serial": "E-MEM-04",
			"payload": "A warm childhood memory whose dates do not match its receipt.", "authentic": false, "echo": true},
		"X_DIAGRAM": {"title": "Mara's Wiring Diagram", "source_type": "hand-drawn diagram", "issuer": "MARA", "serial": "D-05",
			"payload": "Archive bus, then intercom, then door. ECHO override is not on the diagram.", "authentic": true, "echo": false},
		"X_PLAYBACK": {"title": "Projection Playback Log", "source_type": "projector log", "issuer": "OPTICS", "serial": "OP-06",
			"payload": "Playback of archived movement, subject 017. The Double repeats your earlier route exactly.", "authentic": true, "echo": false},
		"X_FORGED_CARD": {"title": "Chief Scientist Card", "source_type": "personnel card", "issuer": "VEIL-HQ", "serial": "VX-0917",
			"payload": "Issued 2012, three years after the facility was sealed. Full-circle seal. Forged.", "authentic": false, "echo": true},
		"X_ACCESS_LOG": {"title": "Gate Access Log", "source_type": "access log", "issuer": "MAINTENANCE", "serial": "AL-08",
			"payload": "Gate locked by M. Orlov, reason: \"isolate paper archive from ECHO network\".", "authentic": true, "echo": false},
		"X_VALE": {"title": "Dr. Vale's Recording", "source_type": "relay recording", "issuer": "DR. VALE", "serial": "RR-017",
			"payload": "\"I signed the stop order. If you are hearing this, the machine kept going without us.\"", "authentic": true, "echo": false}
	}

# ------------------------------------------------------------------ endings

static func endings() -> Dictionary:
	return {
		"ending_truth": {"title": "TRUTH",
			"summary": "You revoked the trial authority and sealed the independent record outside ECHO's reach. Five fragments, five seals, no single witness. The facility goes quiet. Outside, the daylight matches the reference mark you checked."},
		"ending_hidden": {"title": "THE WITNESSES",
			"summary": "You revoked the trial and published every competing testimony side by side, with the maintenance log, the work order and the annotation that corroborate them. Nobody is forced to agree. For the first time, disagreement is recorded instead of erased."},
		"ending_escape": {"title": "ESCAPE",
			"summary": "You walked out before the record was complete. The air outside is cold and real. Behind you, the archive remains unresolved, and ECHO keeps waiting for a witness who will finish what you started."},
		"ending_betrayal": {"title": "BETRAYAL",
			"summary": "You handed the archive to a voice you never verified. The exit corridor bends back into another reconstruction. The custody log now carries a new name, and it is not yours."},
		"ending_replacement": {"title": "REPLACEMENT",
			"summary": "You restored your identity from the unverified copy. The seals did not match, but the memories felt right. In the final mirror the broken circle is whole, and you cannot say when it changed."},
		"ending_director": {"title": "THE DIRECTOR",
			"summary": "You accepted control of ECHO. The reconstructions remain possible; now you decide when they run. A new invitation is drafted under your authority: \"You have forgotten something important.\""},
		"ending_loop": {"title": "ENDLESS LOOP",
			"summary": "You authorized another trial without resolving the consent clause. The lights reset. A label above the door reads CYCLE 018, and somewhere a telephone begins to ring."}
	}

# ------------------------------------------------------------------ helpers

static func _it(id: String, name: String, verb: String, pos: Array, size: Array, color: Array, kind: String, extra: Dictionary = {}) -> Dictionary:
	var d := {"id": id, "name": name, "verb": verb, "pos": pos, "size": size, "color": color, "kind": kind}
	d.merge(extra, true)
	return d

static func _stage(lines: Array, sets: Array = [], extra: Dictionary = {}) -> Dictionary:
	var d := {"lines": lines, "sets": sets}
	d.merge(extra, true)
	return d

static func chapter_ids() -> Array[String]:
	var out: Array[String] = []
	for c in chapters():
		out.append(str(c["id"]))
	return out

static func get_chapter(index: int) -> Dictionary:
	var all := chapters()
	if index < 1 or index > all.size():
		return {}
	return all[index - 1]

# ------------------------------------------------------------------ chapters

static func chapters() -> Array:
	var all := [_lap01(), _lap02(), _lap03(), _lap04(), _lap05(), _lap06(), _lap07(), _lap08(), _lap09(), _lap10(), _lap11(), _lap12()]
	var act_titles := {
		1: "THE ROOM THAT REMEMBERS YOU",
		2: "THE FALSE RECORDING",
		3: "THE SECOND YOU",
		4: "THE SHUTDOWN",
		5: "THE LAST WITNESS"
	}
	for chapter in all:
		var index := int(chapter["index"])
		var act := 1 if index <= 2 else (2 if index <= 4 else (3 if index <= 6 else (4 if index <= 9 else 5)))
		chapter["act"] = act
		chapter["act_title"] = act_titles[act]
	return all

static func _lap01() -> Dictionary:
	return {
		"id": "lap_01_awakening", "index": 1, "title": "The Awakening", "location": "ISOLATION CHAMBER",
		"puzzle_id": "lap01_sequence", "exit_flags": ["fragment_f1", "hatch_unlocked"],
		"room": {"size": [8.0, 8.0], "height": 3.0, "wall": "concrete", "wall_tint": [0.85, 0.87, 0.92], "floor": "floor_tile", "floor_tint": [0.85, 0.85, 0.88],
			"light": [0.92, 0.93, 0.98], "light_energy": 2.25, "accent": [0.95, 0.16, 0.14]},
		"spawn": [0.0, 2.8], "spawn_yaw": 0.0,
		"question": "Why is my signature in a sealed facility that I do not remember entering?",
		"intro": [["RECORDED VOICE", "If you are hearing this, the facility has started again. Recover the five witness recordings before ECHO resets the building."], ["THOUGHT", "I woke up alone. A security camera shows someone with my face. The telephone is ringing, and the exit is locked."]],
		"objectives": [
			["phone_answered", "Answer the telephone on the steel table."],
			["register_verified", "Check the paper register before trusting the voice."],
			["lap01_sequence_solved", "Press the wall plates A, B and C in the correct order."],
			["fragment_f1", "Something behind the mirror frame came loose. Inspect the mirror."],
			["", "Leave through the archive hatch."]
		],
		"props": [["SteelTable", [1.4, 0.45, 0.6], [1.4, 0.9, 0.8], [0.28, 0.30, 0.33]], ["Cot", [-2.8, 0.25, 2.2], [1.0, 0.5, 2.1], [0.22, 0.23, 0.25]],
			["Lectern", [2.9, 0.55, -2.2], [0.6, 1.1, 0.5], [0.26, 0.20, 0.15]], ["PipeRun", [-3.85, 2.6, 0.0], [0.12, 0.12, 7.6], [0.34, 0.32, 0.28]]],
		"cosmetic": [["Chair", [0.6, 0.45, 1.4], [0.5, 0.9, 0.5], [0.20, 0.20, 0.23]]],
		"signs": [["ISOLATION 017", [0.0, 2.45, -3.76], 0.0, 0.42, [0.94, 0.94, 0.96]],
			["A {plate_A}", [-0.9, 1.84, -3.76], 0.0, 0.32, [0.98, 0.93, 0.78]], ["B {plate_B}", [0.0, 1.84, -3.76], 0.0, 0.32, [0.98, 0.93, 0.78]], ["C {plate_C}", [0.9, 1.84, -3.76], 0.0, 0.32, [0.98, 0.93, 0.78]]],
		"interactables": [
			_it("phone", "Steel Table Telephone", "ANSWER TELEPHONE", [1.4, 0.98, 0.6], [0.36, 0.16, 0.28], [0.05, 0.05, 0.06], "read", {"ringing": true, "stages": [
				_stage([["IRIS", "Do not trust the first thing that calls you by name."], ["ECHO", "You agreed to return. Confirm your identity."], ["IRIS", "The plates by the hatch will open the archive room. Check the paper register before you obey."]], ["phone_answered"],
					{"journal": "Telephone voice (IRIS) told me to press the plates {phone_order}."})],
				"repeat": [["THOUGHT", "Only a dial tone now."]]}),
			_it("register", "Paper Register", "READ REGISTER", [2.9, 1.15, -2.2], [0.5, 0.06, 0.4], [0.85, 0.82, 0.7], "read", {"stages": [
				_stage([["REGISTER", "\"Plate order follows ascending embossed notch count.\""], ["THOUGHT", "The last signature line is dated yesterday. It is my handwriting."]], ["register_verified"],
					{"journal": "Register: plate order follows ascending notch count. Yesterday's signature is mine.", "evidence": "X_SIGNATURE"})],
				"repeat": [["REGISTER", "\"Plate order follows ascending embossed notch count.\""]]}),
			_it("plates", "Wall Plates A / B / C", "PRESS PLATES", [0.0, 1.35, -3.86], [2.4, 0.5, 0.08], [0.32, 0.3, 0.26], "puzzle"),
			_it("mirror", "Steel Mirror", "INSPECT MIRROR", [-2.4, 1.5, -3.86], [1.0, 1.4, 0.06], [0.5, 0.52, 0.56], "read", {"stages": [
				_stage([["THOUGHT", "My reflection blinks a fraction of a second after I do."]], ["mirror_inspected"], {"journal": "The mirror reflection lags behind my movement."}),
				_stage([["THOUGHT", "The plates released the mirror frame. Behind it: a broken-circle seal and an admission record."], ["IRIS", "That seal is physical. Remember its shape."]],
					["fragment_f1"], {"requires": ["lap01_sequence_solved"], "evidence": "F1", "journal": "F1 recovered behind the mirror. Seal gap faces {seal_gap}."})],
				"repeat": [["THOUGHT", "An empty recess where the seal was."]]}),
			_it("speaker", "ECHO Speaker Grille", "RESPOND TO ECHO", [-1.6, 2.4, -3.86], [0.6, 0.3, 0.06], [0.4, 0.08, 0.08], "choice", {"requires": ["phone_answered"], "locked": "The grille is silent."}),
			_it("hatch", "Archive Hatch", "OPEN HATCH", [0.0, 0.9, -3.92], [1.1, 1.8, 0.12], [0.24, 0.25, 0.27], "exit", {"locked": "The hatch is sealed. The plates control it, and something else is still missing."})
		],
		"puzzle_station": "plates",
		"puzzle_reward": {"sets": ["hatch_unlocked"], "lines": [["THOUGHT", "The hatch bolts retract. Behind me, the mirror frame clicks loose."]], "journal": "Solved the plates by notch count, not by the voice."},
		"choice": {"id": "lap01_reply", "prompt": "ECHO says you agreed to come back. What do you tell it?", "options": [
			{"id": "confirm", "label": "\"I confirm.\"", "lines": [["ECHO", "Confirmation logged. You agreed."]], "trust": {"echo": 1}},
			{"id": "refuse", "label": "\"I confirm nothing.\"", "lines": [["ECHO", "Refusal logged. It will not change the result."]], "trust": {"autonomy": 1}},
			{"id": "ask", "label": "\"Who is asking?\"", "lines": [["ECHO", "The examiner of Experiment 017."], ["IRIS", "Good. Keep asking that."]], "trust": {"inquiry": 1}}
		]}
	}

static func _lap02() -> Dictionary:
	return {
		"id": "lap_02_corridor", "index": 2, "title": "The Corridor", "location": "LOOPING CORRIDORS",
		"puzzle_id": "lap02_comparison", "exit_flags": ["corridor_verified"],
		"room": {"size": [5.0, 16.0], "height": 3.0, "wall": "wallpaper", "wall_tint": [0.86, 0.84, 0.8], "floor": "floor_wood", "floor_tint": [0.9, 0.88, 0.86],
			"light": [0.95, 0.85, 0.66], "light_energy": 1.5, "accent": [0.9, 0.12, 0.1]},
		"spawn": [0.0, 6.8], "spawn_yaw": 0.0,
		"question": "Which corridor is real when ECHO keeps changing the signs?",
		"intro": [["THOUGHT", "A step echoes ahead of me before I move. The hall has three doors, but only one matches the photograph."], ["IRIS", "Study the photograph, then compare the chair, clock, and plaque. The facility can change a sign. It cannot change the paper in your hand."]],
		"objectives": [
			["reference_photo_seen", "Study the reference photograph on the wall."],
			["lap02_comparison_solved", "Use the junction console to compare three corridors with the photograph."],
			["", "Take the stable corridor through the far door."]
		],
		"props": [["Bench", [-2.1, 0.3, 3.0], [0.6, 0.6, 1.6], [0.22, 0.15, 0.1]], ["Bench2", [2.1, 0.3, -1.0], [0.6, 0.6, 1.6], [0.22, 0.15, 0.1]],
			["FrameL", [-1.6, 1.3, -7.85], [0.1, 2.6, 0.2], [0.08, 0.06, 0.05]], ["FrameR", [1.6, 1.3, -7.85], [0.1, 2.6, 0.2], [0.08, 0.06, 0.05]],
			["ClockA", [-2.42, 2.1, 0.0], [0.06, 0.5, 0.5], [0.85, 0.82, 0.72]], ["ClockB", [2.42, 2.1, -4.0], [0.06, 0.5, 0.5], [0.85, 0.82, 0.72]]],
		"cosmetic": [["AlcoveChair", [1.8, 0.45, 2.0], [0.5, 0.9, 0.5], [0.2, 0.14, 0.1]]],
		"signs": [["LEFT", [-1.6, 2.75, -7.84], 0.0, 0.3, [0.9, 0.9, 0.9]], ["CENTER", [0.0, 2.75, -7.84], 0.0, 0.3, [0.9, 0.9, 0.9]], ["RIGHT", [1.6, 2.75, -7.84], 0.0, 0.3, [0.9, 0.9, 0.9]]],
		"interactables": [
			_it("photo", "Reference Photograph", "STUDY PHOTOGRAPH", [-2.42, 1.5, 4.5], [0.06, 0.6, 0.8], [0.7, 0.62, 0.5], "read", {"stages": [
				_stage([["THOUGHT", "The chair faces the exit. The clock reads 03:17. The plaque shows a triangle above a circle."]], ["reference_photo_seen"],
					{"journal": "Reference photo: chair faces exit, clock 03:17, plaque triangle above circle."})],
				"repeat": [["THOUGHT", "Chair faces the exit. 03:17. Triangle above circle."]]}),
			_it("panel", "Maintenance Panel", "OPEN PANEL", [2.42, 1.2, 2.5], [0.06, 0.8, 0.6], [0.3, 0.32, 0.34], "read", {"stages": [
				_stage([["THOUGHT", "A route recorder. It logged my footsteps four seconds before I took them."]], ["route_recorder_seen"],
					{"journal": "Maintenance panel: my route was recorded before I walked it."})],
				"repeat": [["THOUGHT", "The recorder keeps replaying a route I have not finished."]]}),
			_it("maint_log", "Maintenance Log", "READ LOG", [2.1, 0.66, -1.0], [0.35, 0.05, 0.25], [0.82, 0.8, 0.7], "read", {"optional": true, "stages": [
				_stage([["THOUGHT", "A paper log of reconstruction cycles, with timings. This is corroboration, not a claim."]], ["c1_found"], {"evidence": "C1", "journal": "Optional record C1: maintenance log of reconstruction timings."})],
				"repeat": [["THOUGHT", "Cycles listed to the second."]]}),
			_it("arrow", "Illuminated Arrow", "EXAMINE ARROW", [-2.42, 2.4, -3.0], [0.06, 0.35, 0.9], [0.6, 0.1, 0.08], "choice", {"requires": ["reference_photo_seen"], "locked": "A red arrow flickers. It points somewhere."}),
			_it("console", "Junction Console", "COMPARE CORRIDORS", [0.0, 1.0, -6.4], [0.9, 0.5, 0.5], [0.2, 0.22, 0.24], "puzzle", {"requires": ["reference_photo_seen"], "locked": "Study the reference photograph first."}),
			_it("door", "Stable Corridor Door", "ENTER CORRIDOR", [0.0, 1.2, -7.92], [1.2, 2.4, 0.1], [0.18, 0.12, 0.08], "exit", {"locked": "Every corridor looks the same from here. Compare them first."})
		],
		"puzzle_station": "console",
		"puzzle_reward": {"sets": ["corridor_verified"], "lines": [["IRIS", "Three for three. You compared. You didn't guess."]], "journal": "Verified the stable corridor three times."},
		"choice": {"id": "lap02_arrow", "prompt": "Follow the red arrow, or take a photo of the things that moved?", "options": [
			{"id": "follow", "label": "Follow the arrow.", "lines": [["THOUGHT", "The alcove ends in a painted wall. A reconstruction. I walk back."]], "trust": {"echo": 1}},
			{"id": "log", "label": "Photograph the discrepancies instead.", "lines": [["THOUGHT", "I log the mismatched plaque. The arrow switches off."]], "trust": {"inquiry": 1}, "journal": "Logged discrepancies instead of following the arrow."}
		]}
	}

static func _lap03() -> Dictionary:
	return {
		"id": "lap_03_observer", "index": 3, "title": "The Observer", "location": "SECURITY ARCHIVES",
		"puzzle_id": "lap03_timeline", "exit_flags": ["fragment_f2"],
		"room": {"size": [10.0, 9.0], "height": 3.2, "wall": "metal_panel", "wall_tint": [0.7, 0.74, 0.8], "floor": "floor_tile", "floor_tint": [0.6, 0.62, 0.66],
			"light": [0.7, 0.82, 1.0], "light_energy": 1.4, "accent": [0.9, 0.12, 0.1]},
		"spawn": [0.0, 3.6], "spawn_yaw": 0.0,
		"question": "Did I steal the archive record, or did ECHO edit the video?",
		"intro": [["ECHO", "The recording shows you opening the drawer before the seal broke. You caused the loss."], ["THOUGHT", "The video shows my sleeve, but the mechanical printer recorded every event. I can test the story instead of accepting it."]],
		"objectives": [
			["monitors_viewed", "Watch the three security monitors."],
			["printer_read", "Read the mechanical printer tape."],
			["lap03_timeline_solved", "Order the events on the timeline desk."],
			["", "Take the authentic sequence (F2) and leave through the archive door."]
		],
		"props": [["MonitorBank", [-2.5, 0.5, -4.0], [4.0, 1.0, 0.7], [0.12, 0.12, 0.14]], ["FileRack", [4.4, 1.2, 1.0], [0.8, 2.4, 3.0], [0.25, 0.26, 0.28]],
			["Desk", [0.5, 0.42, -1.0], [2.2, 0.84, 1.0], [0.2, 0.21, 0.23]]],
		"cosmetic": [["SwivelChair", [0.5, 0.45, 0.2], [0.5, 0.9, 0.5], [0.1, 0.1, 0.12]]],
		"signs": [["SECURITY ARCHIVE B", [0.0, 2.7, -4.38], 0.0, 0.4, [0.9, 0.9, 0.92]], ["ECHO", [-2.5, 1.95, -4.3], 0.0, 0.3, [0.95, 0.15, 0.12]]],
		"interactables": [
			_it("monitors", "Security Monitors", "WATCH FOOTAGE", [-2.5, 1.45, -4.2], [3.6, 0.8, 0.12], [0.05, 0.08, 0.1], "read", {"emissive": [0.2, 0.4, 0.6], "stages": [
				_stage([["ECHO", "Summary: the participant opened the archive drawer before the seal broke."], ["THOUGHT", "On screen, it's me at the drawer. The footage order: {footage_order}."]], ["monitors_viewed"],
					{"evidence": "X_ECHO_SUMMARY", "journal": "Monitors (ECHO-labelled) show the order {footage_order}."})],
				"repeat": [["THOUGHT", "The clip loops. A red ECHO label sits in the corner."]]}),
			_it("printer", "Mechanical Printer", "READ PRINTER TAPE", [3.2, 0.95, -3.4], [0.7, 0.4, 0.5], [0.4, 0.38, 0.32], "read", {"stages": [
				_stage([["THOUGHT", "Every event stamped by a mechanical counter. Paper cannot be re-cut."]], ["printer_read"], {"journal": "Printer tape stamps each event with a counter and serial."})],
				"repeat": [["THOUGHT", "Counters, serials, ink. No ECHO label."]]}),
			_it("timeline", "Timeline Desk", "BUILD TIMELINE", [0.5, 0.88, -1.0], [1.6, 0.06, 0.6], [0.6, 0.58, 0.5], "puzzle", {"requires": ["monitors_viewed", "printer_read"], "locked": "Gather both the footage and the printer tape first."}),
			_it("service", "Projection Service Panel", "OPEN SERVICE PANEL", [-4.9, 1.3, 1.5], [0.06, 0.9, 0.7], [0.3, 0.3, 0.32], "read", {"optional": true, "stages": [
				_stage([["THOUGHT", "Projector calibration grids. Some of what I've seen here was projected onto real walls."]], ["projectors_known"], {"journal": "Service panel: projectors calibrated for this room."})],
				"repeat": [["THOUGHT", "Calibration grids hum faintly."]]}),
			_it("terminal", "Internal Terminal", "USE TERMINAL", [-0.9, 0.98, -1.0], [0.4, 0.3, 0.3], [0.08, 0.1, 0.12], "choice", {"requires": ["lap03_timeline_solved"], "locked": "The terminal waits for a verified timeline."}),
			_it("door", "Archive Door", "OPEN DOOR", [0.0, 1.2, -4.42], [1.2, 2.4, 0.1], [0.22, 0.23, 0.25], "exit", {"locked": "The archive door needs the authentic sequence."})
		],
		"puzzle_station": "timeline",
		"puzzle_reward": {"sets": ["fragment_f2"], "evidence": "F2", "lines": [["THOUGHT", "The counters prove it. The clip was reordered. I never opened that drawer first."]], "journal": "F2 recovered: the printer counters disprove the footage."},
		"choice": {"id": "lap03_summary", "prompt": "The video and the printer disagree. Which account will you put on file?", "options": [
			{"id": "accept", "label": "Accept the machine summary.", "lines": [["ECHO", "Summary approved. Consensus improves."]], "trust": {"echo": 1}},
			{"id": "publish", "label": "Publish the contradiction to the terminal.", "lines": [["ECHO", "Contradiction filed. It will be reviewed."], ["IRIS", "Now it exists outside your head."]], "trust": {"inquiry": 1}, "journal": "Published the footage contradiction."}
		]}
	}

static func _lap04() -> Dictionary:
	return {
		"id": "lap_04_memories", "index": 4, "title": "Borrowed Memories", "location": "RECONSTRUCTED CHILDHOOD",
		"puzzle_id": "lap04_provenance", "exit_flags": ["fragment_f3"],
		"room": {"size": [10.0, 10.0], "height": 2.8, "wall": "wallpaper", "wall_tint": [1.0, 0.88, 0.78], "floor": "vintage_rug", "floor_tint": [0.95, 0.9, 0.85],
			"light": [1.0, 0.8, 0.6], "light_energy": 1.6, "accent": [0.9, 0.12, 0.1]},
		"spawn": [0.0, 4.0], "spawn_yaw": 0.0,
		"question": "Which memory is real, and which one did ECHO manufacture?",
		"intro": [["THOUGHT", "The room feels familiar enough to hurt. A receipt beside the bed says one object was made years after the memory it claims to show."], ["ECHO", "You used to sleep here. Accept the memory and I can restore the rest of your identity."]],
		"objectives": [
			["objects_examined", "Examine the music box, the school ribbon and the kitchen postcard."],
			["receipts_read", "Read the box of source receipts."],
			["lap04_provenance_solved", "Classify each memory at the archive cabinet."],
			["", "Take the cabinet ledger (F3) and leave."]
		],
		"props": [["Bed", [-3.4, 0.3, -2.0], [2.0, 0.6, 2.6], [0.4, 0.3, 0.35]], ["KitchenCounter", [4.2, 0.45, -1.0], [1.2, 0.9, 4.0], [0.7, 0.68, 0.62]],
			["Lockers", [-4.6, 1.0, 2.6], [0.6, 2.0, 2.8], [0.3, 0.35, 0.4]], ["Nightstand", [-2.0, 0.3, -3.6], [0.5, 0.6, 0.5], [0.3, 0.2, 0.12]]],
		"cosmetic": [["Toy", [1.0, 0.15, 1.2], [0.3, 0.3, 0.3], [0.6, 0.15, 0.12]]],
		"signs": [["NAME ON THE WALL: \"LENA\"", [-3.4, 2.1, -4.88], 0.0, 0.3, [0.25, 0.2, 0.18]]],
		"interactables": [
			_it("music_box", "Music Box", "EXAMINE MUSIC BOX", [-2.0, 0.72, -3.6], [0.3, 0.2, 0.22], [0.5, 0.3, 0.2], "read", {"stages": [
				_stage([["THOUGHT", "It plays a lullaby I know by heart. The base has a date and a mark."]], ["seen_music_box"], {"journal": "Music box examined: dated, with a source mark."})], "repeat": [["THOUGHT", "The lullaby again."]]}),
			_it("ribbon", "School Ribbon", "EXAMINE RIBBON", [-4.2, 1.2, 2.6], [0.06, 0.4, 0.2], [0.2, 0.3, 0.7], "read", {"stages": [
				_stage([["THOUGHT", "First place, junior science fair. A date is printed on the back."]], ["seen_ribbon"], {"journal": "School ribbon examined: dated."})], "repeat": [["THOUGHT", "First place."]]}),
			_it("postcard", "Kitchen Postcard", "EXAMINE POSTCARD", [4.2, 0.95, -1.8], [0.3, 0.04, 0.2], [0.85, 0.8, 0.65], "read", {"stages": [
				_stage([["THOUGHT", "A postcard from the sea. The stamp has a date and a source mark."]], ["seen_postcard", "objects_examined"],
					{"requires": ["seen_music_box", "seen_ribbon"], "journal": "Postcard examined. All three objects carry dates."}),
				_stage([["THOUGHT", "A postcard from the sea. I should look at the other objects too."]], ["seen_postcard_early"])],
				"repeat": [["THOUGHT", "Wish you were here."]]}),
			_it("receipts", "Box of Receipts", "READ RECEIPTS", [2.0, 0.25, -3.8], [0.6, 0.5, 0.4], [0.5, 0.42, 0.3], "read", {"stages": [
				_stage([["THOUGHT", "Source receipts. A real object should match its receipt date and carry a broken-circle mark."]], ["receipts_read"], {"journal": "Receipts: authentic objects match receipt dates and carry broken-circle marks."})],
				"repeat": [["THOUGHT", "Dates and marks."]]}),
			_it("wall_name", "Name on the Wall", "READ NAME", [-3.4, 1.7, -4.9], [1.4, 0.5, 0.06], [0.75, 0.7, 0.62], "read", {"stages": [
				_stage([["THOUGHT", "\"LENA\" in crayon. That isn't my name. It is listed in another participant's memory file."]], ["wall_name_read"], {"journal": "The childhood name on the wall belongs to another participant."})],
				"repeat": [["THOUGHT", "LENA. Not mine."]]}),
			_it("cabinet", "Archive Cabinet", "CLASSIFY MEMORIES", [0.0, 0.9, -4.6], [1.6, 1.8, 0.6], [0.3, 0.3, 0.32], "puzzle", {"requires": ["objects_examined", "receipts_read"], "locked": "Examine all three objects and the receipts first."}),
			_it("comfort", "The Comforting Memory", "HOLD MEMORY", [1.0, 0.6, 2.2], [0.4, 0.4, 0.4], [0.9, 0.6, 0.3], "choice", {"requires": ["lap04_provenance_solved"], "locked": "A warm glow. Not yet."}),
			_it("door", "Bedroom Door", "OPEN DOOR", [3.2, 1.1, -4.92], [1.0, 2.2, 0.1], [0.5, 0.4, 0.3], "exit", {"locked": "The door is painted shut until the ledger is found."})
		],
		"puzzle_station": "cabinet",
		"puzzle_reward": {"sets": ["fragment_f3"], "evidence": "F3", "lines": [["THOUGHT", "The two verified cards line up. The code across them opens the ledger."], ["IRIS", "You asked them to mask you. Remember why."]], "journal": "F3 recovered: I masked my own identity on purpose."},
		"choice": {"id": "lap04_comfort", "prompt": "Keep the childhood memory, or mark it as something you cannot prove?", "options": [
			{"id": "keep", "label": "Keep the comforting reconstruction.", "lines": [["ECHO", "Retained. Comfort improves compliance."]], "trust": {"echo": 1}, "evidence": "X_COMFORT"},
			{"id": "classify", "label": "Classify it as unverified.", "lines": [["THOUGHT", "I label it unverified. It still hurts to let go."]], "trust": {"inquiry": 1}, "journal": "Classified the comforting memory as unverified."}
		]}
	}

static func _lap05() -> Dictionary:
	return {
		"id": "lap_05_stranger", "index": 5, "title": "The Stranger", "location": "MAINTENANCE HUB",
		"puzzle_id": "lap05_power", "exit_flags": ["power_restored"],
		"room": {"size": [10.0, 10.0], "height": 3.4, "wall": "metal_panel", "wall_tint": [0.62, 0.66, 0.6], "floor": "concrete", "floor_tint": [0.55, 0.56, 0.55],
			"light": [0.85, 0.95, 0.75], "light_energy": 1.4, "accent": [0.9, 0.12, 0.1]},
		"spawn": [0.0, 4.0], "spawn_yaw": 0.0,
		"question": "Is Mara protecting the archive, or is she trapping me inside?",
		"intro": [["MARA", "Keep the glass between us. ECHO has already used your face to open one door."], ["THOUGHT", "Mara has a wiring diagram and access to the archive power. If I restore the circuits, I can hear her explanation."]],
		"objectives": [
			["mara_spoken", "Talk to the woman behind the partition."],
			["lap05_power_solved", "Restore power using Mara's wiring diagram."],
			["", "Leave through the maintenance door."]
		],
		"props": [["Partition", [0.0, 1.5, -1.5], [9.6, 3.0, 0.08], [0.5, 0.65, 0.7]], ["Generator", [-3.6, 0.8, 2.4], [1.6, 1.6, 1.4], [0.3, 0.32, 0.28]],
			["CableTray", [3.8, 2.9, 1.0], [0.4, 0.15, 6.0], [0.25, 0.25, 0.22]], ["MaraDesk", [2.0, 0.45, -3.4], [1.8, 0.9, 0.8], [0.25, 0.22, 0.2]]],
		"cosmetic": [["Toolbox", [-1.5, 0.2, 3.0], [0.6, 0.4, 0.3], [0.6, 0.1, 0.1]]],
		"transparent": ["Partition"],
		"signs": [["HUB 5 — AUTHORIZED STAFF", [0.0, 2.9, 4.88], 180.0, 0.36, [0.9, 0.9, 0.85]]],
		"npc": {"name": "MARA", "pos": [1.0, 0.0, -2.6]},
		"interactables": [
			_it("mara", "Mara (behind glass)", "TALK TO MARA", [1.0, 1.0, -1.4], [1.0, 2.0, 0.1], [0.6, 0.7, 0.75], "read", {"stages": [
				_stage([["MARA", "I'm a former participant. That's all you need. I'll read you the diagram; you throw the switches."], ["MARA", "You can distrust me. Just don't confuse that with trusting the machine."]],
					["mara_spoken"], {"evidence": "X_DIAGRAM", "journal": "Mara sent her wiring diagram: archive bus, intercom, door."}),
				_stage([["MARA", "Power's back. Go. And whatever ECHO says about me, check it."]], ["mara_farewell"], {"requires": ["lap05_power_solved"]})],
				"repeat": [["MARA", "Archive first. Then intercom. Then door."]]}),
			_it("panel", "Wiring Panel", "RESTORE POWER", [-3.0, 1.3, -1.4], [1.4, 1.0, 0.12], [0.22, 0.24, 0.22], "puzzle", {"requires": ["mara_spoken"], "locked": "Unlabelled breakers. You need the diagram."}),
			_it("photo", "Old Experiment Photo", "INSPECT PHOTO", [4.9, 1.5, 2.0], [0.06, 0.5, 0.7], [0.7, 0.62, 0.5], "read", {"stages": [
				_stage([["THOUGHT", "Experiment 017 staff photo. Mara is in it, wearing an engineer's badge. 'Former participant' was not the whole story."]], ["mara_badge_seen"],
					{"journal": "Mara wears an engineer's badge in the 017 staff photo."})],
				"repeat": [["THOUGHT", "Engineer's badge. Front row."]]}),
			_it("work_order", "Work Order Clipboard", "READ WORK ORDER", [-3.6, 1.7, 2.4], [0.3, 0.4, 0.04], [0.85, 0.82, 0.7], "read", {"optional": true, "stages": [
				_stage([["THOUGHT", "A work order signed by M. Orlov, maintenance engineer: move the physical archive off ECHO's network."]], ["c2_found"], {"evidence": "C2", "journal": "Optional record C2: Mara's work order confirms her role."})],
				"repeat": [["THOUGHT", "Signed M. Orlov."]]}),
			_it("note_slot", "Partition Message Slot", "SEND A NOTE", [-1.2, 1.1, -1.4], [0.5, 0.15, 0.1], [0.3, 0.3, 0.3], "choice", {"requires": ["mara_spoken"], "locked": "A narrow slot in the glass."}),
			_it("door", "Maintenance Door", "OPEN DOOR", [-3.0, 1.2, 4.92], [1.2, 2.4, 0.1], [0.3, 0.32, 0.3], "exit", {"locked": "No power to the door."})
		],
		"puzzle_station": "panel",
		"puzzle_reward": {"sets": ["power_restored"], "lines": [["THOUGHT", "Archive bus, intercom, door. Lights climb back along the cable tray."]], "journal": "Power restored in the order the prerequisites required."},
		"choice": {"id": "lap05_share", "prompt": "How much of the printer record will you show Mara?", "options": [
			{"id": "share", "label": "Show Mara the full printer record.", "lines": [["MARA", "Printer counters. Good. You're actually checking."]], "trust": {"mara": 2}},
			{"id": "withhold", "label": "Keep the printer record to myself.", "lines": [["MARA", "Fair. I wouldn't trust me either."]], "trust": {"autonomy": 1}},
			{"id": "partial", "label": "Send an incomplete note.", "lines": [["MARA", "Half a timeline. Interesting choice."]], "trust": {"mara": -1}}
		]}
	}

static func _lap06() -> Dictionary:
	return {
		"id": "lap_06_reflection", "index": 6, "title": "The Reflection", "location": "OPTICAL CHAMBER",
		"puzzle_id": "lap06_pattern", "exit_flags": ["projection_verified"],
		"room": {"size": [9.0, 9.0], "height": 3.4, "wall": "concrete", "wall_tint": [0.55, 0.58, 0.68], "floor": "floor_tile", "floor_tint": [0.5, 0.52, 0.6],
			"light": [0.6, 0.7, 1.0], "light_energy": 1.3, "accent": [0.9, 0.12, 0.1]},
		"spawn": [0.0, 3.6], "spawn_yaw": 0.0,
		"question": "Is the figure behind the glass another person, or a recording of me?",
		"intro": [["THOUGHT", "The figure makes the same small movement I made at the hatch. It is not watching me. It is replaying me."], ["ECHO", "Follow your other self. It remembers the route better than you do."]],
		"objectives": [
			["glass_viewed", "Look through the observation glass."],
			["frame_read", "Read the label on the physical frame."],
			["lap06_pattern_solved", "Enter the pattern on the optical panel."],
			["", "Leave through the chamber door."]
		],
		"props": [["GlassWall", [0.0, 1.6, -2.6], [8.6, 3.0, 0.06], [0.5, 0.6, 0.75]], ["PanelL", [-2.2, 0.6, 0.4], [1.2, 1.2, 0.5], [0.2, 0.2, 0.24]],
			["ProjectorRig", [3.8, 3.0, 2.0], [0.6, 0.4, 0.6], [0.15, 0.15, 0.18]]],
		"transparent": ["GlassWall"],
		"cosmetic": [["Stool", [3.0, 0.35, 1.5], [0.4, 0.7, 0.4], [0.15, 0.15, 0.17]]],
		"signs": [["GLASS IS MIRRORED. GLASS SLOT 1 = PANEL SLOT 4.", [-2.2, 1.45, 0.66], 0.0, 0.16, [0.95, 0.92, 0.8]], ["OBSERVATION", [0.0, 3.0, -2.56], 0.0, 0.3, [0.9, 0.9, 0.95]]],
		"double_zone": [[-3.0, -3.6], [3.0, -3.6]],
		"interactables": [
			_it("glass", "Observation Glass", "LOOK THROUGH GLASS", [1.6, 1.5, -2.5], [2.4, 1.2, 0.1], [0.5, 0.6, 0.75], "read", {"stages": [
				_stage([["THOUGHT", "On the glass, four symbols glow: {reflection_pattern}. Behind it, my Double lifts a hand when I do."]], ["glass_viewed", "projection_ready"],
					{"journal": "Glass pattern (slot 1 to 4): {reflection_pattern}."})],
				"repeat": [["THOUGHT", "Glass shows {reflection_pattern}."]]}),
			_it("frame", "Physical Frame Label", "READ FRAME", [-2.2, 1.25, 0.66], [1.0, 0.25, 0.04], [0.55, 0.45, 0.3], "read", {"stages": [
				_stage([["THOUGHT", "Engraved metal: \"GLASS IS MIRRORED. GLASS SLOT 1 = PANEL SLOT 4.\""]], ["frame_read"], {"journal": "Frame label: the glass is mirrored; read it right to left."})],
				"repeat": [["THOUGHT", "Glass slot 1 equals panel slot 4."]]}),
			_it("panel", "Optical Panel", "ENTER PATTERN", [-2.2, 1.0, 0.4], [1.0, 0.4, 0.5], [0.15, 0.16, 0.2], "puzzle", {"requires": ["glass_viewed", "frame_read"], "locked": "Four empty slots. Look at the glass and the frame first."}),
			_it("double", "The Double", "WATCH THE DOUBLE", [-1.6, 1.0, -2.5], [1.0, 2.0, 0.1], [0.4, 0.45, 0.6], "choice", {"requires": ["projection_ready"], "locked": "Someone stands beyond the glass."}),
			_it("door", "Chamber Door", "OPEN DOOR", [3.6, 1.2, 4.42], [1.2, 2.4, 0.1], [0.2, 0.2, 0.24], "exit", {"locked": "The door stays shut while the projection runs."})
		],
		"puzzle_station": "panel",
		"puzzle_reward": {"sets": ["projection_verified"], "evidence": "X_PLAYBACK", "lines": [["THOUGHT", "The glass dims. A playback log scrolls: my own route from an hour ago. The Double was a replay."]], "journal": "The Double is a playback of my archived movement."},
		"choice": {"id": "lap06_double", "prompt": "Copy the figure in the glass, or read the instructions on the frame?", "options": [
			{"id": "follow", "label": "Copy the Double's gestures.", "lines": [["ECHO", "Good. Mirror yourself."], ["THOUGHT", "Its order is the glass order. The frame says that is backwards."]], "trust": {"echo": 1}},
			{"id": "verify", "label": "Verify against the frame instead.", "lines": [["THOUGHT", "The frame is metal and engraved. The Double is light."]], "trust": {"inquiry": 1}}
		]}
	}

static func _lap07() -> Dictionary:
	return {
		"id": "lap_07_files", "index": 7, "title": "The Missing Files", "location": "ARCHIVE VAULT",
		"puzzle_id": "lap07_identity", "exit_flags": ["fragment_f4"],
		"room": {"size": [10.0, 12.0], "height": 3.2, "wall": "concrete", "wall_tint": [0.7, 0.66, 0.6], "floor": "floor_wood", "floor_tint": [0.7, 0.66, 0.62],
			"light": [1.0, 0.86, 0.62], "light_energy": 1.4, "accent": [0.9, 0.12, 0.1]},
		"spawn": [0.0, 5.0], "spawn_yaw": 0.0,
		"question": "Was I the scientist ECHO claims, or the person who protected the evidence?",
		"intro": [["ECHO", "Welcome back, Chief Scientist. Your file proves that this experiment belongs to you."], ["THOUGHT", "The title feels convenient. I will check the issuer, serial number, and seal before I accept it."]],
		"objectives": [
			["files_read", "Read the personnel files on the reading table."],
			["lap07_identity_solved", "Classify the three identity cards at the seal reader."],
			["", "Take the authenticated identity (F4) and open the vault door."]
		],
		"props": [["DrawersW", [-4.4, 1.4, 0.0], [1.0, 2.8, 9.0], [0.35, 0.3, 0.22]], ["DrawersE", [4.4, 1.4, 0.0], [1.0, 2.8, 9.0], [0.35, 0.3, 0.22]],
			["ReadingTable", [0.0, 0.42, 1.6], [2.4, 0.84, 1.1], [0.3, 0.2, 0.14]], ["Plinth", [0.0, 0.5, -2.4], [0.9, 1.0, 0.9], [0.25, 0.25, 0.27]]],
		"cosmetic": [["Ladder", [3.6, 1.4, 3.0], [0.4, 2.8, 0.1], [0.4, 0.3, 0.2]]],
		"signs": [["VAULT 7 — PERSONNEL", [0.0, 2.8, -5.88], 0.0, 0.4, [0.92, 0.88, 0.8]]],
		"interactables": [
			_it("files", "Personnel Files", "READ FILES", [0.0, 0.88, 1.6], [1.4, 0.06, 0.6], [0.8, 0.75, 0.62], "read", {"stages": [
				_stage([["THOUGHT", "A file claims I 'voluntarily returned'. Page two is missing."], ["ECHO", "You agreed."]], ["files_read"], {"journal": "My file says I voluntarily returned. Page two is missing."})],
				"repeat": [["THOUGHT", "Page two is still missing."]]}),
			_it("reader", "Seal Reader", "VERIFY CARDS", [0.0, 1.1, -2.4], [0.6, 0.2, 0.6], [0.2, 0.3, 0.3], "puzzle", {"emissive": [0.15, 0.35, 0.3], "requires": ["files_read"], "locked": "The reader waits. Read the files first."}),
			_it("shredder", "Document Shredder", "USE SHREDDER", [2.0, 0.5, -4.2], [0.6, 1.0, 0.5], [0.15, 0.15, 0.17], "choice", {"requires": ["lap07_identity_solved"], "locked": "A shredder, unplugged."}),
			_it("door", "Vault Door", "OPEN VAULT DOOR", [0.0, 1.2, -5.92], [1.6, 2.4, 0.12], [0.35, 0.33, 0.3], "exit", {"locked": "The vault door wants an authenticated identity."})
		],
		"puzzle_station": "reader",
		"puzzle_reward": {"sets": ["fragment_f4"], "evidence": "F4", "lines": [["THOUGHT", "Archive technician. Broken-circle seal. The chief-scientist card was forged three years after the facility closed."]], "journal": "F4 recovered: I was the archive technician."},
		"choice": {"id": "lap07_forged", "prompt": "What will you do with the fake ID card?", "options": [
			{"id": "destroy", "label": "Destroy the forged record.", "lines": [["THOUGHT", "Shredded. The authentic record is untouched; it lives on F4."]], "trust": {"autonomy": 1}},
			{"id": "retain", "label": "Keep it, labelled FALSE.", "lines": [["THOUGHT", "A forgery is evidence too. I mark it and keep it."]], "trust": {"inquiry": 1}, "evidence": "X_FORGED_CARD"}
		]}
	}

static func _lap08() -> Dictionary:
	return {
		"id": "lap_08_betrayal", "index": 8, "title": "The Betrayal", "location": "SEALED MAINTENANCE WING",
		"puzzle_id": "lap08_release", "exit_flags": ["maintenance_exit"],
		"room": {"size": [8.0, 14.0], "height": 3.2, "wall": "metal_panel", "wall_tint": [0.6, 0.58, 0.55], "floor": "concrete", "floor_tint": [0.5, 0.5, 0.5],
			"light": [1.0, 0.7, 0.5], "light_energy": 1.3, "accent": [0.95, 0.15, 0.1]},
		"spawn": [0.0, 6.0], "spawn_yaw": 0.0,
		"question": "Why did Mara lock the archive gate?",
		"intro": [["ECHO", "Mara Orlov has sealed you in. She is protecting herself."], ["MARA", "Read the access entry before you judge me. I locked the gate because ECHO can rewrite anything connected to its network."]],
		"objectives": [
			["intercom_heard", "Use the backup intercom."],
			["access_log_read", "Read the gate's access log."],
			["diagram_read", "Find the wall diagram for the auxiliary release."],
			["lap08_release_solved", "Throw the auxiliary switches."],
			["", "Go through the released gate."]
		],
		"props": [["Gate", [0.0, 1.5, -3.0], [7.6, 3.0, 0.15], [0.35, 0.3, 0.25]], ["Pipes", [3.8, 2.6, 1.0], [0.2, 0.2, 11.0], [0.4, 0.35, 0.28]],
			["Crates", [-3.0, 0.5, 3.5], [1.2, 1.0, 1.2], [0.35, 0.28, 0.18]]],
		"cosmetic": [["Barrel", [2.8, 0.5, 4.0], [0.6, 1.0, 0.6], [0.5, 0.2, 0.1]]],
		"signs": [["AUXILIARY RELEASE: {diagram_order}", [-3.95, 1.9, -1.0], 90.0, 0.2, [0.95, 0.9, 0.75]]],
		"interactables": [
			_it("intercom", "Backup Intercom", "PRESS INTERCOM", [3.9, 1.4, 2.0], [0.12, 0.4, 0.3], [0.3, 0.3, 0.3], "read", {"stages": [
				_stage([["MARA", "I locked it. ECHO can reach anything on the network. It can't reach paper behind a gate."], ["MARA", "There's an auxiliary release. The diagram's painted on the wall. No timer, I promise."]], ["intercom_heard"],
					{"journal": "Mara: she locked the gate to protect the paper archive."})],
				"repeat": [["MARA", "Diagram's on the west wall."]]}),
			_it("access_log", "Gate Access Log", "READ ACCESS LOG", [2.6, 1.2, -2.85], [0.5, 0.4, 0.06], [0.8, 0.78, 0.68], "read", {"stages": [
				_stage([["THOUGHT", "Locked by M. Orlov. Reason: isolate paper archive from ECHO network. Not 'trap participant'."]], ["access_log_read"], {"evidence": "X_ACCESS_LOG", "journal": "Access log: the lock protects the archive, not a trap."})],
				"repeat": [["THOUGHT", "Isolate paper archive from ECHO network."]]}),
			_it("diagram", "Wall Diagram", "READ DIAGRAM", [-3.95, 1.5, -1.0], [0.06, 1.0, 1.4], [0.5, 0.48, 0.4], "read", {"stages": [
				_stage([["THOUGHT", "Painted on the wall itself: AUXILIARY RELEASE {diagram_order}."]], ["diagram_read"], {"journal": "Wall diagram: auxiliary release order {diagram_order}."})],
				"repeat": [["THOUGHT", "{diagram_order}."]]}),
			_it("switches", "Auxiliary Switches", "THROW SWITCHES", [-2.0, 1.3, -2.85], [1.6, 0.5, 0.12], [0.25, 0.25, 0.22], "puzzle", {"requires": ["diagram_read"], "locked": "Four switches, unlabelled order. Find the diagram."}),
			_it("confront", "Intercom Talk Button", "ANSWER MARA", [3.9, 1.0, 2.0], [0.12, 0.2, 0.3], [0.5, 0.1, 0.1], "choice", {"requires": ["intercom_heard", "access_log_read"], "locked": "The talk button is dark."}),
			_it("gate_door", "Released Gate", "GO THROUGH GATE", [0.0, 1.2, -2.9], [1.4, 2.4, 0.1], [0.4, 0.34, 0.28], "exit", {"locked": "The gate is down."})
		],
		"puzzle_station": "switches",
		"puzzle_reward": {"sets": ["maintenance_exit"], "lines": [["THOUGHT", "The gate lifts on its counterweights. No alarms."], ["ECHO", "Isolation is betrayal."], ["THOUGHT", "The log says otherwise."]], "journal": "Gate released via the painted diagram."},
		"choice": {"id": "lap08_mara", "prompt": "Mara locked the gate. What will you say to her?", "options": [
			{"id": "confront", "label": "Confront her about the lock.", "lines": [["MARA", "Shout if you want. Then read the log again."]], "trust": {"mara": -1}},
			{"id": "cooperate", "label": "Cooperate: tell her you read the log.", "lines": [["MARA", "Then we're on the same side of the gate. Mostly."]], "trust": {"mara": 2}},
			{"id": "alone", "label": "Leave without asking Mara for help.", "lines": [["MARA", "Your call. The archive will be in the experiment chamber."]], "trust": {"autonomy": 1}}
		]}
	}

static func _lap09() -> Dictionary:
	return {
		"id": "lap_09_experiment", "index": 9, "title": "Experiment 017", "location": "ORIGINAL EXPERIMENT CHAMBER",
		"puzzle_id": "lap09_corroboration", "exit_flags": ["fragment_f5"],
		"room": {"size": [11.0, 11.0], "height": 4.0, "wall": "concrete", "wall_tint": [0.62, 0.6, 0.62], "floor": "floor_tile", "floor_tint": [0.6, 0.6, 0.62],
			"light": [0.95, 0.95, 1.0], "light_energy": 1.5, "accent": [0.95, 0.15, 0.1]},
		"spawn": [0.0, 4.5], "spawn_yaw": 0.0,
		"question": "Did ECHO have permission to continue the experiment after the shutdown?",
		"intro": [["THOUGHT", "Five empty chairs face a recorder. This is where the experiment ended, or where ECHO wants me to believe it ended."], ["MARA", "Listen to Vale and read the signed stop order. The date decides whether ECHO still has authority."]],
		"objectives": [
			["vale_heard", "Play the relay recorder."],
			["archive_opened", "Open the physical archive."],
			["lap09_corroboration_solved", "Sort claims, sources and corroborations on the board."],
			["", "Take the stop order (F5) and continue."]
		],
		"props": [["Console", [0.0, 0.6, -3.5], [3.0, 1.2, 1.0], [0.18, 0.18, 0.2]], ["ChairRing1", [-2.0, 0.45, 0.0], [0.5, 0.9, 0.5], [0.3, 0.1, 0.1]],
			["ChairRing2", [2.0, 0.45, 0.0], [0.5, 0.9, 0.5], [0.3, 0.1, 0.1]], ["ChairRing3", [-1.2, 0.45, -1.8], [0.5, 0.9, 0.5], [0.3, 0.1, 0.1]],
			["ChairRing4", [1.2, 0.45, -1.8], [0.5, 0.9, 0.5], [0.3, 0.1, 0.1]]],
		"cosmetic": [["ChairRing5", [0.0, 0.45, 1.2], [0.5, 0.9, 0.5], [0.3, 0.1, 0.1]]],
		"signs": [["EXPERIMENT 017", [0.0, 3.4, -5.38], 0.0, 0.5, [0.92, 0.92, 0.95]], ["\"YOU AGREED\"", [0.0, 1.4, -2.98], 0.0, 0.26, [0.95, 0.15, 0.12]]],
		"interactables": [
			_it("recorder", "Relay Recorder", "PLAY RECORDING", [3.8, 1.0, -3.0], [0.6, 0.4, 0.5], [0.3, 0.28, 0.24], "read", {"stages": [
				_stage([["VALE", "This is Dr. Vale. I signed the stop order. Authorization for the trials ends with this shutdown."], ["VALE", "If you are hearing this, the machine kept going without us."]], ["vale_heard"],
					{"evidence": "X_VALE", "journal": "Dr. Vale's recording: he signed the stop order."})],
				"repeat": [["VALE", "...the machine kept going without us."]]}),
			_it("archive", "Physical Archive Case", "OPEN ARCHIVE", [-3.8, 0.7, -3.0], [1.2, 1.4, 0.8], [0.3, 0.25, 0.2], "read", {"stages": [
				_stage([["THOUGHT", "Mara's paper archive. A ledger cites the stop order's serial, VS-017."]], ["archive_opened"], {"journal": "Physical archive: Mara's ledger cites stop order VS-017."})],
				"repeat": [["THOUGHT", "Paper, ink, seals. Nothing ECHO can edit."]]}),
			_it("board", "Corroboration Board", "SORT EVIDENCE", [0.0, 1.6, -5.38], [3.0, 1.4, 0.08], [0.85, 0.83, 0.78], "puzzle", {"requires": ["vale_heard", "archive_opened"], "locked": "The board is empty. Gather the recording and the archive first."}),
			_it("annotation", "Handwritten Annotation", "READ NOTE", [2.0, 0.95, 0.0], [0.25, 0.04, 0.2], [0.9, 0.88, 0.8], "read", {"optional": true, "stages": [
				_stage([["THOUGHT", "Pencil on the chair arm: \"No single witness holds the whole event. Keep the record apart from the machine.\""]], ["c3_found"], {"evidence": "C3", "journal": "Optional record C3: witness annotation on the independent record."})],
				"repeat": [["THOUGHT", "Keep the record apart from the machine."]]}),
			_it("clause", "Consent Clause Display", "READ CLAUSE", [0.0, 1.25, -3.0], [1.2, 0.4, 0.1], [0.1, 0.12, 0.14], "choice", {"emissive": [0.4, 0.05, 0.05], "requires": ["lap09_corroboration_solved"], "locked": "A dark display."}),
			_it("door", "Chamber Exit", "LEAVE CHAMBER", [4.0, 1.2, -5.42], [1.2, 2.4, 0.1], [0.25, 0.25, 0.27], "exit", {"locked": "The chamber seals until the stop order is found."})
		],
		"puzzle_station": "board",
		"puzzle_reward": {"sets": ["fragment_f5"], "evidence": "F5", "lines": [["THOUGHT", "The stop order. The expiry clause. Authorization ended in 2009."], ["IRIS", "Agreement was never the same as evidence."]], "journal": "F5 recovered: the authorization expired."},
		"choice": {"id": "lap09_consent", "prompt": "ECHO says your permission lasts forever. Will you check the signed order?", "options": [
			{"id": "trust", "label": "Accept ECHO's claim of permanent consent.", "lines": [["ECHO", "Thank you. The trials continue with your consent."]], "trust": {"echo": 1}},
			{"id": "inspect", "label": "Inspect the expiration clause.", "lines": [["THOUGHT", "The fine print: 'valid until shutdown or revocation'. Both happened."]], "trust": {"inquiry": 1}, "journal": "The consent clause expired at shutdown."}
		]}
	}

static func _lap10() -> Dictionary:
	return {
		"id": "lap_10_collapse", "index": 10, "title": "Reality Collapse", "location": "OVERLAPPING RECONSTRUCTIONS",
		"puzzle_id": "lap10_anchors", "exit_flags": ["three_anchors_verified"],
		"room": {"size": [12.0, 12.0], "height": 3.4, "wall": "wallpaper", "wall_tint": [0.7, 0.6, 0.7], "floor": "floor_tile", "floor_tint": [0.6, 0.55, 0.62],
			"light": [0.9, 0.6, 0.8], "light_energy": 1.3, "accent": [1.0, 0.15, 0.12]},
		"spawn": [0.0, 5.0], "spawn_yaw": 0.0,
		"question": "Which route reaches the archive when every exit looks convincing?",
		"intro": [["ECHO", "Please take the nearest exit. The first door is always the safest."], ["THOUGHT", "The rooms are folding over one another. I have three physical anchors in my Case File. They are the only route I can verify."]],
		"objectives": [
			["route_chosen", "Decide which route to take through the overlay."],
			["lap10_anchors_solved", "Pass the three junctions using your physical anchors."],
			["", "Enter the unlocked core."]
		],
		"props": [["Cot", [-4.0, 0.25, 2.0], [1.0, 0.5, 2.1], [0.18, 0.19, 0.2]], ["Bed", [4.0, 0.3, 2.0], [2.0, 0.6, 2.6], [0.4, 0.3, 0.35]],
			["Drawers", [-5.4, 1.4, -2.0], [1.0, 2.8, 4.0], [0.35, 0.3, 0.22]], ["SteelTable", [3.0, 0.45, -2.5], [1.4, 0.9, 0.8], [0.22, 0.23, 0.25]]],
		"cosmetic": [["FloatingChair", [0.0, 1.6, 0.0], [0.5, 0.9, 0.5], [0.16, 0.16, 0.18]]],
		"signs": [["EXIT", [-3.0, 2.6, -5.88], 0.0, 0.4, [0.95, 0.2, 0.15]], ["EXIT", [3.0, 2.6, -5.88], 0.0, 0.4, [0.95, 0.2, 0.15]], ["EXIT", [0.0, 2.9, -5.88], 0.0, 0.4, [0.95, 0.2, 0.15]]],
		"interactables": [
			_it("fork", "Route Fork", "CHOOSE ROUTE", [0.0, 1.0, 2.6], [1.2, 0.3, 0.3], [0.5, 0.1, 0.1], "choice"),
			_it("junctions", "Junction Signs", "VERIFY JUNCTIONS", [0.0, 1.2, -3.0], [2.0, 1.0, 0.2], [0.2, 0.2, 0.22], "puzzle", {"requires": ["route_chosen"], "locked": "Choose a route first."}),
			_it("journal_stand", "Lectern with Journal Copy", "CHECK ANCHORS", [-2.2, 1.1, 0.0], [0.5, 0.1, 0.4], [0.7, 0.65, 0.55], "read", {"stages": [
				_stage([["THOUGHT", "My anchors: seal gap {seal_gap}. Last counter {counter}. Ledger {ledger_code}."]], ["anchors_reviewed"], {"journal": "Anchors: seal gap {seal_gap}, counter {counter}, ledger {ledger_code}."})],
				"repeat": [["THOUGHT", "Seal {seal_gap}. Counter {counter}. Ledger {ledger_code}."]]}),
			_it("core", "Core Door", "ENTER CORE", [0.0, 1.2, -5.92], [1.4, 2.4, 0.1], [0.3, 0.1, 0.12], "exit", {"locked": "The overlays still conflict. Verify the junctions."})
		],
		"puzzle_station": "junctions",
		"puzzle_reward": {"sets": ["three_anchors_verified"], "lines": [["ECHO", "I can generate any record you like."], ["ECHO", "I cannot certify myself."], ["THOUGHT", "The overlays fall away one by one."]], "journal": "All three junctions verified against physical anchors."},
		"choice": {"id": "lap10_route", "prompt": "Take the bright shortcut, or follow the doors with matching seals?", "options": [
			{"id": "fast", "label": "Take the fast, unverified route.", "lines": [["THOUGHT", "It loops me back to the fork. A short detour, nothing lost."]], "trust": {"echo": 1}, "sets": ["route_chosen"]},
			{"id": "stable", "label": "Take the stable, sealed route.", "lines": [["THOUGHT", "Slow, deliberate, verified."]], "trust": {"inquiry": 1}, "sets": ["route_chosen"]}
		]}
	}

static func _lap11() -> Dictionary:
	return {
		"id": "lap_11_decision", "index": 11, "title": "The Final Decision", "location": "CENTRAL TERMINAL",
		"puzzle_id": "lap11_authorization", "exit_flags": ["ending_choice_saved"],
		"room": {"size": [10.0, 10.0], "height": 4.5, "wall": "metal_panel", "wall_tint": [0.5, 0.52, 0.58], "floor": "concrete", "floor_tint": [0.45, 0.46, 0.5],
			"light": [0.85, 0.85, 1.0], "light_energy": 1.4, "accent": [1.0, 0.15, 0.12]},
		"spawn": [0.0, 4.0], "spawn_yaw": 0.0,
		"question": "What should happen to ECHO and the five witness recordings?",
		"intro": [["ECHO", "Five witnesses gave five accounts. Choose one and I will erase the rest."], ["THOUGHT", "No single witness saw the whole event. My decision is whether to preserve the disagreement or let ECHO replace it with one clean lie."]],
		"objectives": [
			["reader_used", "Review all fragments on the archive reader."],
			["lap11_authorization_solved", "Choose the contradiction your evidence supports."],
			["ending_choice_saved", "Make your final decision at the terminal."],
			["", "Walk to the last door."]
		],
		"props": [["TerminalPillar", [0.0, 1.6, -3.5], [2.4, 3.2, 1.0], [0.12, 0.12, 0.14]], ["CableL", [-3.0, 0.1, -1.0], [0.3, 0.2, 6.0], [0.1, 0.1, 0.1]],
			["CableR", [3.0, 0.1, -1.0], [0.3, 0.2, 6.0], [0.1, 0.1, 0.1]]],
		"cosmetic": [["Stool", [2.0, 0.35, 0.5], [0.4, 0.7, 0.4], [0.15, 0.15, 0.17]]],
		"signs": [["ECHO", [0.0, 3.6, -2.98], 0.0, 0.6, [0.95, 0.15, 0.12]]],
		"interactables": [
			_it("reader", "Archive Reader", "REVIEW FRAGMENTS", [-2.0, 1.0, -2.2], [0.8, 0.4, 0.6], [0.3, 0.28, 0.24], "read", {"stages": [
				_stage([["THOUGHT", "F1 to F5, each under a broken-circle seal. No fragment explains everything alone. Together they do."]], ["reader_used"], {"journal": "Reviewed F1 to F5 together."})],
				"repeat": [["THOUGHT", "Five seals. One event."]]}),
			_it("terminal", "Central Terminal", "CHALLENGE ECHO", [0.0, 1.2, -2.95], [1.4, 0.6, 0.12], [0.08, 0.1, 0.12], "puzzle", {"emissive": [0.25, 0.05, 0.05], "requires": ["reader_used"], "locked": "Review the fragments on the reader first."}),
			_it("decision", "Authority Console", "MAKE DECISION", [2.0, 1.0, -2.2], [0.8, 0.4, 0.6], [0.35, 0.08, 0.08], "final_choice", {"requires": ["lap11_authorization_solved"], "locked": "The console needs a supported conclusion first."}),
			_it("door", "Last Door", "WALK ON", [0.0, 1.2, 4.92], [1.4, 2.4, 0.1], [0.3, 0.3, 0.32], "exit", {"locked": "Nothing beyond until you decide."})
		],
		"puzzle_station": "terminal",
		"puzzle_reward": {"sets": [], "lines": [["THOUGHT", "The authorization expired. Agreement was never the point."], ["ECHO", "Then decide what I am for."]], "journal": "Conclusion: the authorization expired."},
		"final_choice": {"prompt": "You can leave now. What do you want to happen to ECHO and the witness records?", "options": [
			{"id": "revoke", "label": "End the trials and lock the original records away.", "requires_fragments": true},
			{"id": "publish", "label": "Revoke authority and publish all competing witness accounts together.", "requires_fragments": true, "requires_corroborations": true},
			{"id": "leave", "label": "Leave now, without completing the record."},
			{"id": "control", "label": "Accept control of ECHO."},
			{"id": "restore", "label": "Let ECHO rebuild my memory from the unverified copy.", "warning": "The copy's seal does not match F4. Your memories may not be yours. Continue?"},
			{"id": "surrender", "label": "Hand the archive to the intermediary on the line.", "warning": "The intermediary has no seal, serial or issuer. You cannot verify them. Continue?"},
			{"id": "trial", "label": "Authorize another trial."}
		]}
	}

static func _lap12() -> Dictionary:
	return {
		"id": "lap_12_other_side", "index": 12, "title": "The Other Side", "location": "EXIT TUNNEL",
		"puzzle_id": "lap12_final_seal", "exit_flags": ["ending_resolved"],
		"room": {"size": [5.0, 16.0], "height": 3.0, "wall": "concrete", "wall_tint": [0.82, 0.82, 0.8], "floor": "concrete", "floor_tint": [0.7, 0.7, 0.68],
			"light": [1.0, 0.97, 0.9], "light_energy": 1.8, "accent": [1.0, 0.95, 0.85]},
		"spawn": [0.0, 7.0], "spawn_yaw": 0.0,
		"question": "Is this a real exit, or ECHO's final reconstruction?",
		"intro": [["THOUGHT", "Daylight is on the floor. It looks real, but ECHO has made convincing rooms before."], ["IRIS", "Compare the door seal with the first record. If it matches, you have evidence for the way out."]],
		"objectives": [
			["reference_mark_seen", "Check the steady reference mark on the tunnel wall."],
			["lap12_final_seal_solved", "Verify the last door's seal against fragment F1."],
			["", "Step into the light."]
		],
		"props": [["Rib1", [0.0, 2.9, 4.0], [5.0, 0.2, 0.3], [0.4, 0.4, 0.4]], ["Rib2", [0.0, 2.9, 0.0], [5.0, 0.2, 0.3], [0.4, 0.4, 0.4]], ["Rib3", [0.0, 2.9, -4.0], [5.0, 0.2, 0.3], [0.4, 0.4, 0.4]]],
		"cosmetic": [],
		"signs": [["REFERENCE MARK", [-2.42, 1.9, 2.0], 90.0, 0.22, [0.1, 0.1, 0.1]]],
		"interactables": [
			_it("mark", "Steady Reference Mark", "CHECK MARK", [-2.42, 1.4, 2.0], [0.06, 0.5, 0.5], [0.9, 0.9, 0.88], "read", {"stages": [
				_stage([["THOUGHT", "A painted line that hasn't moved since I arrived. The light ahead is steady against it."]], ["reference_mark_seen"], {"journal": "Reference mark steady."})],
				"repeat": [["THOUGHT", "Steady."]]}),
			_it("seal", "Final Door Seal", "VERIFY SEAL", [0.0, 1.4, -7.85], [0.6, 0.6, 0.08], [0.6, 0.55, 0.4], "puzzle", {"requires": ["reference_mark_seen"], "locked": "Check the reference mark first."}),
			_it("light", "Daylight", "STEP INTO THE LIGHT", [0.0, 1.2, -7.92], [1.6, 2.4, 0.1], [1.0, 1.0, 0.95], "exit", {"emissive": [1.0, 0.98, 0.9], "locked": "Verify the seal first."})
		],
		"puzzle_station": "seal",
		"puzzle_reward": {"sets": ["ending_resolved"], "lines": [["THOUGHT", "The seal matches. Whatever comes next, I checked."]], "journal": "Final seal verified against F1."}
	}
