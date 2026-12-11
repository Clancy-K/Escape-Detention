# res://Scripts/UI/menu_camera.gd
extends Camera3D

@export var radius := 3.0                 # distance from the look target
@export var height := 3.0                 # vertical offset above the look target
@export var look_target := Vector3.ZERO   # what the camera stares at
@export var swing_angle := 0.0           # total degrees between the two endpoints
@export var swing_time := 15.0             # seconds for one full back-and-forth cycle

var _time := 0.0

func _ready():
	make_current()
	_update_camera()

func _process(delta):
	_time += delta
	_update_camera()

func _update_camera():
	# sin() eases in/out at -1 and +1, giving a soft reversal at each endpoint
	var amount := sin(_time / swing_time * TAU)   # oscillates between -1 and 1
	var angle := deg_to_rad(swing_angle) * 0.5 * amount

	position = look_target + Vector3(
		-sin(angle) * radius,
		height,
		cos(angle) * radius
	)
	look_at(look_target, Vector3.UP)
