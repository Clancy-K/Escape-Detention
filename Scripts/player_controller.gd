# res://Scripts/player_controller.gd
extends CharacterBody3D
<<<<<<< Updated upstream
class_name PlayerControllerBad
=======
class_name PlayerControllerNotUsed
>>>>>>> Stashed changes

## One player character. Each peer owns exactly one player (its multiplayer
## authority); remote players are driven by their MultiplayerSynchronizer.


signal interaction_target_changed(target: Node3D)
signal caught

@export var player_id := 1
@export var character_scene: PackedScene

@export_group("Movement")
@export var walk_speed := 2.0
@export var jog_speed := 4.0
@export var sprint_speed := 6.5
@export var acceleration := 14.0
@export var deceleration := 25.0
@export var turn_speed := 5.0
@export var gravity_strength := 0.0

@export_group("Animation")
@export var idle_animation: StringName = &"Idle"
@export var walk_animation: StringName = &"Walk"
@export var jog_animation: StringName = &"Jog"
@export var sprint_animation: StringName = &"Sprint"
@export var sit_animation: StringName = &"Sit"
@export var animation_blend := 0.2

@export_group("Interaction")
@export var interaction_area_path: NodePath
## Testing aid: logs everything InteractionArea overlaps each refresh.
@export var debug_interaction := false

var is_local_player := false
var seated := false
var hidden := false
var interaction_target: Node3D = null

var _character_visual: Node3D = null
var _anim_player: AnimationPlayer = null
var _current_animation: StringName = &""
var _animation_keys: Dictionary = {}
var _interaction_area: Area3D = null


func _ready() -> void:
	add_to_group("player")
	add_to_group("player_%d" % player_id)
	# No real network peer (single-player / editor run) means every player is local.
	is_local_player = not _is_networked() \
		or multiplayer.get_unique_id() == player_id

	_interaction_area = get_node_or_null(interaction_area_path) as Area3D
	if _interaction_area == null:
		_interaction_area = find_child("InteractionArea", true, false) as Area3D

	if character_scene != null:
		set_character(character_scene)
	else:
		_spawn_character()
	_set_animation(idle_animation)


## Swap in one of the teen character scenes (called by the spawner).
func set_character(scene: PackedScene) -> void:
	if scene == null:
		return
	if _character_visual != null:
		remove_child(_character_visual)
		_character_visual.queue_free()
	_character_visual = scene.instantiate() as Node3D
	add_child(_character_visual)

	# The character GLBs have inconsistent origins: the male models' feet sit
	# ~0.19 m above the origin, the female ones sit on it. Drop the visual so
	# the lowest mesh point lands on y = 0.
#	var bounds := _visual_bounds(_character_visual)
#	if bounds.size != Vector3.ZERO:
#		_character_visual.position.y -= bounds.position.y

	_anim_player = _character_visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_animation_keys.clear()
	_current_animation = &""
	_set_animation(idle_animation)


## Picks a random teen character when no explicit scene was assigned.
func _spawn_character() -> void:
	if _character_visual != null and is_instance_valid(_character_visual):
		return
	var packed: PackedScene
	if _is_networked():
		# Deterministic: every peer resolves the same model from the same name.
		packed = CharacterPicker.pick(str(name).hash())
	else:
		# Self-contained: the picker derives its own per-run seed.
		packed = CharacterPicker.pick_random()
	if packed == null:
		_anim_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
		return
	set_character(packed)
	print("%s uses %s" % [name, packed.resource_path.get_file()])


## True only when a real network peer is active. Godot 4 always has *a* peer
## (OfflineMultiplayerPeer when running solo), so "has a peer" is not enough.
func _is_networked() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not (peer is OfflineMultiplayerPeer)


func _visual_bounds(node: Node) -> AABB:
	var boxes: Array[AABB] = []
	_collect_bounds(node, Transform3D.IDENTITY, boxes)
	if boxes.is_empty():
		return AABB()
	var bounds := boxes[0]
	for box in boxes:
		bounds = bounds.merge(box)
	return bounds


func _collect_bounds(node: Node, parent: Transform3D, out: Array[AABB]) -> void:
	#var transform := parent
	if node is Node3D:
		transform = parent * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			out.append(transform * mesh_instance.mesh.get_aabb())
	for child in node.get_children():
		_collect_bounds(child, transform, out)


