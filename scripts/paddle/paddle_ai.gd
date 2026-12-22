class_name PaddleAI
extends Node

# ATTACHED AS CHILD OF PADDLE

const OFFSET_SLEW_PX_PER_SEC := 120.0
const STOP_RADIUS_FRACTION := 0.6
const INSTANT_REACTION_PRIORITY := 100

const EDGE_AIM_START_RADIUS := 10.0
const EDGE_AIM_SAFETY_PX := 4.0
const EDGE_AIM_TIME_MARGIN := 0.9
const EDGE_SIGN_HYSTERESIS_PX := 40.0

const RECENTER_START_PX := 10.0
const RECENTER_STOP_PX := 5.0

enum AIPreset { DUMMY, BASIC, HUMAN, UNFAIR, FUTILE, CUSTOM }

@export var ball: Ball

@export var ai_preset: AIPreset = AIPreset.HUMAN:
	set(value):
		ai_preset = value
		if is_node_ready():
			_apply_preset()

@export_group("AI Tuning (overwritten by presets, except CUSTOM)")
@export var use_prediction := true
@export var predict_wall_bounces := true
@export var prediction_max_time := 0.7
@export var max_predicted_bounces := 1
@export var follow_when_receding := false
@export var target_refresh_interval := 0.0

@export var instant_hit_reaction := false
@export_range(0.0, 1.0, 0.05) var edge_hit_chance := 0.0
@export_range(0.0, 1.0, 0.05) var edge_hit_fraction := 0.85

@export var return_to_center := false
@export var ai_move_delay := 0.1
@export var ai_decision_interval := 0.08
@export var deadzone_px := -1.0
@export var prediction_error_px := 45.0
@export var overshoot_chance := 0.2
@export var overshoot_px := 24.0
@export_range(0.0, 1.0, 0.05) var hesitations_chance := 0.15
@export var recheck_interval := 0.4

var enabled := true:
	set(value):
		enabled = value
		set_process(value)
		if !value:
			reset_state()

var _paddle: Paddle

var _prev_ball_dir_x := 0
var _ai_move_delay_timer := 0.0
var _ai_recheck_timer := 0.0
var _ai_decision_timer := 0.0
var _ai_sample_timer := 0.0
var _ai_sampled_y := 0.0
var _ai_target_offset := 0.0
var _ai_target_offset_goal := 0.0
var _ai_instant_pending := false
var _ai_edge_rolled := false
var _ai_edge_aim := false
var _ai_edge_sign := 0
var _ai_press_up := false
var _ai_press_down := false

func _ready() -> void:
	_paddle = get_parent() as Paddle
	if _paddle == null:
		push_warning("PaddleAI must be a child of a Paddle node.")
		set_process(false)
		return
	_apply_preset()

func _process(delta: float) -> void:
	_update_ai_actions(delta)

	if _ai_press_down:
		_paddle.move(false, delta)
	if _ai_press_up:
		_paddle.move(true, delta)

func reset_state() -> void:
	_prev_ball_dir_x = 0
	_ai_move_delay_timer = 0.0
	_ai_recheck_timer = 0.0
	_ai_decision_timer = 0.0
	_ai_sample_timer = 0.0
	_ai_target_offset = 0.0
	_ai_target_offset_goal = 0.0
	_ai_instant_pending = false
	_ai_edge_rolled = false
	_ai_edge_aim = false
	_ai_edge_sign = 0
	_ai_press_up = false
	_ai_press_down = false

