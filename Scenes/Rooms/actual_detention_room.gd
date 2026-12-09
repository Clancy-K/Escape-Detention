extends Area3D


## Called when the node enters the scene tree for the first time.
#func _ready() -> void:
	#pass # Replace with function body.
#
#
## Called every frame. 'delta' is the elapsed time since the previous frame.
#func _process(delta: float) -> void:
	#pass
	
const ALL_PLAYERS_GROUP = "player"
const CHASEABLE_PLAYERS_GROUP = "chaseable_players"


func _on_body_entered(body: Node3D) -> void:
	var all_players = get_tree().get_nodes_in_group(ALL_PLAYERS_GROUP)
	var chaseable_players = get_tree().get_nodes_in_group(CHASEABLE_PLAYERS_GROUP)
	if body in all_players and body in chaseable_players:
		body.remove_from_group(CHASEABLE_PLAYERS_GROUP)


func _on_body_exited(body: Node3D) -> void:
	var all_players = get_tree().get_nodes_in_group(ALL_PLAYERS_GROUP)
	var chaseable_players = get_tree().get_nodes_in_group(CHASEABLE_PLAYERS_GROUP)
	if body in all_players and body not in chaseable_players:
		body.add_to_group(CHASEABLE_PLAYERS_GROUP)
