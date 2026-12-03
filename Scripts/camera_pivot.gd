extends Node3D

@export var mouse_sensitivity: float = 0.002
@export var joystick_sensitivity: float = 2.5

@onready var camera: SpringArm3D = $SpringArm3D

func _ready() -> void:
	# Lock and hide the cursor for camera look
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	# Toggle cursor capture with Escape (ui_cancel)
	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Handle mouse look (event-driven, no delta needed)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera.rotate_x(-event.relative.y * mouse_sensitivity)
		camera.rotation.x = clamp(camera.rotation.x, deg_to_rad(-89), deg_to_rad(89))

func _process(delta: float) -> void:
	# Handle right joystick look (polled every frame, multiplied by delta)
	var joy_input := Input.get_vector("Look_left", "Look_right", "Look_up", "Look_down")
	if joy_input != Vector2.ZERO:
		rotate_y(-joy_input.x * joystick_sensitivity * delta)
		camera.rotate_x(-joy_input.y * joystick_sensitivity * delta)
		camera.rotation.x = clamp(camera.rotation.x, deg_to_rad(-89), deg_to_rad(89))