func _apply_preset() -> void:
	if ai_preset != AIPreset.CUSTOM:
		target_refresh_interval = 0.0
		instant_hit_reaction = false
		edge_hit_chance = 0.0
		return_to_center = false

	match ai_preset:
		AIPreset.DUMMY:
			use_prediction = false
			predict_wall_bounces = false
			prediction_max_time = 0.0
			max_predicted_bounces = 0
			follow_when_receding = true
			target_refresh_interval = 0.4
			ai_move_delay = 0.3
			ai_decision_interval = 0.12
			deadzone_px = 20.0
			prediction_error_px = 40.0
			overshoot_chance = 0.5
			overshoot_px = 30.0
			hesitations_chance = 0.5
			recheck_interval = 0.4
		AIPreset.BASIC:
			use_prediction = true
			predict_wall_bounces = false
			prediction_max_time = 0.6
			max_predicted_bounces = 0
			follow_when_receding = false
			ai_move_delay = 0.25
			ai_decision_interval = 0.15
			deadzone_px = -1.0
			prediction_error_px = 90.0
			overshoot_chance = 0.35
			overshoot_px = 40.0
			hesitations_chance = 0.35
			recheck_interval = 0.9
		AIPreset.HUMAN:
			use_prediction = true
			predict_wall_bounces = true
			prediction_max_time = 0.3
			max_predicted_bounces = 1
			follow_when_receding = false
			ai_move_delay = 0.75
			ai_decision_interval = 0.1
			deadzone_px = -1.0
			prediction_error_px = 60.0
			overshoot_chance = 0.15
			overshoot_px = 30.0
			hesitations_chance = 0.15
			recheck_interval = 0.45
		AIPreset.UNFAIR:
			use_prediction = true
			predict_wall_bounces = true
			prediction_max_time = 1.2
			max_predicted_bounces = 2
			follow_when_receding = false
			edge_hit_chance = 0.5
			edge_hit_fraction = 0.85
			ai_move_delay = 0.03
			ai_decision_interval = 0.04
			deadzone_px = -1.0
			prediction_error_px = 15.0
			overshoot_chance = 0.1
			overshoot_px = 10.0
			hesitations_chance = 0.05
			recheck_interval = 0.5
		AIPreset.FUTILE:
			use_prediction = true
			predict_wall_bounces = true
			prediction_max_time = 99.0
			max_predicted_bounces = 99
			follow_when_receding = false
			instant_hit_reaction = true
			edge_hit_chance = 0.5
			edge_hit_fraction = 1.0
			return_to_center = true
			ai_move_delay = 0.0
			ai_decision_interval = 0.0
			deadzone_px = 12.0
			prediction_error_px = 0.0
			overshoot_chance = 0.0
			overshoot_px = 0.0
			hesitations_chance = 0.0
			recheck_interval = 0.25
		AIPreset.CUSTOM:
			pass

	process_priority = INSTANT_REACTION_PRIORITY if instant_hit_reaction else 0

func _stop_ai() -> void:
	_ai_press_up = false
	_ai_press_down = false

func _update_ai_actions(delta: float) -> void:
	if ball == null:
		_stop_ai()
		return

	var vel: Vector2 = ball.velocity
	var dir_x := 0
	if vel.x < -0.01:
		dir_x = -1
	elif vel.x > 0.01:
		dir_x = 1

	var heading_toward_me := (_paddle.paddle == 1 and dir_x < 0) or (_paddle.paddle == 2 and dir_x > 0)

	if dir_x != 0 and dir_x != _prev_ball_dir_x:
		_prev_ball_dir_x = dir_x
		_ai_move_delay_timer = ai_move_delay
		_ai_recheck_timer = recheck_interval
		_roll_prediction_offset()
		_ai_target_offset = _ai_target_offset_goal

		if instant_hit_reaction and heading_toward_me:
			_ai_move_delay_timer = 0.0
			_ai_decision_timer = 0.0
			_ai_instant_pending = true
			_stop_ai()

	_ai_move_delay_timer = maxf(0.0, _ai_move_delay_timer - delta)
	_ai_decision_timer = maxf(0.0, _ai_decision_timer - delta)

	_ai_recheck_timer -= delta
	if _ai_recheck_timer <= 0.0:
		_ai_recheck_timer = recheck_interval
		_roll_prediction_offset()
	_ai_target_offset = move_toward(_ai_target_offset, _ai_target_offset_goal, OFFSET_SLEW_PX_PER_SEC * delta)

	if !heading_toward_me and !follow_when_receding:
		_ai_instant_pending = false
		_ai_edge_rolled = false
		_ai_edge_aim = false
		_ai_edge_sign = 0
		if return_to_center:
			_recenter()
		else:
			_stop_ai()
		return

	if heading_toward_me and !_ai_edge_rolled:
		_ai_edge_rolled = true
		_ai_edge_aim = edge_hit_chance > 0.0 and randf() < edge_hit_chance
		_ai_edge_sign = 0

	var predicted_y: float
	if use_prediction and heading_toward_me:
		predicted_y = _predict_ball_y(vel) + _ai_target_offset
	else:
		predicted_y = _get_tracked_ball_y(delta) + _ai_target_offset

	var start_radius := deadzone_px
	if start_radius < 0.0:
		start_radius = _paddle.get_half_size().y + ShapeUtils.half_size(ball).y

	if _ai_edge_aim and use_prediction and heading_toward_me:
		var edge_y := _edge_target_y(predicted_y, vel)
		if is_nan(edge_y):
			_ai_edge_aim = false
		else:
			predicted_y = edge_y
			start_radius = EDGE_AIM_START_RADIUS

	var stop_radius := start_radius * STOP_RADIUS_FRACTION

	var dist := predicted_y - _paddle.global_position.y

	if _ai_press_up or _ai_press_down:
		var wrong_way := (_ai_press_up and dist > 0.0) or (_ai_press_down and dist < 0.0)
		if wrong_way or absf(dist) <= stop_radius:
			_stop_ai()
		return

	if absf(dist) <= start_radius:
		return

	if _ai_instant_pending:
		_ai_instant_pending = false
		_ai_decision_timer = ai_decision_interval
	else:
		if _ai_move_delay_timer > 0.0 or _ai_decision_timer > 0.0:
			return
		_ai_decision_timer = ai_decision_interval
		if hesitations_chance > 0.0 and randf() < hesitations_chance:
			return

	_ai_press_up = dist < 0.0
	_ai_press_down = dist > 0.0

