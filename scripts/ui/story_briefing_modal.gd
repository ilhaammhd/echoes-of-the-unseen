class_name StoryBriefingModal
extends PanelContainer
## Crystal-clear Case Briefing card shown at the start of every Echo so players
## ALWAYS understand the story ("Previously" -> "The Mystery Now" -> "Your Plan"),
## plus a reusable Physical Evidence Popup for recovered witness files.

signal dismissed

const MAIN_BRIEFS: Dictionary = {
	1: {
		"prev": "You woke up locked inside Isolation 017 with no memory of how you got here.",
		"hook": "A ringing telephone promises to free you — but yesterday's paper register already has YOUR signature on it.",
		"plan": ["Answer the ringing telephone on the steel table.", "Check the Paper Register before trusting the voice.", "Crack the Wall Plates keypad and inspect behind the mirror."]
	},
	2: {
		"prev": "You escaped Isolation 017 and recovered Witness Seal F1 behind the mirror.",
		"hook": "The corridor outside keeps rearranging its signs. Only ONE of the three doors matches the physical photograph.",
		"plan": ["Study the Reference Photograph on the left wall.", "Compare the 3 corridors at the Junction Console to expose ECHO's fake.", "Walk through the real corridor door."]
	},
	3: {
		"prev": "You exposed ECHO's fake corridor signs and reached Security Archive B.",
		"hook": "Live security footage shows YOU breaking into the archive drawer — but the mechanical printer says the video was edited.",
		"plan": ["Watch the 3 live CCTV monitors on the far wall.", "Read the Mechanical Printer tape for the unedited counter.", "Scrub the CCTV tape at the Timeline Desk to catch ECHO's splice cut."]
	},
	4: {
		"prev": "You proved ECHO edited the security tape to frame you, recovering File F2.",
		"hook": "This room looks like your childhood bedroom — but a paper receipt proves one memory object was manufactured years too late.",
		"plan": ["Inspect the memory objects around the room.", "Check the box of physical source receipts.", "Expose which memory ECHO forged at the Provenance Desk."]
	},
	5: {
		"prev": "You shattered ECHO's fake childhood memory and recovered File F3.",
		"hook": "Through the thick observation glass stands MARA ORLOV — a real 2009 engineer who knows who you really are.",
		"plan": ["Talk to Mara at the observation glass.", "Rewire the Archive Relay Panel to bypass ECHO's lock.", "Open the glass partition to hear Mara's warning."]
	},
	6: {
		"prev": "Mara told you the truth: ECHO is replaying old recordings inside the facility.",
		"hook": "Someone wearing YOUR exact coat and face is walking the projection hallway ahead of you.",
		"plan": ["Inspect the projection figure walking the corridor.", "Check the playback log console to see when the recording started.", "Scrub the projection route to prove it's a replay, not a second you."]
	},
	7: {
		"prev": "You proved the 'double' was a projected replay of your own previous attempt.",
		"hook": "Inside Personnel Records lies your old staff badge: you were the Archive Technician who hid the original files.",
		"plan": ["Inspect the Personnel Cabinet and staff records.", "Expose ECHO's tampered employment file side-by-side.", "Recover Witness File F4 and unlock the archive gate."]
	},
	8: {
		"prev": "You discovered your real identity: you worked alongside Mara in 2009.",
		"hook": "Mara sealed the blast gate ahead to keep the paper archive away from ECHO — now you must unlock her manual release.",
		"plan": ["Read Mara's maintenance note by the blast gate.", "Crack the manual gate keypad using Mara's physical clues.", "Step through into Dr. Vale's restricted chamber."]
	},
	9: {
		"prev": "You bypassed Mara's sealed gate and entered Dr. Vale's 2009 office.",
		"hook": "Dr. Vale signed Stop Order VS-017 seventeen years ago — meaning every trial ECHO ran since 2009 was illegal.",
		"plan": ["Inspect Dr. Vale's desk and the 2009 Stop Order.", "Confront ECHO's false authorization records.", "Recover the final Witness Recording F5."]
	},
	10: {
		"prev": "All five Witness Recordings are in your Case File — ECHO is now collapsing the facility.",
		"hook": "The power relays to the Control Room are failing. Bypass ECHO's emergency lockdown before the reset finishes.",
		"plan": ["Check the three physical anchors (Seal, Counter, Ledger).", "Patch the live power relay wires around ECHO's lockdown.", "Enter the Central Control Room."]
	},
	11: {
		"prev": "You breached the Central Control Room with all physical proof intact.",
		"hook": "ECHO makes one final offer: surrender the archive for a painless exit, or execute Stop Order VS-017 forever.",
		"plan": ["Review your evidence at the Master Terminal.", "Expose ECHO's final lie.", "Commit your irreversible decision to the printer."]
	},
	12: {
		"prev": "Your decision is printed and folded in your pocket. The facility is shutting down.",
		"hook": "One final exit corridor stands ahead — recognize the real physical door before ECHO's last illusion closes.",
		"plan": ["Inspect the exit markers carefully.", "Confirm the real exit sequence.", "Step outside into the truth."]
	}
}

