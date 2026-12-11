# res://Scripts/Door.gd
extends AnimatableBody3D


@export var closed_angle: float = 0.0
@export var open_angle: float = 120.0
@export var open_duration: float = 1.0

var is_open := false
var _tween: Tween

func _ready() -> void:
	rotation_degrees.y = closed_angle
	# Lets PlayerController._refresh_interaction_target() find this door.
	add_to_group("interactable")

## Called by PlayerController.interact() on the closest target only.
func interact(_player: Node3D) -> void:
	# Any peer may ask, everyone applies it, so the door looks the same
	# for all of them. call_local means the presser doesn't wait for a round trip.
	_toggle.rpc()

@rpc("any_peer", "call_local", "reliable")
func _toggle() -> void:
	toggle_door()

func toggle_door() -> void:
	is_open = not is_open
	_swing_to(open_angle if is_open else closed_angle)

func _swing_to(target_angle: float) -> void:
	# Kill any in-progress swing so rapid toggles don't fight each other
	if _tween and _tween.is_valid():
		_tween.kill()

	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "rotation_degrees:y", target_angle, open_duration)
	
