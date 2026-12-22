extends Label

enum ScoreMode {
	SINGLE_PLAYER,
	TWO_PLAYER,
}

@export var mode := ScoreMode.TWO_PLAYER
@export_range(1, 2) var player := 1
@export var single_format := "%d"
@export var two_player_format := "%d - %d"

@export_group("Match End")
@export var win_format := "PLAYER %d WINS"
@export var cpu_win_text := "CPU WINS"
@export var cancel_text := "MATCH CANCELED"

func _ready() -> void:
	GameState.scores_updated.connect(_on_scores_updated)
	GameState.match_started.connect(_refresh)
	GameState.match_ended.connect(_on_match_ended)
	GameState.match_canceled.connect(_on_match_cancel)
	_refresh()

func _on_scores_updated(_p1_score: int, _p2_score: int) -> void:
	_refresh()

func _on_match_ended(_winner: int) -> void:
	_refresh()

func _on_match_cancel() -> void:
	_refresh()

func _refresh() -> void:
	if GameState.match_over and GameState.match_is_canceled:
		text = cancel_text
		return
	
	if GameState.match_over and _shows_result():
		text = _get_win_text(GameState.winner)
		return

	match mode:
		ScoreMode.TWO_PLAYER:
			text = two_player_format % [GameState.score_p1, GameState.score_p2]
		ScoreMode.SINGLE_PLAYER:
			text = single_format % GameState.get_score(player)

func _shows_result() -> bool:
	return mode == ScoreMode.TWO_PLAYER or GameState.winner == player

func _get_win_text(winner: int) -> String:
	if GameState.is_cpu(winner):
		return cpu_win_text
	return win_format % winner
