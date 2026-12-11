# res://Scripts/player_controller.gd
extends CharacterBody3D
class_name PlayerController

## One player character. Each peer owns exactly one player (its multiplayer
## authority); remote players are driven by their MultiplayerSynchronizer.

signal interaction_target_changed(target: Node3D)
signal caught
signal pause_toggled(is_paused: bool)

@export var player_id := 1:
	set(value):
		player_id = value
		if is_inside_tree():
			_refresh_local_authority()
@export var character_scene: PackedScene
@export var pause_menu_scene: PackedScene # Assign res://UI/PauseMenu.tscn in Inspector
@export var caught_cooldown_time := 5.0

@export_group("Camera")
@export var camera_target_offset := Vector3(0.0, 1.2, 0.0)
@export var camera_distance := 1.5
@export var mouse_sensitivity := 0.003
@export var joystick_sensitivity := 2.5
@export var min_pitch_deg := -65.0
@export var max_pitch_deg := 75.0

@export_group("Movement")
@export var walk_speed := 2.0
@export var jog_speed := 4.0
@export var sprint_speed := 6.5
@export var acceleration := 14.0
@export var deceleration := 25.0
@export var turn_speed := 8.0
## Multiplies acceleration during sharp turns to prevent sprint sliding
@export var turn_traction_multiplier := 3.0
## Max seconds between two "Run" presses to trigger Sprint
@export var double_tap_window := 0.28
@export var gravity_strength := 9.8

@export_group("Animation")
@export var idle_animation: StringName = &"Idle"
@export var walk_animation: StringName = &"Walk"
@export var jog_animation: StringName = &"Jog_Fwd"
@export var sprint_animation: StringName = &"Sprint"
@export var sit_animation: StringName = &"Sit"
@export var animation_blend := 0.2

@export_group("Interaction")
@export var interaction_area_path: NodePath
## Testing aid: logs everything InteractionArea overlaps each refresh.
@export var debug_interaction := false

var is_local_player := false
var is_paused := false
var seated := false
var hidden := false
var interaction_target: Node3D = null


var _character_visual: Node3D = null
var _anim_player: AnimationPlayer = null

# The setter is unnecessary, as _set_animation is only called when
# receiving a new state anyways. Plus, now there's no infinite recursion
# loop.
var _current_animation: StringName = &""
			
var _animation_keys: Dictionary = {}
var _interaction_area: Area3D = null

# Sprint double-tap state
var _run_tap_timer := 0.0
var _is_sprinting := false

# Pause menu instance (local player only)
var _pause_menu: Control = null

# Camera rig references (active only for local player)
var _camera_rig: Node3D = null
var _spring_arm: SpringArm3D = null
var _camera: Camera3D = null
var _hidden_objects: Array[GeometryInstance3D] = []
var _pulsing_shader: ShaderMaterial = preload("res://Assets/Materials/pulsing_3d_character.tres")

@onready var sfx_animations: AnimationPlayer = $SFXAnimations

const SFX_ANIM_RESET = &"RESET"
const SFX_ANIM_WALK = &"Walk"
const SFX_ANIM_JOG = &"Jog"
const SFX_ANIM_SPRINT = &"Sprint"


var is_frozen := false:
	set(val):
		is_frozen = val
		if val == true:
			get_tree().create_timer(caught_cooldown_time).timeout.connect(func(): is_frozen = false)
			_walk_through_meshes(self, _attach_material_overlay)
			#_pulsing_shader.set_shader_parameter("pulse_strength", 1.0)
			_set_animation.rpc(idle_animation)
		else:
			#_pulsing_shader.set_shader_parameter("pulse_strength", 0.0)
			_walk_through_meshes(self, _detach_material_overlay)


