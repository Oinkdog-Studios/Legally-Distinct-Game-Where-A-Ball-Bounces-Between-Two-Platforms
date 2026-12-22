class_name PaddlePlayerInput
extends Node

var enabled := true:
	set(value):
		enabled = value
		set_process(value)

var _paddle: Paddle

func _ready() -> void:
	_paddle = get_parent() as Paddle
	if _paddle == null:
		push_warning("PaddlePlayerInput must be a child of a Paddle node.")
		set_process(false)

func _process(delta: float) -> void:
	var up_action := "paddle%d_up" % _paddle.paddle
	var down_action := "paddle%d_down" % _paddle.paddle

	if Input.is_action_pressed(down_action):
		_paddle.move(false, delta)
	if Input.is_action_pressed(up_action):
		_paddle.move(true, delta)
