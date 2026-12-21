extends Node
## Owns the top-level game mode and scene transitions.
## Single-player and multiplayer never share runtime state: entering one mode tears down the other.

enum Mode {
	NONE = 0,
	SINGLE_PLAYER = 1,
	MULTIPLAYER = 2
}

signal mode_changed(new_mode: int)

const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"
const GAME_SCENE := "res://scenes/main.tscn"

var current_mode: int = Mode.NONE
var sp_start_fresh: bool = true
## Message shown once on the main menu (e.g. why a session ended).
var last_abort_reason: String = ""

func start_single_player_new() -> void:
	_ensure_disconnected_from_multiplayer()
	SaveManager.clear_active_run()
	_enter_single_player(true)

func start_single_player_continue() -> bool:
	if not SaveManager.has_active_run():
		last_abort_reason = "No saved game was found."
		return false
	_ensure_disconnected_from_multiplayer()
	_enter_single_player(false)
	return true

func _enter_single_player(fresh: bool) -> void:
	current_mode = Mode.SINGLE_PLAYER
	sp_start_fresh = fresh
	last_abort_reason = ""
	_change_scene(GAME_SCENE)

func enter_multiplayer_match() -> bool:
	if not is_valid_multiplayer_session():
		last_abort_reason = "Cannot enter a multiplayer match without an active local Wi-Fi connection."
		return false
	current_mode = Mode.MULTIPLAYER
	last_abort_reason = ""
	_change_scene(GAME_SCENE)
	return true

func is_valid_multiplayer_session() -> bool:
	return is_instance_valid(NetworkManager) and NetworkManager.has_active_connection()

func return_to_main_menu(reason: String = "") -> void:
	if current_mode == Mode.MULTIPLAYER and is_instance_valid(NetworkManager):
		NetworkManager.shutdown_network()
	current_mode = Mode.NONE
	last_abort_reason = reason
	_change_scene(MAIN_MENU_SCENE)

func _change_scene(path: String) -> void:
	get_tree().paused = false
	mode_changed.emit(current_mode)
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("GameManager: failed to change scene to %s (error %d)." % [path, err])

func _ensure_disconnected_from_multiplayer() -> void:
	if is_instance_valid(NetworkManager) and NetworkManager.conn_state != NetworkManager.ConnState.IDLE:
		NetworkManager.shutdown_network()