func _ready() -> void:
	add_to_group("player")
	add_to_group("chaseable_players")
	add_to_group("player_%d" % player_id)
	# Ensure this node still receives Pause input when SceneTree is paused in solo mode
	process_mode = Node.PROCESS_MODE_ALWAYS

	is_local_player = not _is_networked() \
		or multiplayer.get_unique_id() == player_id

	_interaction_area = get_node_or_null(interaction_area_path) as Area3D
	if _interaction_area == null:
		_interaction_area = find_child("InteractionArea", true, false) as Area3D

	if character_scene != null:
		set_character(character_scene)
	else:
		_spawn_character()
	_set_animation.rpc(idle_animation)
	
	if is_local_player:
		_setup_camera_rig()
		_setup_pause_menu()
		add_to_group("local_player")
	
	_refresh_local_authority()
	
	caught.connect(_on_caught)
	

func _walk_through_meshes(node: Node, do_what: Callable) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			do_what.call(c)
		_walk_through_meshes(c, do_what)


func _attach_material_overlay(mi: MeshInstance3D) -> void:
	if mi.material_overlay is not ShaderMaterial or mi.material_overlay != _pulsing_shader:
		mi.material_overlay = _pulsing_shader


func _detach_material_overlay(mi: MeshInstance3D) -> void:
	if mi.material_overlay is ShaderMaterial and mi.material_overlay == _pulsing_shader:
		mi.material_overlay = null
	


func _refresh_local_authority() -> void:
	var was_local := is_local_player
	if not _is_networked():
		is_local_player = true
	else:
		# Works whether your lobby sets player_id OR set_multiplayer_authority()
		var auth_id := get_multiplayer_authority()
		is_local_player = (multiplayer.get_unique_id() == auth_id) or (player_id != 1 and multiplayer.get_unique_id() == player_id)

func _setup_camera_rig() -> void:
	_camera_rig = get_node_or_null("CameraRig") as Node3D
	if _camera_rig == null:
		_camera_rig = Node3D.new()
		_camera_rig.name = "CameraRig"
		add_child(_camera_rig)

		_spring_arm = SpringArm3D.new()
		_spring_arm.name = "SpringArm3D"
		_camera_rig.add_child(_spring_arm)

		_camera = Camera3D.new()
		_camera.name = "Camera3D"
		_spring_arm.add_child(_camera)
	else:
		_spring_arm = _camera_rig.get_node("SpringArm3D") as SpringArm3D
		_camera = _spring_arm.get_node("Camera3D") as Camera3D

	_camera_rig.top_level = true
	_camera_rig.global_position = global_position + camera_target_offset
	_camera_rig.rotation.y = rotation.y

	_spring_arm.spring_length = camera_distance
	_spring_arm.collision_mask = 0
	_camera.current = true

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _setup_pause_menu() -> void:
	if pause_menu_scene == null:
		return
	var canvas := CanvasLayer.new()
	canvas.name = "PauseCanvas"
	canvas.layer = 100
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(canvas)

	_pause_menu = pause_menu_scene.instantiate() as Control
	_pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_menu.visible = false
	canvas.add_child(_pause_menu)

	if _pause_menu.has_signal("resume_requested"):
		_pause_menu.resume_requested.connect(func(): set_paused(false))


func set_paused(paused: bool) -> void:
	if not is_local_player or is_paused == paused:
		return
	is_paused = paused

	if _pause_menu != null:
		_pause_menu.visible = is_paused

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_paused else Input.MOUSE_MODE_CAPTURED

	# Freeze the entire game tree and character animations ONLY in solo play
	if not _is_networked():
		get_tree().paused = is_paused
		if _anim_player != null:
			if is_paused:
				_anim_player.pause()
			else:
				_anim_player.play()

	pause_toggled.emit(is_paused)


## Swap in one of the teen character scenes (called by the spawner).
func set_character(scene: PackedScene) -> void:
	if scene == null:
		return
	if _character_visual != null:
		remove_child(_character_visual)
		_character_visual.queue_free()
	_character_visual = scene.instantiate() as Node3D
	# Keep the character mesh and its AnimationPlayer pausable when SceneTree pauses
	_character_visual.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_character_visual)

	_anim_player = _character_visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_animation_keys.clear()
	_set_animation.rpc(&"")


