class_name BallScreenEffects
extends Node

### CHILD OF BALL

const MAX_BURST_PARTICLES := 400

@export_group("Particles")
@export var particles_enabled := true
@export var particle_color := Color.WHITE
@export var explosion_amount := 60
@export var bounce_amount := 8
@export var heat_intensity_boost := 0.75
@export var win_explosion_scale := 1.5
@export var win_heat_boost := 1.0

@export_group("Fireball")
@export var fireball_heat_threshold := 0.6
@export var fireball_scale := 1.0

@export_group("Screen Shake")
@export var camera: Camera2D
@export_range(0.0, 1.0) var shake_speed_threshold := 0.9
@export var max_shake_px := 28.0
@export var shake_decay := 2.2
@export var bounce_shake_trauma := 0.18
@export var score_shake_min := 0.15
@export var score_shake_max := 0.8
@export var win_shake_bonus := 0.35

var _ball: Ball
var _look: BallLook
var _trauma := 0.0
var _shake_active := false

func _ready() -> void:
	_ball = get_parent() as Ball
	if _ball == null:
		push_warning("BallScreenEffects must be a child of a Ball node.")
		set_process(false)
		return

	for sibling in _ball.get_children():
		if sibling is BallLook:
			_look = sibling
			break

	_ball.wall_bounced.connect(_on_wall_bounced)
	_ball.paddle_bounced.connect(_on_paddle_bounced)
	_ball.score_resolved.connect(_on_score_resolved)

func _process(delta: float) -> void:
	_update_shake(delta)

func _on_wall_bounced(_at: Vector2) -> void:
	_bounce_shake()

func _on_paddle_bounced(at: Vector2, normal_x: float) -> void:
	_bounce_shake()
	_burst(at, Vector2(normal_x, 0.0), bounce_amount, 70.0, 180.0, 3.0, 6.0, 0.3, 55.0)

func _on_score_resolved(at: Vector2, dir: Vector2, _winner: int, match_over: bool) -> void:
	var heat := _heat()

	var extra := 1.0
	if match_over:
		extra = win_explosion_scale * (1.0 + win_heat_boost * heat)
	_burst(at, dir, explosion_amount, 150.0, 480.0, 6.0, 14.0, 0.9, 80.0, extra)
	
	var trauma := lerpf(score_shake_min, score_shake_max, _ball.get_speed_fraction())
	if match_over:
		trauma += win_shake_bonus
	_add_trauma(trauma)

	if match_over and particles_enabled and heat >= fireball_heat_threshold:
		_fireball_explosion(at, dir)

func _heat() -> float:
	return _look.heat if _look != null else 0.0

func _heat_color() -> Color:
	return _look.heat_color if _look != null else Color.WHITE

func _burst(at: Vector2, dir: Vector2, amount: int, speed_min: float, speed_max: float,
		size_min: float, size_max: float, lifetime: float, spread_deg: float,
		extra_scale := 1.0) -> void:
	if !particles_enabled or amount <= 0:
		return
		
	var k := (1.0 + heat_intensity_boost * _heat()) * extra_scale
	var soft_k := sqrt(k)
	amount = mini(roundi(amount * k), MAX_BURST_PARTICLES)
	speed_min *= soft_k
	speed_max *= soft_k
	size_min *= soft_k
	size_max *= soft_k
	var tint := particle_color * _heat_color()

	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = lifetime
	p.direction = dir
	p.spread = spread_deg
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.damping_min = speed_min * 0.8 / lifetime
	p.damping_max = speed_max * 0.9 / lifetime
	p.scale_amount_min = size_min
	p.scale_amount_max = size_max
	p.position = at
	p.z_index = _ball.z_index + 1

	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.3))
	p.scale_amount_curve = shrink

	var fade := Gradient.new()
	fade.set_color(0, tint)
	fade.set_color(1, Color(tint, 0.0))
	p.color_ramp = fade

	p.finished.connect(p.queue_free)
	_ball.get_parent().add_child(p)
	p.emitting = true
	

