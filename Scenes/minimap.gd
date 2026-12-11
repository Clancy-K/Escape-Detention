#class_name Minimap
extends SubViewport

@export var overhead_camera: Camera3D
@export var node_to_follow: Node3D


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	var local_player: Node3D = get_tree().get_first_node_in_group("local_player")
	if local_player:
		#node_to_follow = local_player
	#overhead_camera.global_position = node_to_follow.global_position
		overhead_camera.global_position.x = local_player.global_position.x
		overhead_camera.global_position.z = local_player.global_position.z
	#else:
		#print("none yet")