func _spawn_character() -> void:
	if _character_visual != null and is_instance_valid(_character_visual):
		return
	var packed: PackedScene
	if _is_networked():
		packed = CharacterPicker.pick(str(name).hash())
	else:
		packed = CharacterPicker.pick_random()
	if packed == null:
		_anim_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
		return
	set_character(packed)
	print("%s uses %s" % [name, packed.resource_path.get_file()])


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
	var transform := parent
	if node is Node3D:
		transform = parent * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			out.append(transform * mesh_instance.mesh.get_aabb())
	for child in node.get_children():
		_collect_bounds(child, transform, out)


func _process(delta: float) -> void:
	if not is_local_player or _camera_rig == null:
		return
	
	_camera_rig.global_position = global_position + camera_target_offset

	if is_paused:
		return

	if _run_tap_timer > 0.0:
		_run_tap_timer -= delta

	var joy_look := Input.get_vector(
		_action("look_left"), _action("look_right"),
		_action("look_up"), _action("look_down"))
	if joy_look != Vector2.ZERO:
		_rotate_camera(-joy_look.x * joystick_sensitivity * delta, -joy_look.y * joystick_sensitivity * delta)


func _physics_process(delta: float) -> void:
	if GameFlow.input_locked:
		return                          # freeze input without disabling the node
	if not is_local_player:
		return

	# In solo mode, stop physics and animation updates completely while paused
	if is_paused and not _is_networked():
		return
		
	# Update global shader uniforms for the wall cutout window
	RenderingServer.global_shader_parameter_set("player_world_pos", global_position + camera_target_offset)
	RenderingServer.global_shader_parameter_set("cutout_radius", 0.15)
	RenderingServer.global_shader_parameter_set("cutout_softness", 0.06)

	if not is_on_floor():
		velocity.y -= gravity_strength * delta

	# In multiplayer mode, the paused player decelerates to a stop and cannot act,
	# while gravity, idle animation, and network sync continue normally
	if is_paused or seated or is_frozen:
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)
		move_and_slide()
		if not is_paused:
			_refresh_interaction_target()
		else:
			_set_animation.rpc(idle_animation)
		return

	var input_dir := Input.get_vector(
		_action("Move_left"), _action("Move_right"),
		_action("Move_forward"), _action("Move_back"))
	var direction := _camera_relative(input_dir)

	# Walk is default; holding Run jogs; double-tapping and holding Run sprints
	var target_speed := walk_speed
	var move_animation := walk_animation
	if Input.is_action_pressed(_action("Run")):
		if _is_sprinting:
			target_speed = sprint_speed
			move_animation = sprint_animation
		else:
			target_speed = jog_speed
			move_animation = jog_animation
	else:
		_is_sprinting = false

	if direction.length_squared() > 0.0:
		var target_velocity := direction * target_speed

		# Boost traction when changing directions so sprinting doesn't slide
		var effective_accel := acceleration
		var flat_vel := Vector3(velocity.x, 0.0, velocity.z)
		if flat_vel.length_squared() > 0.05:
			var alignment := flat_vel.normalized().dot(direction)
			if alignment < 0.7:
				effective_accel *= turn_traction_multiplier

		velocity.x = move_toward(velocity.x, target_velocity.x, effective_accel * delta)
		velocity.z = move_toward(velocity.z, target_velocity.z, effective_accel * delta)

		var effective_turn := turn_speed * (1.4 if _is_sprinting else 1.0)
		var target_yaw := atan2(direction.x, direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(effective_turn * delta, 1.0))
		_set_animation.rpc(move_animation)
	else:
		_is_sprinting = false
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)
		_set_animation.rpc(idle_animation)

	move_and_slide()
	_refresh_interaction_target()


