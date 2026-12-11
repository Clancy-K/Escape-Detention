class_name PlayerSpawner
extends Node3D

## Spawns one player per connected peer, each with a chosen character.
## Only the host spawns; MultiplayerSpawner replicates to everyone.

@export var player_scene: PackedScene
@export var character_scenes: Array[PackedScene] = []
@export var assign_randomly := true
@export var spawn_points: Array[NodePath] = []
@export var spawner_path: NodePath

var _spawner: MultiplayerSpawner = null
var _selections: Dictionary = {}   # peer_id -> character index
@onready var available_player_scenes: Array[PackedScene] = character_scenes.duplicate()
#var available_player_scenes: Array[PackedScene]:
	#get():
		#


func _ready() -> void:
	_spawner = get_node_or_null(spawner_path) as MultiplayerSpawner
	if _spawner == null:
		_spawner = find_child("MultiplayerSpawner", true, false) as MultiplayerSpawner
	if _spawner != null:
		_spawner.spawn_function = _spawn_player


## Clients call this with their character choice; the host records it.
@rpc("any_peer", "call_remote", "reliable")
func submit_character(index: int) -> void:
	if not multiplayer.is_server():
		return
	_selections[multiplayer.get_remote_sender_id()] = index


## Host only: spawn a player for every connected peer.
func start_game() -> void:
	if not multiplayer.is_server() or _spawner == null:
		return
	var ids: Array[int] = [1]
	for id in multiplayer.get_peers():
		ids.append(id)
	ids.sort()
	for i in ids.size():
		var id := ids[i]
		var fallback := i % maxi(character_scenes.size(), 1)
		_spawner.spawn({"id": id, "character": _selections.get(id, fallback)})


func _pick_random_character_scene() -> PackedScene:
	var scene: PackedScene = available_player_scenes.pick_random()
	available_player_scenes.erase(scene)
	return scene


func _spawn_player(data: Dictionary) -> Node:
	var player := player_scene.instantiate() as PlayerController
	if player == null:
		return null

	var id: int = data.get("id", 1)
	player.name = "Player_%d" % id
	player.player_id = id
	player.set_multiplayer_authority(id)   # recursive: also sets the synchronizer

	if assign_randomly:
		player.character_scene = _pick_random_character_scene()
	else:
		var index: int = data.get("character", 0)
		if index >= 0 and index < character_scenes.size():
			player.character_scene = character_scenes[index]

	var spawn := _get_spawn_point(id)
	if spawn != null:
		player.position = spawn.position
		player.rotation = spawn.rotation
	return player


func _get_spawn_point(id: int) -> Node3D:
	if spawn_points.is_empty():
		return null
	return get_node_or_null(spawn_points[(id - 1) % spawn_points.size()]) as Node3D