func _physics_process(delta: float) -> void:
	if not is_local_player:
		return  # remote players are driven by their synchronizer

	if not is_on_floor():
		velocity.y -= gravity_strength * delta

	if seated:
		velocity = Vector3.ZERO
		move_and_slide()
		_refresh_interaction_target()
		return

	var input_dir := Input.get_vector(
		_action("Move_right"), _action("Move_left"),
		_action("Move_back"), _action("Move_forward"))
	var direction := _camera_relative(input_dir)

	var target_speed := jog_speed
	var move_animation := jog_animation
	if Input.is_action_pressed(_action("Run")):
		target_speed = sprint_speed
		move_animation = sprint_animation
	else: 
		_action("Walk")
		target_speed = walk_speed
		move_animation = walk_animation

	if direction.length_squared() > 0.0:
		var target_velocity := -direction * target_speed
		velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
		velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)
		var target_yaw := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(turn_speed * delta, 1.0))
		_set_animation(move_animation)
	else:
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)
		_set_animation(idle_animation)

	move_and_slide()
	_refresh_interaction_target()


func _unhandled_input(event: InputEvent) -> void:
	if not is_local_player:
		return
	if event.is_action_pressed(_action("Interact")):
		interact()


func interact() -> void:
	if seated:
		stand_up()
		return
	if interaction_target != null and interaction_target.has_method("interact"):
		interaction_target.interact(self)


func sit(seat: Node3D) -> void:
	if seat == null or seated:
		return
	seated = true
	velocity = Vector3.ZERO
	global_position = seat.global_position
	global_rotation = Vector3(0.0, seat.global_rotation.y, 0.0)
	_set_interaction_target(null)
	_set_animation(sit_animation)


func stand_up() -> void:
	if not seated:
		return
	seated = false
	_set_animation(idle_animation)


## Hiding spots call this. `hidden` is in the synchronizer, so the host's
## teachers see it for remote players too.
func set_hidden(value: bool) -> void:
	hidden = value
	if hidden:
		velocity = Vector3.ZERO


func on_caught() -> void:
	caught.emit()


func _camera_relative(input_dir: Vector2) -> Vector3:
	var flat := Vector3(input_dir.x, 0.0, input_dir.y)
	if flat == Vector3.ZERO:
		return Vector3.ZERO
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return flat.normalized()
	return flat.normalized().rotated(Vector3.UP, cam.global_rotation.y)

func _refresh_interaction_target() -> void:
	if _interaction_area == null:
		return
	if seated:
		_set_interaction_target(null)
		return

	var candidates: Array = []
	candidates.append_array(_interaction_area.get_overlapping_areas())
	candidates.append_array(_interaction_area.get_overlapping_bodies())

	if debug_interaction:
		print("%s: %d overlap(s)" % [name, candidates.size()])
		for node in candidates:
			print("   %s (%s) -> interactable root: %s" % [
				node.name, node.get_class(), _resolve_interactable(node)])

	var closest: Node3D = null
	var closest_distance := INF
	for node in candidates:
		# Doors keep their script on a pivot root with the detected
		# Area3D/body as a child, so walk up to the interactable root.
		var candidate := _resolve_interactable(node)
		if candidate == null:
			continue
		if candidate.has_method("can_interact") and not candidate.can_interact(self):
			continue
		var distance := global_position.distance_squared_to(candidate.global_position)
		if distance < closest_distance:
			closest_distance = distance
			closest = candidate
	_set_interaction_target(closest)

## Nearest ancestor (or the node itself) in the "interactable" group.
func _resolve_interactable(node: Node) -> Node3D:
	var current := node
	while current != null:
		if current.is_in_group("interactable"):
			return current as Node3D
		current = current.get_parent()
	return null

func _set_interaction_target(target: Node3D) -> void:
	if target == interaction_target:
		return
	interaction_target = target
	interaction_target_changed.emit(target)


func _set_animation(animation: StringName) -> void:
	if _anim_player == null or animation.is_empty() or animation == _current_animation:
		return
	var key := _resolve_animation_key(animation)
	if key.is_empty():
		return
	_current_animation = animation
	_anim_player.play(key, animation_blend)


func _resolve_animation_key(animation: StringName) -> StringName:
	if _animation_keys.has(animation):
		return _animation_keys[animation]

	var key := &""
	if _anim_player != null:
		if _anim_player.has_animation(animation):
			key = animation
		else:
			for library_key in _anim_player.get_animation_library_list():
				var library := _anim_player.get_animation_library(library_key)
				if library != null and library.has_animation(animation):
					key = StringName("%s/%s" % [library_key, animation]) if library_key != &"" else animation
					break

	_animation_keys[animation] = key
	return key


## "P2_Move_left" for player 2 when that action exists, else "Move_left".
func _action(base: StringName) -> StringName:
	var scoped := StringName("P%d_%s" % [player_id, base])
	return scoped if InputMap.has_action(scoped) else base
