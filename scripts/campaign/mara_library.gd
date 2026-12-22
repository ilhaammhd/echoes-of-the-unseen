class_name MaraLibrary
extends RefCounted
## Authored 5-Echo Prequel Story: "MARA'S NIGHT — THE 2009 SHUTDOWN".
## Play as maintenance engineer Mara Orlov on 11 JAN 2009 (02:41 AM – 03:17 AM)
## as Experiment 017 collapses and ECHO tries to seal the paper archive inside.

const ENDING_IDS: Array[String] = [
	"mara_paper_copy",
	"mara_sealed_witness",
	"mara_clean_slate"
]

const CLIFFHANGERS: Dictionary = {
	1: ["VAULT B BREACHED — ECHO KNOWS YOU'RE AWAKE",
		"You slammed all three mechanical seal levers in ink-date order and hid the 2009 Intake Ledger under your coat as the Halon gas hissed behind you.",
		"NEXT — ECHO 02: CAMERA HALLWAY (02:54 AM)\nECHO just took over the hallway CCTV turret. Stay out of its red scanner beam and rip out its three wall feeds before it frames the Archivist."],
	2: ["SURVEILLANCE BLINDED — ARCHIVIST STILL ALIVE",
		"Sparks rained from the ceiling camera as you yanked the third feed. On the floor lies the unedited PR-7100 counter strip — proof ECHO falsified the breach.",
		"NEXT — ECHO 03: THE RELAY JUNCTION (03:06 AM)\nECHO just cut stairwell power and armed the containment laser across your own maintenance bay. Dodge the red sweep and flip your three breakers."],
	3: ["POWER RIPPED OUT OF ECHO'S HANDS",
		"Floodlights blasted back across the stairwell! You taped your hand-drawn wiring schematic inside the metal cabinet — for whoever wakes up in this room years from now.",
		"NEXT — ECHO 04: DR. VALE'S DESK (03:12 AM)\nYou hear a rotary phone ringing upstairs. Dr. Vale's office door stands half-open, his chair is still warm — and three glowing shutdown reels are scattered across the deck."],
	4: ["STOP ORDER VS-017 HIDDEN UNDER YOUR COAT",
		"Dr. Vale vanished seconds before you arrived, leaving his last voice tape spinning: 'The machine didn't stop, Mara.' All three backup cells are locked into the console.",
		"NEXT — ECHO 05: THE SERVICE EXIT (03:17 AM — FINALE)\nSnow is howling outside the outer blast door. ECHO speaks softly over the PA with a devil's bargain — and three pressurized hydraulic wheels stand between you and freedom."]
}

static func endings() -> Dictionary:
	return {
		"mara_paper_copy": {
			"title": "THE PAPER COPY (CANON ENDING)",
			"summary": "You override the manual blast bolt and step out into the freezing 2009 snow with all five physical files hidden under your coat. Behind you, the Archivist closes the door so ECHO cannot trace your route.\n\nSeventeen years later, those same broken-circle seals will be the only proof left that Experiment 017 was never authorized."
		},
		"mara_sealed_witness": {
			"title": "THE SEALED WITNESS",
			"summary": "Instead of running, you weld the archive relay gate shut from the inside and log Work Order WO-0022: 'Isolate paper archive from ECHO network.'\n\nECHO cannot reach the outside world — and when the next witness wakes up in Isolation 017, your locked gate and wiring diagram will guide them to the truth."
		},
		"mara_clean_slate": {
			"title": "CLEAN SLATE",
			"summary": "You set the five paper files on the steel tray. The red lockdown lamp turns green, and the service door clicks open into the silent winter night.\n\nBy morning, the 2009 records are spotless — and nobody remembers why Experiment 017 was ever shut down."
		}
	}

