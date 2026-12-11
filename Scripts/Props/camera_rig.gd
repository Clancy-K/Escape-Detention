extends Node3D
## Third-person rig. top_level, so it ignores the player's transform and follows
## the player's *interpolated* transform instead.

@export var target: CollisionObject3D              # player CharacterBody3D
@export var target_offset := Vector3(0.0, 1.2, 0.0)
@export var mouse_sensitivity := 0.003
@export var joystick_sensitivity := 2.5
@export var min_pitch_deg := -70.0   # camera above, looking down
@export var max_pitch_deg := 25.0    # camera below the pivot (small on purpose)
@export var arm_length := 3.0
@export var arm_radius := 0.25
@export var arm_margin := 0.2

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var _occluded := false

func _ready() -> void:
	top_level = true
	set_physics_interpolation_mode(Node.PHYSICS_INTERPOLATION_MODE_OFF)

	spring_arm.spring_length = arm_length
	spring_arm.margin = arm_margin
	spring_arm.collision_mask = 1 << 0          # world geometry only

	var sphere := SphereShape3D.new()
	sphere.radius = arm_radius
	spring_arm.shape = sphere

	if target:
		spring_arm.add_excluded_object(target.get_rid())

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = (Input.MOUSE_MODE_VISIBLE
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
				else Input.MOUSE_MODE_CAPTURED)
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_camera(-event.screen_relative.x * mouse_sensitivity,
					   -event.screen_relative.y * mouse_sensitivity)

func _process(delta: float) -> void:
	if target:
		global_position = (target.get_global_transform_interpolated().origin
				+ target_offset)

	var joy := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if joy != Vector2.ZERO:
		_rotate_camera(-joy.x * joystick_sensitivity * delta,
					   -joy.y * joystick_sensitivity * delta)

	_update_fade()

func _rotate_camera(yaw: float, pitch: float) -> void:
	rotate_y(yaw)
	spring_arm.rotation.x = clampf(spring_arm.rotation.x + pitch,
			deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))

func _update_fade() -> void:
	# The arm is compressed only when geometry sits between camera and player,
	# which is precisely when the wall shader needs to do anything.
	_occluded = spring_arm.get_hit_length() < arm_length - 0.05
	RenderingServer.global_shader_parameter_set("player_on_screen",
			1.0 if _occluded else 0.0)
	if not _occluded:
		return

	if camera.is_position_behind(global_position):
		RenderingServer.global_shader_parameter_set("player_on_screen", 0.0)
		return

	var vp := Vector2(get_viewport().get_visible_rect().size)
	RenderingServer.global_shader_parameter_set("player_uv",
			camera.unproject_position(global_position) / vp)

	var local := camera.global_transform.affine_inverse() * global_position
	RenderingServer.global_shader_parameter_set("player_view_z", -local.z)
