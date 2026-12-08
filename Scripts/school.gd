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
