extends Node

const CREDITS_SCENE: PackedScene = preload("res://Scenes/UI/credits.tscn")

var celebrate_time := 2.0
var fade_time := 1.0
var input_locked := false
var _starting := false


## Call this from the level: GoalDoor.all_players_arrived.connect(GameFlow.start_credits)
func start_credits() -> void:
	if _starting:
		return
	_starting = true

	input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	
#	_play_celebration()

#	await get_tree().create_timer(celebrate_time).timeout
	await Fader.fade_to_black(fade_time)

	get_tree().change_scene_to_packed(CREDITS_SCENE)
	await get_tree().process_frame
	await get_tree().process_frame          # let the new scene lay itself out

	await Fader.fade_from_black(fade_time)

#func _play_celebration() -> void:
#	for p in get_tree().get_nodes_in_group("player"):
#		if p.has_method("play_celebration"):
#			p.play_celebration()
