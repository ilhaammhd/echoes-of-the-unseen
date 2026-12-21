extends Node

# Strict separation between offline Single-Player and ENet Local Wi-Fi Multiplayer.
enum Mode {
	NONE = 0,
	SINGLE_PLAYER = 1,
	MULTIPLAYER = 2
}

signal mode_changed(new_mode: int)

var current_mode: int = Mode.NONE
var sp_start_fresh: bool = true
var last_abort_reason: String = ""

func start_single_player_new() -> void:
	_ensure_disconnected_from_multiplayer()
	SaveManager.clear_active_run()
	current_mode = Mode.SINGLE_PLAYER
	sp_start_fresh = true
	last_abort_reason = ""
	mode_changed.emit(current_mode)
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func start_single_player_continue() -> bool:
	if not SaveManager.has_active_run():
		return false
	_ensure_disconnected_from_multiplayer()
	current_mode = Mode.SINGLE_PLAYER
	sp_start_fresh = false
	last_abort_reason = ""
	mode_changed.emit(current_mode)
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	return true

func enter_multiplayer_match() -> bool:
	if not is_valid_multiplayer_session():
		last_abort_reason = "Cannot enter multiplayer match without an active local Wi-Fi connection."
		return false
	current_mode = Mode.MULTIPLAYER
	last_abort_reason = ""
	mode_changed.emit(current_mode)
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	return true

func is_valid_multiplayer_session() -> bool:
	if not is_instance_valid(NetworkManager):
		return false
	return NetworkManager.has_active_connection()

func return_to_main_menu(reason: String = "") -> void:
	if current_mode == Mode.MULTIPLAYER and is_instance_valid(NetworkManager):
		NetworkManager.shutdown_network()
	current_mode = Mode.NONE
	last_abort_reason = reason
	mode_changed.emit(current_mode)
	get_tree().change_scene_to_file("res://scenes/title_screen.tscn")

func _ensure_disconnected_from_multiplayer() -> void:
	if is_instance_valid(NetworkManager) and NetworkManager.has_active_connection():
		NetworkManager.shutdown_network()