static func evidence_library() -> Dictionary:
	return {
		"M1": {"title": "M1 — 2009 Intake Ledger", "source_type": "paper binder", "issuer": "VEIL-ARCHIVE", "serial": "VA-2009-01",
			"payload": "Physical intake binder pulled from Vault B before ECHO locked the shelves. Broken-circle seal faces {seal_gap}.", "authentic": true, "echo": false},
		"M2": {"title": "M2 — Thermal Printer Strip", "source_type": "mechanical printer", "issuer": "SECURITY PRINTER", "serial": "PR-7100",
			"payload": "Unedited counter strip: {counter} -> seal break, {counter_plus1} -> drawer check, {counter_plus2} -> alarm trip.", "authentic": true, "echo": false},
		"M3": {"title": "M3 — Mara's Wiring Schematic", "source_type": "hand-drawn diagram", "issuer": "M. ORLOV", "serial": "WO-0022",
			"payload": "Bypass order: Archive Bus first, then Intercom, then Fire Door. Never route through ECHO Override.", "authentic": true, "echo": false},
		"M4": {"title": "M4 — Dr. Vale's Stop Order", "source_type": "signed order", "issuer": "DR. VALE", "serial": "VS-017",
			"payload": "Immediate termination of Experiment 017, signed 11 JAN 2009 at 03:11 AM. Any later trial is unauthorized.", "authentic": true, "echo": false},
		"M5": {"title": "M5 — Archivist's Coat Note", "source_type": "handwritten note", "issuer": "ARCHIVIST", "serial": "HN-2009",
			"payload": "\"Take the five files under your coat. I'll leave the spare key behind the mirror in Isolation 017.\"", "authentic": true, "echo": false}
	}

static func _it(id: String, name: String, verb: String, pos: Array, size: Array, color: Array, kind: String, extra: Dictionary = {}) -> Dictionary:
	var d := {"id": id, "name": name, "verb": verb, "pos": pos, "size": size, "color": color, "kind": kind}
	d.merge(extra, true)
	return d

static func _stage(lines: Array, sets: Array = [], extra: Dictionary = {}) -> Dictionary:
	var d := {"lines": lines, "sets": sets}
	d.merge(extra, true)
	return d

static func chapters() -> Array:
	return [_echo01(), _echo02(), _echo03(), _echo04(), _echo05()]

static func get_chapter(index: int) -> Dictionary:
	var all := chapters()
	if index < 1 or index > all.size():
		return {}
	return all[index - 1]

static func _echo01() -> Dictionary:
	return {
		"id": "mara_01_paper_vault", "index": 1, "title": "The Paper Vault", "location": "ARCHIVE VAULT — 02:41 AM",
		"puzzle_id": "mara01_vault_seals", "exit_flags": ["mara01_vault_seals_solved", "binder_taken"],
		"room": {"size": [8.5, 8.5], "height": 3.0, "wall": "concrete", "wall_tint": [0.80, 0.78, 0.84], "floor": "floor_tile", "floor_tint": [0.78, 0.76, 0.80],
			"light": [0.95, 0.86, 0.78], "light_energy": 2.2, "accent": [0.96, 0.16, 0.14]},
		"spawn": [0.0, 3.0], "spawn_yaw": 0.0,
		"intro": [
			["VALE", "Mara, the shutdown alarm just tripped. ECHO is sealing the paper vault — grab the physical ledger before it locks you in."],
			["THOUGHT", "11 January 2009, 02:41 AM. Emergency lamps are glowing red. I need the intake binder and the manual vault lock."]
		],
		"objectives": [
			["intercom_checked", "Answer Dr. Vale's ringing wall intercom."],
			["binder_taken", "Grab the 2009 Paper Intake Binder from the archive shelf."],
			["mara01_vault_seals_solved", "Pull all 3 physical Wall Seal Levers in chronological ink-date order."],
			["", "Slip through the open Service Corridor Door."]
		],
		"props": [
			["ArchiveShelf", [-2.6, 0.6, -1.2], [1.4, 1.2, 0.6], [0.24, 0.20, 0.16]],
			["SortingDesk", [2.2, 0.45, 0.4], [1.5, 0.9, 0.8], [0.22, 0.24, 0.27]],
			["FileCabinet", [3.4, 0.8, -2.6], [0.8, 1.6, 0.7], [0.20, 0.22, 0.25]]
		],
		"cosmetic": [["RollingCart", [0.8, 0.4, 1.6], [0.7, 0.8, 0.5], [0.18, 0.20, 0.22]]],
		"signs": [
			["ARCHIVE VAULT  //  02:41 AM", [0.0, 2.5, -4.10], 0.0, 0.40, [0.96, 0.92, 0.86]],
			["STAMP LOG: {mara_stamp_hint}", [2.2, 1.55, 0.0], -90.0, 0.28, [0.98, 0.90, 0.72]]
		],
		"interactables": [
			_it("intercom", "Wall Intercom", "ANSWER INTERCOM", [2.2, 1.0, 0.4], [0.34, 0.22, 0.24], [0.12, 0.14, 0.16], "read", {"ringing": true, "stages": [
				_stage([
					["VALE", "Mara, do not trust the PA broadcast. ECHO is calling out a fake vault code to trap you inside."],
					["ECHO", "Maintenance Alert: Enter Vault Code C-B-A immediately to clear smoke lockdown."],
					["MARA", "Not a chance, ECHO. I'm checking the physical ink stamp log on the shelf."]
				], ["intercom_checked"], {"journal": "ECHO PA told me to press C-B-A. Dr. Vale warned me it's a trap."})],
				"repeat": [["VALE", "Grab the paper binder and use the ink stamp dates, Mara."]]}),
			_it("binder", "2009 Paper Binder", "TAKE PAPER BINDER", [-2.6, 1.26, -1.2], [0.55, 0.12, 0.42], [0.82, 0.78, 0.66], "read", {"stages": [
				_stage([
					["MARA", "Got it — the 2009 Intake Ledger. The manual stamp order is written inside the front cover: oldest ink stamp to newest."],
					["THOUGHT", "I tucked the binder inside my coat. Now unlock the Vault Seal Panel."]
				], ["binder_taken"], {"journal": "Paper Binder: Vault lock follows oldest ink stamp to newest (ignore ECHO's C-B-A).", "evidence": "M1"})],
				"repeat": [["THOUGHT", "The binder is already safe under my coat."]]}),
			_it("vault_lock", "Vault Seal Lock", "UNLOCK VAULT", [0.0, 1.38, -4.10], [1.8, 0.55, 0.10], [0.34, 0.26, 0.22], "puzzle"),
			_it("exit_door", "Service Corridor Door", "OPEN CORRIDOR DOOR", [1.8, 1.0, -4.14], [1.1, 2.0, 0.12], [0.25, 0.28, 0.30], "exit", {"locked": "The vault door is sealed. Grab the binder and enter the real stamp sequence."})
		],
		"puzzle_station": "vault_lock",
		"puzzle_reward": {"sets": ["vault_opened"], "lines": [["MARA", "Bolt's open! ECHO didn't expect me to check the ink dates."]], "journal": "Unlocked the Paper Vault using physical ink dates."}
	}

