extends Node3D

signal highlight_started
signal returned_to_seat

@export var is_female := false
@export var move_speed := 1.2
@export var idle_animation := "UAL1_Standard/Sitting_Idle"
@export var sit_exit_animation := "UAL1_Standard/Sitting_Exit"
@export var sit_enter_animation := "UAL1_Standard/Sitting_Enter"
@export var stand_idle_animation := "UAL1_Standard/Idle"
## NOTE: add the animation paths you want to randomly play on confirm here.
@export var confirmed_animations: Array[String] = [
	"Hip Hop Dancing/mixamo_com", 
	"Gangnam Style/mixamo_com", 
	"Twist Dance/mixamo_com",
	"UAL1_Standard/Dance",
	"UAL2_Standard/Yes",
	"UAL2_Standard/Consume"
	]

enum State { SEATED, STANDING, MOVING_OUT, AT_WALL, RETURNING, SITTING_DOWN, CONFIRMED }

var state := State.SEATED
var _anim: AnimationPlayer
var _seat_transform: Transform3D
var _seat_rotation: Vector3
var _move_target := Vector3.ZERO
var _camera: Camera3D
var _highlight_count := 0
var _locked := false

func _ready() -> void:
	if name.to_lower().contains("female"):
		is_female = true
	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	_seat_transform = global_transform
	_seat_rotation = rotation
	_play(idle_animation)
	if _anim:
		_anim.animation_finished.connect(_on_anim_finished)

func _play(anim_name: String) -> void:
	if _anim and _anim.has_animation(anim_name):
		_anim.play(anim_name)

func is_locked() -> bool:
	return _locked

func begin_highlight(cam: Camera3D) -> void:
	if _locked or state != State.SEATED:
		return
	_camera = cam
	_highlight_count += 1
	state = State.STANDING
	if _anim and _anim.has_animation(sit_exit_animation):
		_play(sit_exit_animation)
	else:
		_turn_to_wall()

func release_highlight() -> void:
	_highlight_count = maxi(_highlight_count - 1, 0)
	if _locked or _highlight_count > 0:
		return
	if state == State.STANDING or state == State.MOVING_OUT:
		_return_to_seat()
	elif state == State.AT_WALL:
		_play(stand_idle_animation)

func confirm() -> void:
	_locked = true
	state = State.CONFIRMED
	if confirmed_animations.size() > 0:
		_play(confirmed_animations[randi() % confirmed_animations.size()])
	else:
		_play(stand_idle_animation)

func cancel() -> void:
	if _locked:
		return
	_return_to_seat()

func _return_to_seat() -> void:
	state = State.RETURNING
	_move_target = _seat_transform.origin
	var to_seat := _seat_transform.origin - global_position
	to_seat.y = 0
	if to_seat.length() > 0.01:
		rotation.y = atan2(-to_seat.x, -to_seat.z)

func _on_anim_finished(anim_name: StringName) -> void:
	if state == State.STANDING and anim_name == sit_exit_animation:
		_turn_to_wall()
	elif state == State.SITTING_DOWN and anim_name == sit_enter_animation:
		state = State.SEATED
		_play(idle_animation)
		returned_to_seat.emit()

func _turn_to_wall() -> void:
	var cam_right := _camera.global_basis.x
	cam_right.y = 0
	cam_right = cam_right.normalized()
	var dir := -cam_right if is_female else cam_right
	rotation.y = atan2(-dir.x, -dir.z)
	_move_target = global_position + dir * 1.0
	state = State.MOVING_OUT

func _turn_back() -> void:
	rotation = _seat_rotation
	_play(stand_idle_animation)
	state = State.AT_WALL
	highlight_started.emit()

func _process(delta: float) -> void:
	if state == State.MOVING_OUT:
		global_position = global_position.move_toward(_move_target, move_speed * delta)
		if global_position.distance_to(_move_target) < 0.01:
			_turn_back()
	elif state == State.RETURNING:
		global_position = global_position.move_toward(_move_target, move_speed * delta)
		if global_position.distance_to(_move_target) < 0.01:
			global_position = _seat_transform.origin
			rotation = _seat_rotation
			if _anim and _anim.has_animation(sit_enter_animation):
				_play(sit_enter_animation)
				state = State.SITTING_DOWN
			else:
				state = State.SEATED
				_play(idle_animation)
				returned_to_seat.emit()
