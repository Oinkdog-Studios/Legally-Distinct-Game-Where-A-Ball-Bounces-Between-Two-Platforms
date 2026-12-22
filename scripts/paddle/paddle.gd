class_name Paddle
extends CollisionShape2D

@export_range(1, 2) var paddle := 1

## GOOD IS 600
@export var speed := 600.0
@export var ai_enabled := false
@export var use_game_settings := true
@export var ball: Ball

var ai: PaddleAI
var player_input: PaddlePlayerInput

func _ready() -> void:
	if paddle != 1 and paddle != 2:
		push_warning("Invalid paddle index %d; defaulting to paddle 1." % paddle)
		paddle = 1

	var cpu_preset := -1
	if use_game_settings:
		cpu_preset = _load_game_settings()

	_setup_controllers()
	if cpu_preset >= 0:
		ai.ai_preset = cpu_preset as PaddleAI.AIPreset
	set_ai_enabled(ai_enabled)

	print("paddle%d instantiated." % paddle)

func set_ai_enabled(value: bool) -> void:
	ai_enabled = value
	if ai != null:
		ai.enabled = value
	if player_input != null:
		player_input.enabled = !value

func move(up: bool, delta: float) -> void:
	var direction := -1.0 if up else 1.0
	var movement := speed * direction * delta

	var half_h := get_half_size().y
	var viewport_height := get_viewport_rect().size.y
	var min_y := half_h
	var max_y := viewport_height - half_h

	position.y = clampf(position.y + movement, min_y, max_y)

func get_half_size() -> Vector2:
	return ShapeUtils.half_size(self)

func _load_game_settings() -> int:
	if ai_enabled:
		return -1
	if GameState.is_cpu(paddle):
		ai_enabled = true
		return GameState.cpu_level
	return -1

func _setup_controllers() -> void:
	for child in get_children():
		if child is PaddleAI and ai == null:
			ai = child
		elif child is PaddlePlayerInput and player_input == null:
			player_input = child

	if ai == null:
		ai = PaddleAI.new()
		ai.name = "AI"
		add_child(ai)
	if player_input == null:
		player_input = PaddlePlayerInput.new()
		player_input.name = "PlayerInput"
		add_child(player_input)

	if ai.ball == null:
		ai.ball = ball
