class_name EventCatalog
extends RefCounted

const TRES_PATHS: Array[String] = [
	"res://resources/events/l1_phone_opening.tres",
	"res://resources/events/l1_mirror_defiance.tres",
	"res://resources/events/l1_door_exit_obedient.tres",
	"res://resources/events/l1_door_exit_defiant.tres",
	"res://resources/events/l2_phone_gaslight_obeyed.tres",
	"res://resources/events/l2_phone_gaslight_defied.tres",
	"res://resources/events/l4_ending_lucid.tres",
	"res://resources/events/l4_ending_fracture.tres",
	"res://resources/events/l4_ending_cycle.tres"
]

static func load_all_events() -> Array[DirectorEvent]:
	var list: Array[DirectorEvent] = []
	for p in TRES_PATHS:
		var res := load(p)
		if res is DirectorEvent:
			list.append((res as DirectorEvent).duplicate())

	# Supplemental data-driven events across all 7 room objects & 4 loops
	var defs: Array[Dictionary] = [
		# --- LOOP 1 ---
		{
			"id": "l1_phone_repeat_unmirrored", "target_id": "phone", "priority": 10, "weight": 1.2,
			"min_loop": 1, "max_loop": 1, "required_flags": ["phone_answered_l1"], "forbidden_flags": ["mirror_checked_l1"],
			"cooldown_steps": 1, "speaker": "VOICE",
			"dialogue": "You are stalling. Keep your eyes away from the mirror and use the door.",
			"world_effects": ["sfx_phone_pickup"]
		},
		{
			"id": "l1_phone_repeat_mirrored", "target_id": "phone", "priority": 12, "weight": 1.0,
			"min_loop": 1, "max_loop": 1, "required_flags": ["phone_answered_l1", "mirror_checked_l1"],
			"suspicion_delta": 1, "once_per_loop": true, "speaker": "VOICE",
			"dialogue": "I heard your footsteps stop in front of the glass. You never could resist looking, could you?",
			"world_effects": ["sfx_phone_pickup"]
		},
		{
			"id": "l1_mirror_before_phone", "target_id": "mirror", "priority": 15, "weight": 1.0,
			"min_loop": 1, "max_loop": 1, "forbidden_flags": ["warned_against_mirror"], "once_per_loop": true,
			"sets_flags": ["mirror_early_glimpse"], "clarity_delta": 1, "choice_archetype": "investigation",
			"speaker": "THOUGHT",
			"dialogue": "Tarnished silver glass. Your face looks exhausted, while the rotary telephone behind you trembles on its cradle.",
			"world_effects": ["shimmer_mirror"]
		},
		{
			"id": "l1_mirror_repeat", "target_id": "mirror", "priority": 5, "weight": 1.0,
			"min_loop": 1, "max_loop": 1, "required_flags": ["mirror_checked_l1"],
			"speaker": "THOUGHT",
			"dialogue": "The reflection matches your posture again. Somehow that feels more rehearsed than real."
		},
		{
			"id": "l1_door_locked", "target_id": "door", "priority": 10, "weight": 1.0,
			"min_loop": 1, "max_loop": 1, "forbidden_flags": ["door_unlocked_l1"],
			"speaker": "THOUGHT",
			"dialogue": "The brass handle refuses to turn. A solenoid hums inside the doorframe—wired toward the telephone desk.",
			"world_effects": ["sfx_door_locked"]
		},
		{
			"id": "l1_journal_read", "target_id": "journal", "priority": 15, "weight": 1.0,
			"min_loop": 1, "max_loop": 1, "once_per_loop": true,
			"sets_flags": ["journal_read_l1"], "clarity_delta": 1, "choice_archetype": "investigation",
			"speaker": "JOURNAL",
			"dialogue": "Handwriting identical to yours: 'Room 404. Do not trust whichever voice speaks first. Check when the clock stopped.'",
			"world_effects": ["sfx_ui_click"]
		},
		{
			"id": "l1_clock_inspect", "target_id": "clock", "priority": 15, "weight": 1.0,
			"min_loop": 1, "max_loop": 2, "once_per_loop": true,
			"sets_flags": ["clock_checked"], "clarity_delta": 1, "choice_archetype": "investigation",
			"speaker": "THOUGHT",
			"dialogue": "The brass pendulum hangs dead still. Both tarnished hands are frozen at 03:17.",
			"world_effects": ["sfx_clock_tick"]
		},
		{
			"id": "l1_radio_inspect", "target_id": "radio", "priority": 15, "weight": 1.0,
			"min_loop": 1, "max_loop": 1, "once_per_loop": true,
			"sets_flags": ["radio_checked_l1"], "clarity_delta": 1,
			"speaker": "RADIO",
			"dialogue": "Warm vacuum tubes glow dimly, emitting faint white noise around 100.0 MHz. The tuning dial resists moving yet.",
			"world_effects": ["sfx_radio_static"]
		},
		{
			"id": "l1_photo_inspect", "target_id": "photograph", "priority": 15, "weight": 1.0,
			"min_loop": 1, "max_loop": 2, "once_per_loop": true,
			"sets_flags": ["photo_checked"], "clarity_delta": 1, "choice_archetype": "investigation",
			"speaker": "THOUGHT",
			"dialogue": "A torn photograph of two people standing outside Room 404. One face is scratched away; on the back is written '104.4 MHz'."
		},

		# --- LOOP 2 ---
		{
			"id": "l2_phone_fallback", "target_id": "phone", "priority": 15, "weight": 1.0,
			"min_loop": 2, "max_loop": 2, "forbidden_flags": ["phone_answered_l2"], "once_per_loop": true,
			"sets_flags": ["phone_answered_l2"], "speaker": "VOICE",
			"dialogue": "Back again. Listen closely to the radio or inspect the glass—one of us is misremembering how you got here.",
			"world_effects": ["stop_phone_ring", "sfx_phone_pickup"]
		},
		{
			"id": "l2_radio_contradiction", "target_id": "radio", "priority": 22, "weight": 1.0,
			"min_loop": 2, "max_loop": 2, "once_per_run": true,
			"sets_flags": ["radio_contradiction_heard", "l2_clue_found"], "clarity_delta": 2, "choice_archetype": "investigation",
			"speaker": "RADIO",
			"dialogue": "STATIC TAPE LOG: '...Subject entered Room 404 voluntarily at 03:17. Subject insisted on recording warnings to themselves...'",
			"world_effects": ["sfx_radio_static", "pulse_red_light"]
		},
		{
			"id": "l2_mirror_contradiction", "target_id": "mirror", "priority": 20, "weight": 1.0,
			"min_loop": 2, "max_loop": 2, "once_per_loop": true,
			"sets_flags": ["mirror_checked_l2", "l2_clue_found"], "suspicion_delta": 2, "choice_archetype": "defiance",
			"speaker": "THOUGHT",
			"dialogue": "In the reflection, the desk telephone receiver is held up to YOUR ear—even though your hands are empty.",
			"world_effects": ["distort_mirror", "flicker_lights"]
		},
		{
			"id": "l2_journal_shifted", "target_id": "journal", "priority": 18, "weight": 1.0,
			"min_loop": 2, "max_loop": 2, "once_per_loop": true,
			"clarity_delta": 1, "choice_archetype": "investigation",
			"speaker": "JOURNAL",
			"dialogue": "Fresh ink has bled onto page two: 'Loop 2. The Voice contradicts whatever you chose first. It feeds on blind compliance AND blind panic.'"
		},
		{
			"id": "l2_door_locked", "target_id": "door", "priority": 12, "weight": 1.0,
			"min_loop": 2, "max_loop": 2, "forbidden_flags": ["l2_clue_found"],
			"speaker": "THOUGHT",
			"dialogue": "Sealed shut. Answer the phone and uncover what changed in the room—check the radio or the mirror.",
			"world_effects": ["sfx_door_locked"]
		},
		{
			"id": "l2_door_locked_need_phone", "target_id": "door", "priority": 14, "weight": 1.0,
			"min_loop": 2, "max_loop": 2, "required_flags": ["l2_clue_found"], "forbidden_flags": ["phone_answered_l2"],
			"speaker": "THOUGHT",
			"dialogue": "The telephone keeps ringing behind you. Answer it before the lock will release.",
			"world_effects": ["sfx_door_locked"]
		},
		{
			"id": "l2_door_advance", "target_id": "door", "priority": 25, "weight": 1.0,
			"min_loop": 2, "max_loop": 2, "required_flags": ["phone_answered_l2", "l2_clue_found"], "once_per_loop": true,
			"speaker": "VOICE",
			"dialogue": "You noticed the seam in the story. Fine—walk through the door and see what happens when the clock runs backward.",
			"world_effects": ["open_door_and_advance_loop"]
		},

		# --- LOOP 3 (Anchors can be aligned here or in Loop 4!) ---
		{
			"id": "l3_phone_plea", "target_id": "phone", "priority": 22, "weight": 1.0,
			"min_loop": 3, "max_loop": 3, "once_per_loop": true,
			"sets_flags": ["phone_answered_l3", "door_unlocked_l3"],
			"speaker": "VOICE",
			"dialogue": "Stop digging into the clock and the radio! If you align the three anchors, neither of us stays whole. Just use the door.",
			"world_effects": ["stop_phone_ring", "sfx_phone_pickup", "pulse_red_light"]
		},
		{
			"id": "l3_journal_manifesto", "target_id": "journal", "priority": 24, "weight": 1.0,
			"min_loop": 3, "max_loop": 4, "once_per_loop": true,
			"clarity_delta": 2, "choice_archetype": "investigation",
			"speaker": "JOURNAL",
			"dialogue": "'TO BREAK THE LOOP BEFORE EXITING: 1) Set the Clock back to 03:17. 2) Tune the Radio to 104.4 MHz. 3) Confront the Mirror with the truth.'"
		},
		{
			"id": "anchor_align_clock", "target_id": "clock", "priority": 30, "weight": 1.0,
			"min_loop": 3, "max_loop": 4, "forbidden_flags": ["anchor_clock"], "once_per_run": true,
			"sets_flags": ["anchor_clock"], "clarity_delta": 2, "choice_archetype": "investigation",
			"speaker": "THOUGHT",
			"dialogue": "[ANCHOR 1/3 ALIGNED] You arrest the backward-spinning hands and lock them onto 03:17. A resonant chime hums through the floorboards.",
			"world_effects": ["align_clock_anchor", "sfx_vote_chime"]
		},
		{
			"id": "anchor_align_radio", "target_id": "radio", "priority": 30, "weight": 1.0,
			"min_loop": 3, "max_loop": 4, "forbidden_flags": ["anchor_radio"], "once_per_run": true,
			"sets_flags": ["anchor_radio"], "clarity_delta": 2, "choice_archetype": "investigation",
			"speaker": "RADIO",
			"dialogue": "[ANCHOR 2/3 ALIGNED] Dial locked to 104.4 MHz. Your own clear voice speaks from the speaker: 'There is no watcher. Only guilt on tape.'",
			"world_effects": ["sfx_radio_static", "sfx_vote_chime"]
		},
		{
			"id": "anchor_align_mirror", "target_id": "mirror", "priority": 30, "weight": 1.0,
			"min_loop": 3, "max_loop": 4, "required_flags": ["anchor_clock", "anchor_radio"], "forbidden_flags": ["anchor_mirror"],
			"once_per_run": true, "sets_flags": ["anchor_mirror", "door_unlocked_l3"], "clarity_delta": 3, "choice_archetype": "investigation",
			"speaker": "THOUGHT",
			"dialogue": "[ANCHOR 3/3 ALIGNED] The distortion clears into crystal glass. Your reflection nods in unison with you. The illusion is broken.",
			"world_effects": ["stabilize_mirror", "sfx_vote_chime"]
		},
		{
			"id": "l3_mirror_fracture_taunt", "target_id": "mirror", "priority": 20, "weight": 1.0,
			"min_loop": 3, "max_loop": 4, "forbidden_flags": ["anchor_mirror"],
			"cooldown_steps": 1, "suspicion_delta": 2, "choice_archetype": "defiance",
			"speaker": "THOUGHT",
			"dialogue": "Hairline fractures spread across the mirror. The silhouette behind your reflection presses its palm to the glass.",
			"world_effects": ["crack_mirror", "flicker_lights"]
		},
		{
			"id": "l3_door_locked", "target_id": "door", "priority": 10, "weight": 1.0,
			"min_loop": 3, "max_loop": 3, "forbidden_flags": ["door_unlocked_l3"],
			"speaker": "THOUGHT",
			"dialogue": "The frame vibrates softly. Answer the insistent telephone—or finish aligning the room's anchors.",
			"world_effects": ["sfx_door_locked"]
		},
		{
			"id": "l3_door_advance", "target_id": "door", "priority": 25, "weight": 1.0,
			"min_loop": 3, "max_loop": 3, "required_flags": ["door_unlocked_l3"], "once_per_loop": true,
			"speaker": "THOUGHT",
			"dialogue": "The floorboards tilt beneath your feet as the threshold pulls you into the final cycle...",
			"world_effects": ["open_door_and_advance_loop"]
		},

		# --- LOOP 4 ---
		{
			"id": "l4_phone_final", "target_id": "phone", "priority": 28, "weight": 1.0,
			"min_loop": 4, "max_loop": 99, "once_per_loop": true,
			"sets_flags": ["phone_answered_l4"], "choice_archetype": "obedience",
			"speaker": "VOICE",
			"dialogue": "This is the last ring. Come through the door now and take the receiver—or align the anchors in the room if you dare face waking life.",
			"world_effects": ["stop_phone_ring", "sfx_phone_pickup"]
		},
		{
			"id": "l4_photo_reveal", "target_id": "photograph", "priority": 24, "weight": 1.0,
			"min_loop": 3, "max_loop": 99, "once_per_loop": true,
			"clarity_delta": 1, "speaker": "THOUGHT",
			"dialogue": "The scratched-out face in the photograph has faded back in. Both figures outside Room 404 are you—before and after the night of 03:17."
		},
		{
			"id": "l4_door_need_resolution", "target_id": "door", "priority": 10, "weight": 1.0,
			"min_loop": 4, "max_loop": 99,
			"speaker": "THOUGHT",
			"dialogue": "The door awaits a choice: answer the final telephone call, push suspicion past the breaking point, or align all three anchors (Clock, Radio, Mirror).",
			"world_effects": ["sfx_door_locked"]
		},

		# --- GENERIC AMBIENT / REPEAT FALLBACKS (Weighted variety!) ---
		{
			"id": "generic_phone_dead_tone", "target_id": "phone", "priority": 1, "weight": 1.0,
			"min_loop": 1, "max_loop": 99, "speaker": "VOICE",
			"dialogue": "Only a low dial tone hums on the line—breathing in exact rhythm with your chest.",
			"world_effects": ["sfx_phone_pickup"]
		},
		{
			"id": "generic_phone_echo", "target_id": "phone", "priority": 1, "weight": 0.8,
			"min_loop": 2, "max_loop": 99, "speaker": "VOICE",
			"dialogue": "A faint magnetic echo replays your last footsteps through the earpiece.",
			"world_effects": ["sfx_phone_pickup"]
		},
		{
			"id": "generic_clock_after_align", "target_id": "clock", "priority": 2, "weight": 1.0,
			"min_loop": 1, "max_loop": 99, "required_flags": ["anchor_clock"],
			"speaker": "THOUGHT",
			"dialogue": "Locked steady at 03:17. The first anchor holds firm."
		},
		{
			"id": "generic_clock_repeat", "target_id": "clock", "priority": 1, "weight": 1.0,
			"min_loop": 1, "max_loop": 99,
			"speaker": "THOUGHT",
			"dialogue": "03:17. Time refuses to move forward on its own in here.",
			"world_effects": ["sfx_clock_tick"]
		},
		{
			"id": "generic_radio_after_align", "target_id": "radio", "priority": 2, "weight": 1.0,
			"min_loop": 1, "max_loop": 99, "required_flags": ["anchor_radio"],
			"speaker": "RADIO",
			"dialogue": "104.4 MHz hums with a clean carrier wave. The second anchor is locked."
		},
		{
			"id": "generic_journal_repeat", "target_id": "journal", "priority": 1, "weight": 1.0,
			"min_loop": 1, "max_loop": 99,
			"speaker": "JOURNAL",
			"dialogue": "Margins filled with tally marks—dozens of loops counted by a trembling hand."
		},
		{
			"id": "generic_photo_repeat", "target_id": "photograph", "priority": 1, "weight": 1.0,
			"min_loop": 1, "max_loop": 99,
			"speaker": "THOUGHT",
			"dialogue": "'104.4 MHz — 03:17' is penciled neatly across the back of the frame."
		},
		# Lowest-priority fallbacks so every interactable always answers (no silent dead ends).
		{
			"id": "generic_mirror_wait", "target_id": "mirror", "priority": 0, "weight": 1.0,
			"min_loop": 1, "max_loop": 99,
			"speaker": "THOUGHT",
			"dialogue": "Your reflection waits for you to blink first."
		},
		{
			"id": "generic_door_wait", "target_id": "door", "priority": 0, "weight": 1.0,
			"min_loop": 1, "max_loop": 99,
			"speaker": "THOUGHT",
			"dialogue": "The handle is cold. Not yet.",
			"world_effects": ["sfx_door_locked"]
		},
		{
			"id": "generic_radio_hiss", "target_id": "radio", "priority": 0, "weight": 1.0,
			"min_loop": 1, "max_loop": 99,
			"speaker": "RADIO",
			"dialogue": "Soft static. The dial will not settle on anything yet.",
			"world_effects": ["sfx_radio_static"]
		}
	]

	for d in defs:
		list.append(_event_from_dict(d))
	return list