func _fireball_explosion(at: Vector2, dir: Vector2) -> void:
	
	var t := clampf(inverse_lerp(fireball_heat_threshold, 1.0, _heat()), 0.0, 1.0)
	var k := fireball_scale * (1.0 + t * 0.75)
	var up := Vector2(0.0, -1.0)
	
	_fire_layer(at, dir, {
		"amount": 36 * k, "lifetime": 0.4, "spread": 180.0,
		"speed": Vector2(0.0, 220.0) * k, "size": Vector2(22.0, 46.0) * k,
		"gravity": Vector2.ZERO, "damping": 300.0,
		"offsets": [0.0, 0.4, 1.0],
		"colors": [Color(1, 1, 1, 1), Color(1.0, 0.9, 0.35, 0.9), Color(1.0, 0.5, 0.0, 0.0)],
		"curve": [Vector2(0.0, 0.5), Vector2(0.25, 1.0), Vector2(1.0, 0.0)],
	})
	
	_fire_layer(at, dir, {
		"amount": 140 * k, "lifetime": 1.2, "spread": 75.0,
		"speed": Vector2(140.0, 560.0) * k, "size": Vector2(12.0, 30.0) * k,
		"gravity": up * 320.0, "damping": 260.0,
		"offsets": [0.0, 0.15, 0.4, 0.75, 1.0],
		"colors": [
			Color(1.0, 1.0, 0.85, 1.0),
			Color(1.0, 0.85, 0.15, 1.0),
			Color(1.0, 0.45, 0.0, 0.95),
			Color(0.8, 0.08, 0.02, 0.6),
			Color(0.15, 0.1, 0.1, 0.0),
		],
		"curve": [Vector2(0.0, 0.6), Vector2(0.2, 1.0), Vector2(1.0, 0.0)],
	})
	
	_fire_layer(at, up.lerp(dir, 0.4).normalized(), {
		"amount": 50 * k, "lifetime": 1.5, "spread": 40.0,
		"speed": Vector2(200.0, 700.0) * k, "size": Vector2(8.0, 18.0) * k,
		"gravity": up * 420.0, "damping": 200.0,
		"offsets": [0.0, 0.3, 0.7, 1.0],
		"colors": [
			Color(1.0, 0.9, 0.3, 1.0),
			Color(1.0, 0.4, 0.0, 1.0),
			Color(0.7, 0.05, 0.02, 0.5),
			Color(0.1, 0.05, 0.05, 0.0),
		],
		"curve": [Vector2(0.0, 1.0), Vector2(1.0, 0.0)],
	})
	
	_fire_layer(at, dir, {
		"amount": 70 * k, "lifetime": 1.8, "spread": 110.0,
		"speed": Vector2(300.0, 1000.0) * k, "size": Vector2(3.0, 6.0) * k,
		"gravity": Vector2(0.0, 260.0), "damping": 120.0,
		"offsets": [0.0, 0.5, 1.0],
		"colors": [Color(1.0, 0.85, 0.3, 1.0), Color(1.0, 0.35, 0.0, 1.0), Color(0.6, 0.05, 0.0, 0.0)],
		"curve": [Vector2(0.0, 1.0), Vector2(1.0, 0.2)],
	})
	
func _fire_layer(at: Vector2, dir: Vector2, s: Dictionary) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = mini(int(s["amount"]), MAX_BURST_PARTICLES)
	p.lifetime = s["lifetime"]
	p.direction = dir
	p.spread = s["spread"]
	p.gravity = s["gravity"]
	var speed: Vector2 = s["speed"]
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.damping_min = float(s["damping"]) * 0.7
	p.damping_max = float(s["damping"])
	var size: Vector2 = s["size"]
	p.scale_amount_min = size.x
	p.scale_amount_max = size.y
	p.angle_max = 360.0
	p.position = at
	p.z_index = _ball.z_index + 2

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat

	var curve := Curve.new()
	for pt: Vector2 in s["curve"]:
		curve.add_point(pt)
	p.scale_amount_curve = curve

	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array(s["offsets"])
	ramp.colors = PackedColorArray(s["colors"])
	p.color_ramp = ramp

	p.finished.connect(p.queue_free)
	_ball.get_parent().add_child(p)
	p.emitting = true
	

func _add_trauma(amount: float) -> void:
	_trauma = minf(_trauma + amount, 1.0)

func _bounce_shake() -> void:
	if _ball.get_speed_fraction() >= shake_speed_threshold:
		_add_trauma(bounce_shake_trauma)

func _update_shake(delta: float) -> void:
	if _trauma <= 0.0:
		if _shake_active:
			_set_shake_offset(Vector2.ZERO)
			_shake_active = false
		return

	_trauma = maxf(_trauma - shake_decay * delta, 0.0)
	var strength := _trauma * _trauma * max_shake_px
	var offset := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * strength
	_set_shake_offset(offset)
	_shake_active = true

func _set_shake_offset(offset: Vector2) -> void:
	var cam := camera if camera != null else get_viewport().get_camera_2d()
	if cam != null:
		cam.offset = offset
	else:
		get_viewport().canvas_transform = Transform2D(0.0, offset)
