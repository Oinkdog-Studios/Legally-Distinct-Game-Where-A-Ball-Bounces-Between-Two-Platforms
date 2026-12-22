extends Label

@export var done_escaping := "Exiting..."
@export var escape_notif := "Hold Esc to exit."

const FADE_TIME := 1.0

var _tween: Tween

func _ready() -> void:
	modulate.a = 0.0
	get_parent().connect("_is_escaping", _on_is_escaping)

func _on_is_escaping(escaping: bool) -> void:
	if GameState.match_over:
		return
	
	if _tween:
		_tween.kill()
	
	modulate.a = 0.0
	
	if escaping:
		text = escape_notif
		_tween = create_tween()
		_tween.tween_property(self, "modulate:a", 1.0, FADE_TIME)

func _process(delta: float) -> void:
	if GameState.match_over:
		text = done_escaping