func _unhandled_input(event: InputEvent) -> void:
	if not is_local_player:
		return
		
	if event.is_action_pressed(_action("Pause")):
		if not is_paused:
			set_paused(true)
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed(_action("Pause")):
		set_paused(not is_paused)
		get_viewport().set_input_as_handled()
		return

	if is_paused:
		return

	# Double-tap detection for Run -> Sprint
	if event.is_action_pressed(_action("Run")):
		if _run_tap_timer > 0.0:
			_is_sprinting = true
			_run_tap_timer = 0.0
		else:
			_run_tap_timer = double_tap_window
	elif event.is_action_released(_action("Run")):
		_is_sprinting = false

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_camera(-event.relative.x * mouse_sensitivity, -event.relative.y * mouse_sensitivity)

	if event.is_action_pressed(_action("Interact")):
		interact()


func _rotate_camera(yaw: float, pitch: float) -> void:
	if _camera_rig == null or _spring_arm == null:
		return
	_camera_rig.rotate_y(yaw)
	_spring_arm.rotate_x(pitch)
	_spring_arm.rotation.x = clamp(
		_spring_arm.rotation.x,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)


func _update_camera_obstructions() -> void:
	for obj in _hidden_objects:
		if is_instance_valid(obj):
			obj.visible = true
	_hidden_objects.clear()

	if _camera_rig == null or _camera == null:
		return

	var space_state := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(_camera_rig.global_position, _camera.global_position)
	query.exclude = [get_rid()]

	while true:
		var result := space_state.intersect_ray(query)
		if result.is_empty():
			break

		var collider = result.collider
		var excluded := query.exclude
		excluded.append(result.rid)
		query.exclude = excluded

		if collider is GeometryInstance3D:
			if collider.visible:
				collider.visible = false
				_hidden_objects.append(collider)
		else:
			for child in collider.find_children("*", "GeometryInstance3D", true, false):
				if child.visible:
					child.visible = false
					_hidden_objects.append(child)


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
	_set_animation.rpc(sit_animation)


func stand_up() -> void:
	if not seated:
		return
	seated = false
	_set_animation.rpc(idle_animation)


## Hiding spots call this. `hidden` is in the synchronizer, so the host's
## teachers see it for remote players too.
func set_hidden(value: bool) -> void:
	hidden = value
	if hidden:
		velocity = Vector3.ZERO


func _on_caught() -> void:
	is_frozen = true




func _camera_relative(input_dir: Vector2) -> Vector3:
	if input_dir == Vector2.ZERO:
		return Vector3.ZERO
	var basis := _camera_rig.global_transform.basis if _camera_rig != null else get_viewport().get_camera_3d().global_transform.basis
	var forward := basis.z
	var right := basis.x
	forward.y = 0.0
	right.y = 0.0
	return (forward.normalized() * input_dir.y + right.normalized() * input_dir.x).normalized()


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


#@export var idle_animation: StringName = &"Idle"
#@export var walk_animation: StringName = &"Walk"
#@export var jog_animation: StringName = &"Jog_Fwd"
#@export var sprint_animation: StringName = &"Sprint"
#@export var sit_animation: StringName = &"Sit"

#const SFX_ANIM_RESET = &"RESET"
#const SFX_ANIM_WALK = &"Walk"
#const SFX_ANIM_JOG = &"Jog"
#const SFX_ANIM_SPRINT = &"Sprint"

func _set_walking_sfx(reference_animation: StringName) -> void:
	match reference_animation:
		idle_animation, sit_animation:
			sfx_animations.play(SFX_ANIM_RESET)
		walk_animation:
			sfx_animations.play(SFX_ANIM_WALK)
		jog_animation:
			sfx_animations.play(SFX_ANIM_JOG)
		sprint_animation:
			sfx_animations.play(SFX_ANIM_SPRINT)

@rpc("any_peer", "call_local", "unreliable")
func _set_animation(animation: StringName) -> void:
	if _anim_player == null or animation.is_empty() or animation == _current_animation:
		return
	var key := _resolve_animation_key(animation)
	if key.is_empty():
		return
	_current_animation = animation
	_anim_player.play(key, animation_blend)
	_set_walking_sfx(animation)
	
	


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


func _action(base: StringName) -> StringName:
	var scoped := StringName("P%d_%s" % [player_id, base])
	return scoped if InputMap.has_action(scoped) else base