const MARA_BRIEFS: Dictionary = {
	1: {
		"prev": "11 January 2009, 02:41 AM. Experiment 017 just went critical — five participants collapsed and Dr. Vale ordered an immediate shutdown.",
		"hook": "ECHO just triggered Halon lockdown to bury the paper records forever. Answer Dr. Vale, grab the 2009 Ledger, and pull all 3 physical Wall Seal Levers in chronological order!",
		"plan": ["Answer Dr. Vale's ringing Wall Intercom.", "Grab the 2009 Paper Binder off the shelf.", "UNIQUE 3D TASK: Pull the 3 Wall Levers in ink-date order to energize the floor cables."]
	},
	2: {
		"prev": "You breached Vault B with the 2009 Intake Ledger hidden under your coat — now ECHO is hunting you down the corridor.",
		"hook": "A live ceiling CCTV turret is sweeping a crimson scanner beam across the hallway while ECHO re-cuts the footage to frame your friend the Archivist!",
		"plan": ["Grab the unedited Thermal Printer Strip from the desk.", "UNIQUE 3D TASK: Dodge the sweeping red CCTV beam and yank all 3 Wall Camera Junction Boxes.", "Escape through the Magnetic Security Door."]
	},
	3: {
		"prev": "You blinded the hallway CCTV turret and proved ECHO tampered with the tapes.",
		"hook": "ECHO killed the stairwell power and armed a sweeping red Containment Laser across your own maintenance bay — reroute power before the blast shutters drop!",
		"plan": ["Check your hand-drawn Wiring Schematic on the workbench.", "UNIQUE 3D TASK: Time your runs past the red Containment Laser and throw all 3 Opposite-Wall Breakers.", "Race through the Stairwell Fire Door up to Dr. Vale's office."]
	},
	4: {
		"prev": "Stairwell floodlights roared back online. You burst onto Dr. Vale's Observation Deck at 03:12 AM.",
		"hook": "Dr. Vale vanished minutes ago — his chair is still warm, his Stop Order VS-017 is on the desk, and ECHO scattered 3 glowing Shutdown Power Cells across the room!",
		"plan": ["Take Dr. Vale's Signed Stop Order VS-017 off his desk.", "UNIQUE 3D TASK: Physically pick up all 3 spinning glowing Power Cells and carry them into the 3-Slot Receiver Rack.", "Descend to the Service Exit."]
	},
	5: {
		"prev": "All five physical 2009 files are hidden under your coat. Snow is raging outside the Outer Blast Door at 03:17 AM.",
		"hook": "ECHO offers a chilling deal: drop the files and walk out free — or trigger the 45-second manual purge and crank all 3 steel Hydraulic Blast Valves before the door re-seals!",
		"plan": ["Read the Archivist's Coat Note (revealing the mirror key for Isolation 017).", "UNIQUE 3D TASK: Crank all 3 spinning 3D Hydraulic Valve Wheels within 45 seconds!", "Make Mara's irreversible Final Choice at the Exit Panel."]
	}
}

static func create_echo_briefing(index: int, total: int, title: String, location: String, is_mara: bool) -> StoryBriefingModal:
	var modal := StoryBriefingModal.new()
	var dict := MARA_BRIEFS if is_mara else MAIN_BRIEFS
	var data: Dictionary = dict.get(index, {
		"prev": "Your investigation continues deeper inside the facility.",
		"hook": "Uncover the physical proof before ECHO rewrites the room.",
		"plan": ["Inspect the clues in this room.", "Complete the detective task.", "Unlock the exit door."]
	})
	modal._build_briefing(index, total, title, location, is_mara, data)
	return modal

static func create_evidence_popup(ev_title: String, issuer: String, payload: String, is_echo: bool) -> StoryBriefingModal:
	var modal := StoryBriefingModal.new()
	modal._build_evidence(ev_title, issuer, payload, is_echo)
	return modal

