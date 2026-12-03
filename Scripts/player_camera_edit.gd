extends Camera3D

## Follows a target's position only, never its rotation.
## Requires "Top Level" enabled (also forced in _ready as a safety net).

@export var target_path: NodePath = ^".."      # defaults to the parent (the Player)
@export var offset := Vector3(0.0, 9.0, 0.0)   # height above the target
@export var follow_smoothing := 0.0            # 0 = snap instantly, higher = smoother
@export var radius := 3.0                 # distance from the look target
@export var height := 3.0                 # vertical offset above the look target

var _target: Node3D

func _ready() -> void:
	make_current()
	top_level = true
	_target = get_node_or_null(target_path) as Node3D
	if _target:
		global_position = _target.global_position + offset
	#_update_camera()

"""func _update_camera():
	position = look_target + Vector3(
		radius,
		height,
		0.0
	)
	look_at(look_target, Vector3.UP)"""


func _process(delta: float) -> void:
	#_update_camera()
	if _target == null:
		return
	var desired := _target.global_position + offset
	if follow_smoothing > 0.0:
		global_position = global_position.lerp(desired, 1.0 - exp(-follow_smoothing * delta))
	else:
		global_position = desired
