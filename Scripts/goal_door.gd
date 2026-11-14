extends Area3D

## The exit. When every player is inside at the same time, the game ends.
## Only the host decides; the result is broadcast to all peers.

signal all_players_arrived
signal progress_changed(arrived: int, total: int)

@export var player_group := "player"

var _inside: Dictionary = {}
var _finished := false


func _ready() -> void:
	add_to_group("goal_door")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group(player_group):
		_inside[body.get_instance_id()] = body
		_evaluate()


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group(player_group):
		_inside.erase(body.get_instance_id())
		_evaluate()


func _evaluate() -> void:
	if _finished:
		return

	var total := get_tree().get_nodes_in_group(player_group).size()
	var arrived := _inside.size()
	progress_changed.emit(arrived, total)

	if total == 0 or arrived < total:
		return
	# Only the host decides, so peers can't disagree about the win.
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	_finish.rpc()


@rpc("authority", "call_local", "reliable")
func _finish() -> void:
	if _finished:
		return
	_finished = true
	all_players_arrived.emit()


## Call this to allow another round.
func reset() -> void:
	_finished = false
	_inside.clear()
