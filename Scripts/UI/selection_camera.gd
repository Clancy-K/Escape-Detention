extends Camera3D

@export var follow_distance := 2.5
@export var follow_height := 1.6
@export var follow_speed := 4.0

var target: Node3D = null
var _offset := Vector3.ZERO

func set_target(t: Node3D) -> void:
	target = t
	if target:
		var forward := -target.global_basis.z
		forward.y = 0
		forward = forward.normalized()
		_offset = forward * follow_distance + Vector3.UP * follow_height
		global_position = target.global_position + _offset
		look_at(target.global_position + Vector3.UP * 1.0, Vector3.UP)

func _process(delta: float) -> void:
	if target == null:
		return
	var desired := target.global_position + _offset
	global_position = global_position.lerp(desired, follow_speed * delta)
	look_at(target.global_position + Vector3.UP * 1.0, Vector3.UP)
