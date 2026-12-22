class_name BallLook
extends Node

### CHILD OF BALL

@export var trail: Line2D
@export var trail_max_points := 18
@export var trail_min_segment_dist := 4.0

@export_group("Heat")
@export var heat_enabled := true
@export var heat_gradient: Gradient
@export var heat_full_speed := 0.0
@export var extra_tint_targets: Array[CanvasItem] = []

# 0 -> 1
var heat := 0.0
var heat_color := Color.WHITE

var _ball: Ball

func _ready() -> void:
	_ball = get_parent() as Ball
	if _ball == null:
		push_warning("BallLook must be a child of a Ball node.")
		set_process(false)
		return

	if heat_gradient == null:
		heat_gradient = _build_default_heat_gradient()
	_setup_trail()

	_ball.speed_changed.connect(_on_speed_changed)
	_ball.ball_reset.connect(_on_ball_reset)

func _process(_delta: float) -> void:
	_update_trail()

func _on_ball_reset() -> void:
	if trail != null:
		trail.clear_points()
		trail.add_point(_ball.global_position)

func _on_speed_changed(speed: float) -> void:
	if heat_enabled:
		var full_speed := heat_full_speed if heat_full_speed > 0.0 else _ball.max_speed
		heat = clampf(inverse_lerp(_ball.initial_speed, full_speed, speed), 0.0, 1.0)
		heat_color = heat_gradient.sample(heat)
	else:
		heat = 0.0
		heat_color = Color.WHITE

	_ball.modulate = heat_color
	if trail != null:
		trail.modulate = heat_color
	for target in extra_tint_targets:
		if target != null:
			target.modulate = heat_color

func _build_default_heat_gradient() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
	g.colors = PackedColorArray([
		Color.WHITE,
		Color(1.0, 0.92, 0.1),
		Color(1.0, 0.5, 0.0),
		Color(0.95, 0.05, 0.05),
	])
	return g

func _setup_trail() -> void:
	if trail == null:
		return
	trail.top_level = true
	trail.position = Vector2.ZERO
	trail.rotation = 0.0
	trail.scale = Vector2.ONE
	trail.z_index = _ball.z_index - 1

func _update_trail() -> void:
	if trail == null:
		return

	var pt := _ball.global_position
	if trail.get_point_count() == 0:
		trail.add_point(pt)
		return

	var last := trail.get_point_position(trail.get_point_count() - 1)
	if last.distance_to(pt) >= trail_min_segment_dist:
		trail.add_point(pt)
		while trail.get_point_count() > trail_max_points:
			trail.remove_point(0)
