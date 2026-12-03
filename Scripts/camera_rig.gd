extends Node3D

@export var target: Node3D # Assign your Player node in the Inspector
@export var target_offset: Vector3 = Vector3(0.0, 1.2, 0.0) # Aim at chest/shoulders
@export var mouse_sensitivity: float = 0.003
@export var joystick_sensitivity: float = 2.5
@export var min_pitch_deg: float = -65.0 # Prevents camera going under the floor
@export var max_pitch_deg: float = 75.0  # Prevents flipping over the head

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var _hidden_objects: Array[GeometryInstance3D] = []

func _ready() -> void:
	top_level = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	spring_arm.spring_length = 1.5
	spring_arm.collision_mask = 0 # Disable spring push-in so we can hide walls instead

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_camera(-event.relative.x * mouse_sensitivity, -event.relative.y * mouse_sensitivity)

func _process(delta: float) -> void:
	if target:
		global_position = target.global_position + target_offset

	var joy_input := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if joy_input != Vector2.ZERO:
		_rotate_camera(-joy_input.x * joystick_sensitivity * delta, -joy_input.y * joystick_sensitivity * delta)

func _physics_process(_delta: float) -> void:
	_update_obstructions()

func _rotate_camera(yaw: float, pitch: float) -> void:
	rotate_y(yaw)
	spring_arm.rotate_x(pitch)
	spring_arm.rotation.x = clamp(
		spring_arm.rotation.x,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)

func _update_obstructions() -> void:
	# Restore any previously hidden objects first
	for obj in _hidden_objects:
		if is_instance_valid(obj):
			obj.visible = true
	_hidden_objects.clear()

	if not target:
		return

	# Cast a ray from the character's center to the camera
	var space_state := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(global_position, camera.global_position)
	query.exclude = [target.get_rid()] # Ignore the player

	# Loop to catch multiple overlapping walls/objects along the line of sight
	while true:
		var result := space_state.intersect_ray(query)
		if result.is_empty():
			break

		var collider = result.collider
		# Exclude this collider on the next iteration of the loop
		var excluded := query.exclude
		excluded.append(result.rid)
		query.exclude = excluded

		# Find any visual GeometryInstance3D (MeshInstance3D, CSG, etc.) on the hit object
		if collider is GeometryInstance3D:
			collider.visible = false
			_hidden_objects.append(collider)
		else:
			for child in collider.find_children("*", "GeometryInstance3D", true, false):
				if child.visible:
					child.visible = false
					_hidden_objects.append(child)
