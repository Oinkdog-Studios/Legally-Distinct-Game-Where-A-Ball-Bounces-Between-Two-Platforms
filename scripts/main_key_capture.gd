extends Node2D

signal _is_escaping(escaping: bool)

var escaping := false
var esc_start := 0.0

func _process(delta: float) -> void:
	if (Input.is_action_pressed("escape_main") && !escaping):
		esc_start = Time.get_unix_time_from_system()
		escaping = true
		_is_escaping.emit(true)
	if (Input.is_action_just_released("escape_main")):
		escaping = false
		_is_escaping.emit(false)
	if (escaping && (Time.get_unix_time_from_system()-esc_start)>1):
		GameState.cancel_match()