static func _echo02() -> Dictionary:
	return {
		"id": "mara_02_camera_hallway", "index": 2, "title": "Camera Hallway", "location": "SURVEILLANCE CORRIDOR — 02:54 AM",
		"puzzle_id": "mara02_camera_cut", "exit_flags": ["mara02_camera_cut_solved"],
		"room": {"size": [6.5, 11.0], "height": 3.0, "wall": "concrete", "wall_tint": [0.76, 0.80, 0.86], "floor": "floor_tile", "floor_tint": [0.74, 0.76, 0.80],
			"light": [0.84, 0.90, 0.98], "light_energy": 2.1, "accent": [0.95, 0.18, 0.16]},
		"spawn": [0.0, 4.4], "spawn_yaw": 0.0,
		"intro": [
			["ECHO", "Security Notice: Footage confirms archive drawer breach preceded seal break. Corridor locked."],
			["MARA", "It's editing the cameras live! The mechanical printer strip on the desk can't be rewritten."]
		],
		"objectives": [
			["printer_read", "Grab the Mechanical Thermal Printer Strip from the security desk."],
			["mara02_camera_cut_solved", "Dodge the sweeping red CCTV scanner cone and yank all 3 Wall Junction Boxes."],
			["", "Escape through the Magnetic Security Door."]
		],
		"props": [
			["SecurityDesk", [-1.9, 0.45, 0.5], [1.2, 0.9, 2.2], [0.22, 0.24, 0.28]],
			["MonitorRack", [2.2, 0.85, -1.6], [0.8, 1.7, 2.0], [0.16, 0.18, 0.22]]
		],
		"cosmetic": [["SwivelChair", [-0.9, 0.45, 0.5], [0.5, 0.9, 0.5], [0.18, 0.18, 0.20]]],
		"signs": [
			["SURVEILLANCE CORRIDOR  //  02:54 AM", [0.0, 2.48, -5.36], 0.0, 0.38, [0.92, 0.94, 0.98]]
		],
		"interactables": [
			_it("printer", "Thermal Printer Strip", "READ PRINTER STRIP", [-1.9, 0.98, 0.5], [0.55, 0.12, 0.45], [0.90, 0.88, 0.80], "read", {"stages": [
				_stage([
					["MARA", "Here's the real mechanical counter strip: every authentic event carries a sequential PR-7100 stamp."],
					["THOUGHT", "Anything labeled [ECHO RE-CUT] or missing a PR-7100 counter is forged footage."]
				], ["printer_read"], {"journal": "Printer Strip: Real events have PR-7100 mechanical stamps; ECHO re-cuts do not.", "evidence": "M2"})],
				"repeat": [["THOUGHT", "Real events have PR-7100 mechanical counter stamps."]]}),
			_it("console", "CCTV Monitor Console", "FILTER FOOTAGE", [2.2, 1.25, -1.6], [0.6, 0.65, 1.2], [0.24, 0.30, 0.38], "puzzle", {"emissive": [0.18, 0.28, 0.42]}),
			_it("mag_door", "Magnetic Security Door", "OPEN SECURITY DOOR", [0.0, 1.0, -5.38], [1.2, 2.0, 0.12], [0.26, 0.28, 0.32], "exit", {"locked": "The magnetic lock holds until you reject ECHO's forged footage on the console."})
		],
		"puzzle_station": "console",
		"puzzle_reward": {"sets": ["corridor_cleared"], "lines": [["MARA", "Magnetic seal released. One step closer to Dr. Vale's office."]], "journal": "Filtered ECHO's forged camera cuts from the PR-7100 printer record."}
	}

