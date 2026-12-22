extends Button

const LEVEL_LABELS := ["DUMMY", "BASIC", "ADV.", "UNFAIR", "FUTILE"]

const LEVEL_COLORS := [
	Color("00a305ff"),
	Color("bebe00ff"),
	Color("c50000ff"),
	Color("c80097ff"),
	Color("9855b1ff")
]

const LEVEL_NOTES := ["Gb3", "F3", "E3", "Eb3", "D3"]

const MIN_CRUNCH := 0.0
const MAX_CRUNCH := 1.0

const JUMP_HEIGHT := 3.0

var i := 0
var _rest_y := 0.0
var _jump_tween: Tween

func _ready() -> void:
	_rest_y = position.y
	i = clampi(int(GameState.cpu_level), 0, LEVEL_LABELS.size() - 1)
	update_button()
	pressed.connect(_on_pressed)

func _on_pressed() -> void:
	i = (i + 1) % LEVEL_LABELS.size()
	GameState.cpu_level = i

	var note: String = LEVEL_NOTES[i]
	chiptune.play_sweep(0.075, note, note, chiptune.WaveType.TRIANGLE, 0.5, 0.55, _level_crunch())
	update_button()
	_play_jump()

func _play_jump() -> void:
	if _jump_tween and _jump_tween.is_valid():
		_jump_tween.kill()

	position.y = _rest_y
	_jump_tween = create_tween()
	_jump_tween.set_trans(Tween.TRANS_QUAD)
	_jump_tween.tween_property(self, "position:y", _rest_y - JUMP_HEIGHT, 0.01).set_ease(Tween.EASE_OUT)
	_jump_tween.tween_property(self, "position:y", _rest_y, 0.05).set_ease(Tween.EASE_IN)

func _level_crunch() -> float:
	var progress := float(i) / float(LEVEL_LABELS.size() - 1)
	return lerpf(MIN_CRUNCH, MAX_CRUNCH, progress)

func update_button() -> void:
	text = LEVEL_LABELS[i]

	var stylebox := get_theme_stylebox("normal").duplicate()
	stylebox.bg_color = LEVEL_COLORS[i]
	add_theme_stylebox_override("normal", stylebox)

	var hover_stylebox := get_theme_stylebox("hover").duplicate()
	hover_stylebox.bg_color = LEVEL_COLORS[i].lerp(Color.BLACK, 0.3)
	add_theme_stylebox_override("hover", hover_stylebox)
