class_name School
extends Node3D

@export var goal_door: Node

func _ready() -> void:
	$PlayerSpawner.start_game()
	if goal_door != null:
		goal_door.all_players_arrived.connect(GameFlow.start_credits)