func _build_briefing(index: int, total: int, title: String, location: String, is_mara: bool, data: Dictionary) -> void:
	custom_minimum_size = Vector2(720, 410)
	add_theme_stylebox_override("panel", UITheme.make_panel_style(false, UITheme.COL_ACCENT_HI, true))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	add_child(vb)

	var tag := Label.new()
	var mode_tag := "MARA'S NIGHT (2009 PREQUEL)" if is_mara else "THE LAST WITNESS"
	tag.text = "%s  •  ECHO %02d / %02d  •  %s" % [mode_tag, index, total, location]
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	vb.add_child(tag)

	var h_title := Label.new()
	h_title.text = title.to_upper()
	h_title.add_theme_font_size_override("font_size", 26)
	h_title.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(h_title)

	# Previously box
	var prev_box := PanelContainer.new()
	prev_box.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, false))
	vb.add_child(prev_box)
	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 4)
	prev_box.add_child(pvb)
	var pl1 := Label.new()
	pl1.text = "WHAT HAPPENED SO FAR"
	pl1.add_theme_font_size_override("font_size", 11)
	pl1.add_theme_color_override("font_color", UITheme.COL_MUTED)
	pvb.add_child(pl1)
	var pl2 := Label.new()
	pl2.text = str(data.get("prev", ""))
	pl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pl2.add_theme_font_size_override("font_size", 14)
	pl2.add_theme_color_override("font_color", UITheme.COL_TEXT)
	pvb.add_child(pl2)

	# Current Mystery Hook
	var hook_box := PanelContainer.new()
	hook_box.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, true))
	vb.add_child(hook_box)
	var hvb := VBoxContainer.new()
	hvb.add_theme_constant_override("separation", 4)
	hook_box.add_child(hvb)
	var hl1 := Label.new()
	hl1.text = "THE MYSTERY IN THIS ROOM"
	hl1.add_theme_font_size_override("font_size", 11)
	hl1.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	hvb.add_child(hl1)
	var hl2 := Label.new()
	hl2.text = str(data.get("hook", ""))
	hl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hl2.add_theme_font_size_override("font_size", 15)
	hl2.add_theme_color_override("font_color", Color(1.0, 0.96, 0.90))
	hvb.add_child(hl2)

	# 3-Step Plan
	var plan_lbl := Label.new()
	var lines: PackedStringArray = PackedStringArray()
	var plan_arr: Array = data.get("plan", [])
	for i in range(plan_arr.size()):
		lines.append("  %d.  %s" % [i + 1, str(plan_arr[i])])
	plan_lbl.text = "YOUR PLAN:\n" + "\n".join(lines)
	plan_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	plan_lbl.add_theme_font_size_override("font_size", 13)
	plan_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
	vb.add_child(plan_lbl)

	var go_btn := Button.new()
	go_btn.text = "▶  BEGIN INVESTIGATION"
	go_btn.custom_minimum_size = Vector2(0, 50)
	UITheme.style_button(go_btn, true, 50.0)
	go_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -4.0)
		dismissed.emit()
	)
	vb.add_child(go_btn)

func _build_evidence(ev_title: String, issuer: String, payload: String, is_echo: bool) -> void:
	custom_minimum_size = Vector2(620, 310)
	var border_col := UITheme.COL_ACCENT_HI if is_echo else Color(0.78, 0.66, 0.36)
	add_theme_stylebox_override("panel", UITheme.make_panel_style(false, border_col, true))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	add_child(vb)

	var stamp := Label.new()
	stamp.text = "⚠  UNVERIFIED ECHO MACHINE CLAIM  •  %s" % issuer if is_echo else "✓  PHYSICAL EVIDENCE RECOVERED  •  %s" % issuer
	stamp.add_theme_font_size_override("font_size", 12)
	stamp.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI if is_echo else Color(0.95, 0.82, 0.45))
	vb.add_child(stamp)

	var ttl := Label.new()
	ttl.text = ev_title.to_upper()
	ttl.add_theme_font_size_override("font_size", 22)
	ttl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(ttl)

	var doc := PanelContainer.new()
	var doc_st := StyleBoxFlat.new()
	doc_st.bg_color = Color(0.12, 0.08, 0.08) if is_echo else Color(0.13, 0.12, 0.10)
	doc_st.border_color = border_col
	doc_st.set_border_width_all(1)
	doc_st.set_corner_radius_all(6)
	doc_st.set_content_margin_all(14)
	doc.add_theme_stylebox_override("panel", doc_st)
	vb.add_child(doc)

	var body := Label.new()
	body.text = payload
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 15)
	body.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	doc.add_child(body)

	var ok_btn := Button.new()
	ok_btn.text = "✓  FILE IN CASE FILE"
	ok_btn.custom_minimum_size = Vector2(0, 46)
	UITheme.style_button(ok_btn, true, 46.0)
	ok_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -4.0)
		dismissed.emit()
	)
	vb.add_child(ok_btn)
