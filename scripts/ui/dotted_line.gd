extends Line2D


@export var dash_length := 18.0
@export var gap := 14.0

var _path := PackedVector2Array()

func _ready() -> void:
	_path = points
	clear_points()

	GameState.match_started.connect(show)
	GameState.match_ended.connect(_on_match_ended)
	if GameState.has_signal("match_canceled"):
		GameState.connect("match_canceled", hide)

func _on_match_ended(_winner: int) -> void:
	hide()

func _draw() -> void:
	for p in range(_path.size() - 1):
		var from := _path[p]
		var to := _path[p + 1]
		var length := from.distance_to(to)
		var dir := from.direction_to(to)

		var step := dash_length + gap
		var count := int((length + gap) / step)
		var offset := (length - (count * step - gap)) * 0.5

		for i in count:
			var start := from + dir * (offset + i * step)
			draw_line(start, start + dir * dash_length, default_color, width)
