class_name EndingResolver
extends RefCounted
## Maps the explicit Lap 11 decision plus verified evidence to one of seven authored endings.
## No randomness, no hidden morality score: the recap shows exactly why an ending occurred.

const CHOICE_TO_ENDING: Dictionary = {
	"revoke": "ending_truth",
	"publish": "ending_hidden",
	"leave": "ending_escape",
	"control": "ending_director",
	"restore": "ending_replacement",
	"surrender": "ending_betrayal",
	"trial": "ending_loop"
}

static func is_option_available(option: Dictionary, state: CampaignState) -> bool:
	if option.get("requires_fragments", false) == true and not state.has_all_fragments():
		return false
	if option.get("requires_corroborations", false) == true and not state.has_all_corroborations():
		return false
	return true

static func resolve(state: CampaignState, choice_id: String) -> String:
	match choice_id:
		"publish":
			if state.has_all_fragments() and state.has_all_corroborations():
				return "ending_hidden"
			return "ending_truth" if state.has_all_fragments() else "ending_escape"
		"revoke":
			return "ending_truth" if state.has_all_fragments() else "ending_escape"
	return str(CHOICE_TO_ENDING.get(choice_id, ""))

static func recap(state: CampaignState, ending_id: String) -> String:
	var lib := ChapterLibrary.evidence_library()
	var lines: Array[String] = []
	lines.append("FINAL DECISION: %s" % _choice_label(state.final_choice))
	lines.append("ANCHOR FRAGMENTS: %d / 5     CORROBORATIONS: %d / 3" % [state.fragment_count(), state.corroboration_count()])
	lines.append("")
	lines.append("EVIDENCE (truth revealed):")
	for e in state.evidence:
		var src: Dictionary = lib.get(e["id"], {})
		var verdict := "AUTHENTIC" if bool(src.get("authentic", false)) else "FABRICATED"
		lines.append("  %s  [%s]%s" % [e["title"], verdict, "  (ECHO label)" if bool(e.get("echo", false)) else ""])
	lines.append("")
	lines.append("DECISIONS:")
	var keys := state.choices.keys()
	keys.sort()
	for k in keys:
		lines.append("  %s: %s" % [str(k).replace("_", " ").to_upper(), str(state.choices[k]).to_upper()])
	lines.append("")
	lines.append("TRUST — ECHO %d  |  AUTONOMY %d  |  INQUIRY %d  |  MARA %d" % [state.trust["echo"], state.trust["autonomy"], state.trust["inquiry"], state.trust["mara"]])
	lines.append("DIRECTOR EVENTS WITNESSED: %d" % (state.director.get("history", []) as Array).size())
	if ending_id == "ending_truth" and not state.has_all_corroborations():
		lines.append("")
		lines.append("Another ending requires all three optional corroborations (C1, C2, C3).")
	return "\n".join(lines)

static func _choice_label(choice_id: String) -> String:
	var ch := ChapterLibrary.get_chapter(11)
	for opt in ch.get("final_choice", {}).get("options", []):
		if str(opt["id"]) == choice_id:
			return str(opt["label"])
	return choice_id.to_upper()
