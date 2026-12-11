<<<<<<< Updated upstream
class_name School
extends Node3D

func _is_networked() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not (peer is OfflineMultiplayerPeer)

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$PlayerSpawner.start_game()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
=======
extends Node3D

@export var goal_door: Node          # drag the instance into this slot in the Inspector

func _ready() -> void:
	assert(goal_door != null, "Assign the GoalDoor instance in the Inspector")
	goal_door.all_players_arrived.connect(GameFlow.start_credits)


# For testing creditswsd
#func _unhandled_input(event: InputEvent) -> void:
#	if event.is_action_pressed("Interact"):
#		GameFlow.start_credits()  
>>>>>>> Stashed changes
