extends Node

signal match_started
signal score_changed(player: int, new_score: int)
signal scores_updated(p1_score: int, p2_score: int)
signal match_ended(winner: int)

signal match_canceled()

var vs_cpu := false
var cpu_paddle := 2
var cpu_level := 0
var settings_chosen := false

var winning_score := 7
var home_scene := ""
var slowdown_duration := 1.5
var return_delay := 4.0


var score_p1 := 0
var score_p2 := 0
var match_over := false
var winner := 0

var match_is_canceled := false

var _match_over_ms := 0
var _leaving := false

func _process(_delta: float) -> void:
	if !match_over or _leaving:
		return

	var elapsed := (Time.get_ticks_msec() - _match_over_ms) / 1000.0

	var t := clampf(elapsed / maxf(slowdown_duration, 0.001), 0.0, 1.0)
	Engine.time_scale = pow(1.0 - t, 2.0)

	if elapsed >= return_delay:
		_go_home()

func choose_mode(cpu: bool) -> void:
	vs_cpu = cpu
	settings_chosen = true

func is_cpu(paddle_index: int) -> bool:
	return vs_cpu and paddle_index == cpu_paddle

func start_match() -> void:
	match_over = false
	winner = 0
	_leaving = false
	Engine.time_scale = 1.0
	score_p1 = 0
	score_p2 = 0
	scores_updated.emit(score_p1, score_p2)
	match_started.emit()

func cancel_match() -> void:
	if (match_over):
		return
	match_over = true
	match_is_canceled = true
	_match_over_ms = Time.get_ticks_msec()
	match_canceled.emit()

func get_score(player: int) -> int:
	match player:
		1:
			return score_p1
		2:
			return score_p2
	return 0

func add_point(player: int, amount := 1) -> void:
	set_score(player, get_score(player) + amount)

func set_score(player: int, value: int) -> void:
	if match_over or (player != 1 and player != 2):
		return

	value = maxi(0, value)
	if player == 1:
		score_p1 = value
	else:
		score_p2 = value

	score_changed.emit(player, value)
	scores_updated.emit(score_p1, score_p2)

	if winning_score > 0 and value >= winning_score:
		end_match(player)

func end_match(winning_player: int) -> void:
	if match_over:
		return
	match_over = true
	winner = winning_player
	_match_over_ms = Time.get_ticks_msec()
	match_ended.emit(winner)

func _go_home() -> void:
	_leaving = true
	Engine.time_scale = 1.0

	var path := home_scene
	if path.is_empty():
		path = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if path.begins_with("uid://"):
		path = ResourceUID.get_id_path(ResourceUID.text_to_id(path))
	if path.is_empty():
		push_error("GameState: no home_scene set and the project has no main scene.")
		return

	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("Failed to switch scene to '%s' (error %d)." % [path, err])
