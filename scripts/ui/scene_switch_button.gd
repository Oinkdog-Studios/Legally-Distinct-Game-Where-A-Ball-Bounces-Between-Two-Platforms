extends Button

enum GameMode { UNCHANGED, TWO_PLAYER, VS_CPU }

@export_file("*.tscn") var target_scene := ""
@export var disable_while_switching := true
@export var play_click_sfx := true
@export var game_mode := GameMode.UNCHANGED

func _ready() -> void:
	pressed.connect(_on_pressed)

func _on_pressed() -> void:
	if target_scene.is_empty():
		push_warning("SceneButton '%s' has no target_scene assigned." % name)
		return

	if disable_while_switching:
		disabled = true

	if play_click_sfx:
		chiptune.set_channel("ui")
		chiptune.play_sequence([["A4", 0.25], ["A3", 0.25], ["C4", 0.25]], 120, chiptune.WaveType.SINE, 0.1, 1, 0, 1, 3)
		chiptune.set_channel("sfx")

	match game_mode:
		GameMode.TWO_PLAYER:
			GameState.vs_cpu = false
		GameMode.VS_CPU:
			GameState.vs_cpu = true

	var err := get_tree().change_scene_to_file(target_scene)
	if err != OK:
		push_error("Failed to switch scene to '%s' (error %d)." % [target_scene, err])
		if disable_while_switching:
			disabled = false