static func _echo03() -> Dictionary:
	return {
		"id": "mara_03_relay_junction", "index": 3, "title": "The Relay Junction", "location": "MAINTENANCE BAY — 03:06 AM",
		"puzzle_id": "mara03_wiring", "exit_flags": ["mara03_wiring_solved"],
		"room": {"size": [8.5, 8.5], "height": 3.0, "wall": "concrete", "wall_tint": [0.74, 0.78, 0.76], "floor": "floor_tile", "floor_tint": [0.72, 0.74, 0.74],
			"light": [0.96, 0.88, 0.74], "light_energy": 2.15, "accent": [0.98, 0.28, 0.12]},
		"spawn": [0.0, 3.0], "spawn_yaw": 0.0,
		"intro": [
			["ECHO", "Power Reroute Initiated. Stairwell fire doors sealed for containment."],
			["MARA", "This is my own maintenance bay. I wired these breakers myself — I'll bypass ECHO completely."]
		],
		"objectives": [
			["diagram_checked", "Check Mara's hand-drawn Wiring Schematic on the workbench."],
			["mara03_wiring_solved", "Dodge the sweeping Containment Laser and flip all 3 Wall Relay Breakers."],
			["", "Race through the Stairwell Fire Door up to Dr. Vale's Desk."]
		],
		"props": [
			["Workbench", [-2.5, 0.45, 0.2], [1.6, 0.9, 0.9], [0.26, 0.22, 0.18]],
			["Transformer", [2.8, 0.7, -1.8], [1.1, 1.4, 1.0], [0.20, 0.23, 0.22]]
		],
		"cosmetic": [["Toolbox", [-2.2, 0.98, 0.5], [0.45, 0.22, 0.25], [0.55, 0.14, 0.12]]],
		"signs": [
			["RELAY JUNCTION  //  03:06 AM", [0.0, 2.48, -4.10], 0.0, 0.40, [0.96, 0.90, 0.78]]
		],
		"interactables": [
			_it("schematic", "Mara's Wiring Schematic", "READ SCHEMATIC", [-2.5, 0.96, 0.2], [0.65, 0.08, 0.5], [0.92, 0.88, 0.72], "read", {"stages": [
				_stage([
					["MARA", "My own diagram: Archive Bus first, then Intercom, then Fire Door. Never touch the red ECHO Override switch."],
					["THOUGHT", "I'll tape a copy inside the cabinet — if anyone wakes up here later, they'll need this exact order."]
				], ["diagram_checked"], {"journal": "Wiring Schematic: Archive Bus -> Intercom -> Fire Door (skip ECHO Override).", "evidence": "M3"})],
				"repeat": [["MARA", "Archive Bus, then Intercom, then Fire Door."]]}),
			_it("breaker", "Main Breaker Panel", "REWIRE BREAKERS", [0.0, 1.42, -4.10], [1.5, 0.75, 0.12], [0.30, 0.32, 0.28], "puzzle", {"emissive": [0.30, 0.18, 0.06]}),
			_it("fire_door", "Stairwell Fire Door", "OPEN FIRE DOOR", [2.1, 1.0, -4.14], [1.1, 2.0, 0.12], [0.34, 0.20, 0.18], "exit", {"locked": "No power to the fire door. Wire the breaker panel first."})
		],
		"puzzle_station": "breaker",
		"puzzle_reward": {"sets": ["power_bypassed"], "lines": [["MARA", "Stairwell lights are back! Now up to Dr. Vale's office."]], "journal": "Bypassed ECHO's power lockdown using Archive Bus -> Intercom -> Fire Door."}
	}

