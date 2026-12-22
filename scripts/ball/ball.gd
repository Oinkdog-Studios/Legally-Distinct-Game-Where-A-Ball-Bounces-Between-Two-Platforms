class_name Ball
extends CollisionShape2D

signal point_scored(winner: int)
signal score_resolved(at: Vector2, dir: Vector2, winner: int, match_over: bool)
signal wall_bounced(at: Vector2)
signal paddle_bounced(at: Vector2, normal_x: float)
signal speed_changed(speed: float)
signal ball_reset

@export var initial_speed := 420.0
@export var speed_increment := 50.0

# GOOD MAX SPEED IS 1500
@export var max_speed := 1500.0
@export var max_bounce_angle_deg := 55.0

@export var paddle1: CollisionShape2D
@export var paddle2: CollisionShape2D

var velocity := Vector2.ZERO
var current_speed := 0.0
var match_over: bool:
	get:
		return GameState.match_over

func _ready() -> void:
	GameState.start_match()
	reset_ball(1 if randf() < 0.5 else -1)

func _process(delta: float) -> void:
	var viewport_size := get_viewport_rect().size
	var half_size := ShapeUtils.half_size(self)

	position += velocity * delta
	_handle_wall_bounce(viewport_size.y, half_size.y)
	_handle_paddle_collisions(half_size)
	_handle_scoring(viewport_size.x, half_size.x)

func reset_ball(serve_dir_x: int) -> void:
	position = get_viewport_rect().size * 0.5
	_set_speed(initial_speed)

	var angle := randf_range(deg_to_rad(-25.0), deg_to_rad(25.0))
	velocity = Vector2(cos(angle) * serve_dir_x, sin(angle)) * current_speed
	ball_reset.emit()

## 0 at initial_speed, 1 at max_speed.
func get_speed_ratio() -> float:
	return clampf(inverse_lerp(initial_speed, max_speed, current_speed), 0.0, 1.0)

## current_speed / max_speed (0-1).
func get_speed_fraction() -> float:
	return clampf(current_speed / max_speed, 0.0, 1.0)

func _set_speed(value: float) -> void:
	current_speed = value
	speed_changed.emit(current_speed)

func _handle_wall_bounce(viewport_h: float, half_h: float) -> void:
	var edge_y: float
	if position.y - half_h <= 0.0:
		position.y = half_h
		velocity.y = absf(velocity.y)
		edge_y = 0.0
	elif position.y + half_h >= viewport_h:
		position.y = viewport_h - half_h
		velocity.y = -absf(velocity.y)
		edge_y = viewport_h
	else:
		return

	wall_bounced.emit(Vector2(position.x, edge_y))

func _handle_paddle_collisions(ball_half: Vector2) -> void:
	if velocity.x < 0.0 and paddle1 != null and _overlaps_paddle(paddle1, ball_half):
		_bounce_off_paddle(paddle1, 1.0, ball_half)
	elif velocity.x > 0.0 and paddle2 != null and _overlaps_paddle(paddle2, ball_half):
		_bounce_off_paddle(paddle2, -1.0, ball_half)

func _handle_scoring(viewport_w: float, half_w: float) -> void:
	if match_over:
		return

	var viewport_size := get_viewport_rect().size
	var edge_y := clampf(position.y, 0.0, viewport_size.y)

	if position.x + half_w < 0.0:
		GameState.add_point(2)        # may end the match, so match_over is correct below
		point_scored.emit(2)
		score_resolved.emit(Vector2(0.0, edge_y), Vector2.RIGHT, 2, match_over)
		if !match_over:
			reset_ball(-1)
	elif position.x - half_w > viewport_w:
		GameState.add_point(1)
		point_scored.emit(1)
		score_resolved.emit(Vector2(viewport_w, edge_y), Vector2.LEFT, 1, match_over)
		if !match_over:
			reset_ball(1)

func _bounce_off_paddle(paddle: CollisionShape2D, normal_x: float, ball_half: Vector2) -> void:
	var paddle_half := ShapeUtils.half_size(paddle)
	var rel_y := clampf((position.y - paddle.position.y) / maxf(paddle_half.y, 1.0), -1.0, 1.0)
	var bounce_angle := rel_y * deg_to_rad(max_bounce_angle_deg)

	_set_speed(minf(current_speed + speed_increment, max_speed))
	velocity = Vector2(cos(bounce_angle) * normal_x, sin(bounce_angle)) * current_speed

	position.x = paddle.position.x + (paddle_half.x + ball_half.x) * normal_x

	var contact := Vector2(paddle.position.x + paddle_half.x * normal_x, position.y)
	paddle_bounced.emit(contact, normal_x)

func _overlaps_paddle(paddle: CollisionShape2D, ball_half: Vector2) -> bool:
	var paddle_half := ShapeUtils.half_size(paddle)
	var ball_rect := Rect2(position - ball_half, ball_half * 2.0)
	var paddle_rect := Rect2(paddle.position - paddle_half, paddle_half * 2.0)
	return ball_rect.intersects(paddle_rect)
