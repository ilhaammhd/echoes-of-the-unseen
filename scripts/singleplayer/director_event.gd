class_name DirectorEvent
extends Resource

@export var id: String = ""
@export var target_id: String = ""
@export var priority: int = 0
@export var weight: float = 1.0
@export var min_loop: int = 1
@export var max_loop: int = 99
@export var min_suspicion: int = -99
@export var max_suspicion: int = 999
@export var min_clarity: int = -99
@export var required_flags: PackedStringArray = PackedStringArray()
@export var forbidden_flags: PackedStringArray = PackedStringArray()
@export var mutually_exclusive_events: PackedStringArray = PackedStringArray()
@export var cooldown_steps: int = 0
@export var once_per_run: bool = false
@export var once_per_loop: bool = false

@export var sets_flags: PackedStringArray = PackedStringArray()
@export var clears_flags: PackedStringArray = PackedStringArray()
@export var suspicion_delta: int = 0
@export var clarity_delta: int = 0
@export var choice_archetype: String = ""
@export var speaker: String = ""
@export_multiline var dialogue: String = ""
@export var world_effects: PackedStringArray = PackedStringArray()