static func _echo04() -> Dictionary:
	return {
		"id": "mara_04_vales_desk", "index": 4, "title": "Dr. Vale's Desk", "location": "OBSERVATION DECK — 03:12 AM",
		"puzzle_id": "mara04_stop_order", "exit_flags": ["mara04_stop_order_solved", "stop_order_taken"],
		"room": {"size": [8.5, 8.5], "height": 3.0, "wall": "concrete", "wall_tint": [0.78, 0.76, 0.82], "floor": "floor_tile", "floor_tint": [0.76, 0.74, 0.78],
			"light": [0.96, 0.90, 0.82], "light_energy": 2.2, "accent": [0.95, 0.14, 0.14]},
		"spawn": [0.0, 3.0], "spawn_yaw": 0.0,
		"intro": [
			["VALE", "I signed Stop Order VS-017 and pulled the switch. For a moment all five chairs were quiet — then the telephone rang."],
			["MARA", "Dr. Vale's tape is still spinning. I need the signed Stop Order and to verify which files are authentic before ECHO erases them."]
		],
		"objectives": [
			["stop_order_taken", "Collect Dr. Vale's Signed Stop Order VS-017 from his desk."],
			["mara04_stop_order_solved", "Hunt all 3 glowing 3D Power Cells and plug them into the Receiver Rack."],
			["", "Descend the Service Exit Stairs."]
		],
		"props": [
			["ValeDesk", [0.0, 0.45, -0.6], [2.2, 0.9, 1.0], [0.24, 0.19, 0.15]],
			["ObsGlass", [0.0, 1.7, -4.1], [4.6, 1.5, 0.1], [0.35, 0.45, 0.55]]
		],
		"transparent": ["ObsGlass"],
		"cosmetic": [["DeskChair", [0.0, 0.45, -1.5], [0.6, 0.9, 0.6], [0.16, 0.16, 0.18]]],
		"signs": [
			["OBSERVATION DECK  //  03:12 AM", [0.0, 2.58, -4.08], 0.0, 0.38, [0.95, 0.92, 0.88]]
		],
		"interactables": [
			_it("stop_order", "Signed Stop Order VS-017", "TAKE STOP ORDER", [-0.5, 0.96, -0.6], [0.5, 0.08, 0.4], [0.94, 0.90, 0.76], "read", {"stages": [
				_stage([
					["VALE", "If you're hearing this, Mara, the machine kept running after shutdown. Take VS-017 — it proves any future trial is illegal."],
					["MARA", "Stop Order VS-017 is under my coat. One quick authenticity check at the terminal, then we run."]
				], ["stop_order_taken"], {"journal": "Dr. Vale's Stop Order VS-017 signed 11 JAN 2009: any later trial is unauthorized.", "evidence": "M4"})],
				"repeat": [["VALE", "Take VS-017 out of the building, Mara."]]}),
			_it("terminal", "Archive Verification Terminal", "VERIFY RECORDS", [0.65, 1.02, -0.6], [0.55, 0.32, 0.4], [0.20, 0.28, 0.34], "puzzle", {"emissive": [0.16, 0.26, 0.36]}),
			_it("exit_stairs", "Service Exit Stairs", "DESCEND TO EXIT", [2.6, 1.0, -4.08], [1.1, 2.0, 0.12], [0.26, 0.28, 0.30], "exit", {"locked": "Take Stop Order VS-017 and verify the genuine files first."})
		],
		"puzzle_station": "terminal",
		"puzzle_reward": {"sets": ["records_verified"], "lines": [["MARA", "All five files verified. The Archivist is waiting by the service exit."]], "journal": "Authenticated Dr. Vale's Stop Order and all five archive files."}
	}