func _recenter() -> void:
	var dist := _viewport_height() * 0.5 - _paddle.global_position.y

	if _ai_press_up or _ai_press_down:
		var wrong_way := (_ai_press_up and dist > 0.0) or (_ai_press_down and dist < 0.0)
		if wrong_way or absf(dist) <= RECENTER_STOP_PX:
			_stop_ai()
		return

	if absf(dist) <= RECENTER_START_PX:
		return
	_ai_press_up = dist < 0.0
	_ai_press_down = dist > 0.0

func _edge_target_y(predicted_y: float, vel: Vector2) -> float:
	var paddle_half := _paddle.get_half_size().y
	var ball_half := ShapeUtils.half_size(ball).y

	var mag := minf(edge_hit_fraction * paddle_half,
			paddle_half + ball_half - EDGE_AIM_START_RADIUS - EDGE_AIM_SAFETY_PX)
	if mag < paddle_half * 0.3:
		return NAN

	var viewport_h := _viewport_height()
	var min_c := paddle_half
	var max_c := viewport_h - paddle_half

	var dy := predicted_y - viewport_h * 0.5
	var wanted_sign := 1 if dy < 0.0 else -1
	if _ai_edge_sign == 0:
		_ai_edge_sign = wanted_sign
	elif wanted_sign != _ai_edge_sign and absf(dy) > EDGE_SIGN_HYSTERESIS_PX:
		_ai_edge_sign = wanted_sign

	var target := predicted_y - _ai_edge_sign * mag
	if target < min_c or target > max_c:
		target = predicted_y + _ai_edge_sign * mag
	target = clampf(target, min_c, max_c)

	var budget := _paddle.speed * _time_to_face(vel) * EDGE_AIM_TIME_MARGIN
	if absf(target - _paddle.global_position.y) > budget:
		return NAN

	return target

func _time_to_face(vel: Vector2) -> float:
	var gap := absf(_paddle.global_position.x - ball.global_position.x) \
			- (_paddle.get_half_size().x + ShapeUtils.half_size(ball).x)
	return maxf(gap, 0.0) / maxf(absf(vel.x), 0.001)

func _get_tracked_ball_y(delta: float) -> float:
	_ai_sample_timer -= delta
	if _ai_sample_timer <= 0.0:
		_ai_sample_timer = target_refresh_interval
		_ai_sampled_y = ball.global_position.y
	return _ai_sampled_y

func _roll_prediction_offset() -> void:
	var offset := randf_range(-prediction_error_px, prediction_error_px)
	if randf() < overshoot_chance:
		var sign_dir := -1.0 if randf() < 0.5 else 1.0
		offset += sign_dir * overshoot_px
	_ai_target_offset_goal = offset

func _predict_ball_y(vel: Vector2) -> float:
	var viewport_h := _viewport_height()
	var ball_pos := ball.global_position
	var my_x := _paddle.global_position.x

	var time_to_reach := (my_x - ball_pos.x) / vel.x
	if time_to_reach <= 0.0:
		return ball_pos.y

	if time_to_reach > prediction_max_time:
		return ball_pos.y

	var half_h := ShapeUtils.half_size(ball).y
	var min_y := half_h
	var max_y := maxf(min_y + 1.0, viewport_h - half_h)
	var span := max_y - min_y

	var raw_y := ball_pos.y + vel.y * time_to_reach

	if !predict_wall_bounces:
		return clampf(raw_y, min_y, max_y)

	var bounces := 0
	if raw_y < min_y:
		bounces = int(ceil((min_y - raw_y) / span))
	else:
		bounces = int(floor((raw_y - min_y) / span))
	if bounces > max_predicted_bounces:
		return ball_pos.y

	var folded := fposmod(raw_y - min_y, span * 2.0)
	if folded > span:
		folded = span * 2.0 - folded

	return min_y + folded

func _viewport_height() -> float:
	return get_viewport().get_visible_rect().size.y
