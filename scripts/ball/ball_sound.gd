class_name BallSound
extends Node

### CHILD OF BALL

@export var crunch_enabled := true
@export_range(0.0, 1.0) var crunch_start := 0.35
@export_range(0.3, 3.0) var crunch_curve := 1.0
@export_range(0.0, 1.0) var crunch_amount := 1.0

var _ball: Ball

func _ready() -> void:
	_ball = get_parent() as Ball
	if _ball == null:
		push_warning("BallSound must be a child of a Ball node.")
		return

	_ball.wall_bounced.connect(_on_wall_bounced)
	_ball.paddle_bounced.connect(_on_paddle_bounced)
	_ball.score_resolved.connect(_on_score_resolved)

func _on_wall_bounced(_at: Vector2) -> void:
	chiptune._play_sfx(
		chiptune.make_sweep_wave(0.085, "A2", "A2", chiptune.WaveType.TRIANGLE, 0.5, 0.65, _intensity())
	)

func _on_paddle_bounced(_at: Vector2, _normal_x: float) -> void:
	chiptune._play_sfx(
		chiptune.make_sweep_wave(0.085, "E3", "E4", chiptune.WaveType.TRIANGLE, 0.5, 0.65, _intensity())
	)

func _on_score_resolved(_at: Vector2, _dir: Vector2, _winner: int, match_over: bool) -> void:
	chiptune.play_score(_intensity(), match_over)

func _intensity() -> float:
	if !crunch_enabled:
		return 0.0
	var progress := clampf(inverse_lerp(crunch_start, 1.0, _ball.get_speed_ratio()), 0.0, 1.0)
	return pow(progress, crunch_curve) * crunch_amount