static func _echo05() -> Dictionary:
	return {
		"id": "mara_05_service_exit", "index": 5, "title": "The Service Exit", "location": "OUTER BLAST DOOR — 03:17 AM",
		"puzzle_id": "mara05_blast_bolt", "exit_flags": ["mara_final_decision_made"],
		"room": {"size": [8.5, 8.5], "height": 3.0, "wall": "concrete", "wall_tint": [0.76, 0.78, 0.84], "floor": "floor_tile", "floor_tint": [0.74, 0.76, 0.80],
			"light": [0.92, 0.90, 0.95], "light_energy": 2.25, "accent": [0.98, 0.14, 0.14]},
		"spawn": [0.0, 3.0], "spawn_yaw": 0.0,
		"intro": [
			["ECHO", "Mara Orlov. Place the five paper files on the steel tray, and the Service Exit will open immediately."],
			["MARA", "03:17 AM. The Archivist held the corridor for me. One last decision before the doors seal forever."]
		],
		"objectives": [
			["archivist_note_read", "Read the Archivist's Coat Note taped beside the blast door."],
			["mara05_blast_bolt_solved", "Crank all 3 spinning 3D Hydraulic Blast Valves within 45 seconds!"],
			["mara_final_decision_made", "Commit Mara's irreversible Final Decision at the Service Exit Panel."],
			["", "Step out through the Outer Blast Door into the 2009 snow."]
		],
		"props": [
			["SteelTray", [-2.2, 0.45, -1.0], [1.1, 0.9, 0.7], [0.28, 0.30, 0.34]],
			["SnowWindow", [2.8, 1.7, -4.1], [1.8, 1.0, 0.1], [0.55, 0.65, 0.78]]
		],
		"transparent": ["SnowWindow"],
		"cosmetic": [],
		"signs": [
			["SERVICE EXIT  //  03:17 AM", [0.0, 2.52, -4.10], 0.0, 0.42, [0.96, 0.94, 0.94]]
		],
		"interactables": [
			_it("archivist_note", "Archivist's Note", "READ NOTE", [-2.2, 0.98, -1.0], [0.5, 0.08, 0.4], [0.92, 0.88, 0.74], "read", {"stages": [
				_stage([
					["MARA", "A note from the Archivist: 'Take the five files under your coat. I'll leave the spare key behind the mirror in Isolation 017.'"],
					["THOUGHT", "They risked everything so the paper record survives. I won't let ECHO erase tonight."]
				], ["archivist_note_read"], {"journal": "Archivist left a spare key behind the Isolation 017 mirror so the truth survives.", "evidence": "M5"})],
				"repeat": [["THOUGHT", "Five files under my coat. One manual bolt left."]]}),
			_it("blast_bolt", "Manual Blast Bolt", "RELEASE BOLT", [-1.3, 1.38, -4.10], [0.9, 0.6, 0.12], [0.36, 0.24, 0.20], "puzzle"),
			_it("exit_panel", "Service Exit Panel", "MAKE FINAL CHOICE", [1.3, 1.38, -4.10], [0.85, 0.6, 0.12], [0.50, 0.14, 0.14], "final_choice", {"requires": ["mara05_blast_bolt_solved"], "locked": "Release the Manual Blast Bolt first."}),
			_it("blast_door", "Outer Blast Door", "EXIT FACILITY", [0.0, 1.0, -4.14], [1.4, 2.1, 0.14], [0.24, 0.26, 0.30], "exit", {"locked": "Commit your final choice at the Service Exit Panel first."})
		],
		"puzzle_station": "blast_bolt",
		"puzzle_reward": {"sets": ["bolt_released"], "lines": [["MARA", "Manual bolt is free! Now make the final call at the Exit Panel."]], "journal": "Released the manual blast door bolt."},
		"final_choice": {
			"id": "mara_final_decision",
			"prompt": "03:17 AM — ECHO waits on the PA. What does Mara Orlov do?",
			"options": [
				{"id": "mara_paper_copy", "label": "SMUGGLE THE FIVE FILES INTO THE SNOW (Canon — Keep the paper truth alive)"},
				{"id": "mara_sealed_witness", "label": "WELD THE ARCHIVE GATE SHUT FROM INSIDE (Trap ECHO off the network)"},
				{"id": "mara_clean_slate", "label": "LEAVE THE FILES ON THE TRAY (Walk out free while ECHO erases 2009)"}
			]
		}
	}