static func _event_from_dict(d: Dictionary) -> DirectorEvent:
	var ev := DirectorEvent.new()
	ev.id = str(d.get("id", ""))
	ev.target_id = str(d.get("target_id", ""))
	ev.priority = int(d.get("priority", 0))
	ev.weight = float(d.get("weight", 1.0))
	ev.min_loop = int(d.get("min_loop", 1))
	ev.max_loop = int(d.get("max_loop", 99))
	ev.min_suspicion = int(d.get("min_suspicion", -99))
	ev.max_suspicion = int(d.get("max_suspicion", 999))
	ev.min_clarity = int(d.get("min_clarity", -99))
	ev.required_flags = PackedStringArray(d.get("required_flags", []))
	ev.forbidden_flags = PackedStringArray(d.get("forbidden_flags", []))
	ev.mutually_exclusive_events = PackedStringArray(d.get("mutually_exclusive_events", []))
	ev.cooldown_steps = int(d.get("cooldown_steps", 0))
	ev.once_per_run = bool(d.get("once_per_run", false))
	ev.once_per_loop = bool(d.get("once_per_loop", false))
	ev.sets_flags = PackedStringArray(d.get("sets_flags", []))
	ev.clears_flags = PackedStringArray(d.get("clears_flags", []))
	ev.suspicion_delta = int(d.get("suspicion_delta", 0))
	ev.clarity_delta = int(d.get("clarity_delta", 0))
	ev.choice_archetype = str(d.get("choice_archetype", ""))
	ev.speaker = str(d.get("speaker", ""))
	ev.dialogue = str(d.get("dialogue", ""))
	ev.world_effects = PackedStringArray(d.get("world_effects", []))
	return ev
