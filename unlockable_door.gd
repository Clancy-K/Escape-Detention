# res://Scripts/Door.gd
extends AnimatableBody3D

## Emitted only on the peer that pressed the door. Wire this to your HUD.
signal locked_feedback(message: String, duration: float)

@export_group("Swing")
@export var closed_angle: float = 0.0
@export var open_angle: float = 120.0
@export var open_duration: float = 1.0

@export_group("Lock")
@export var starts_locked := false
@export_multiline var locked_message := "It's locked."
@export var locked_message_duration := 2.5

# Replicated state. Only the server ever writes these (via _set_state).
var is_open := false
var is_locked := false

var _tween: Tween


func _ready() -> void:
	rotation_degrees.y = closed_angle
	is_locked = starts_locked
	add_to_group("interactable")
	# Ask the server for the current state (late join / respawned door).
	if not multiplayer.is_server():
		_request_state.rpc_id(1)


# ------------------------------------------------------------- interaction

## Called by PlayerController.interact() on the closest target only.
func interact(_player: Node3D) -> void:
	# Local early-out: instant feedback, no round trip. The server still
	# checks in _request_toggle(), so a stale client gains nothing.
	if is_locked:
		_show_locked_message()
		return

	if multiplayer.is_server():
		server_toggle()
	else:
		_request_toggle.rpc_id(1)


# ------------------------------------------------------- client → server

## Deliberately NOT call_local: the presser must not apply its own toggle.
@rpc("any_peer", "call_remote", "reliable")
func _request_toggle() -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if is_locked:
		_show_locked_message.rpc_id(sender)
		return
	server_toggle()


@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if not multiplayer.is_server():
		return
	_set_state.rpc_id(multiplayer.get_remote_sender_id(), is_open, is_locked, false)


# ------------------------------------------------------- server → clients

## The single source of truth. "authority" = only the server may call this.
@rpc("authority", "call_local", "reliable")
func _set_state(open: bool, lock_state: bool, animate := true) -> void:
	is_open = open
	is_locked = lock_state
	if animate:
		_swing_to(open_angle if is_open else closed_angle)
	else:
		rotation_degrees.y = open_angle if is_open else closed_angle


## Server → one peer only.
@rpc("authority", "call_remote", "reliable")
func _show_locked_message() -> void:
	locked_feedback.emit(locked_message, locked_message_duration)


# --------------------------------------------------------- authoritative

## Server-only. Everything that changes the door goes through here.
func server_toggle() -> void:
	if not multiplayer.is_server():
		return
	_set_state.rpc(not is_open, is_locked)


## Call from keys, quest scripts, levers… on the server: door.lock_door(false)
func lock_door(value: bool = true) -> void:
	if not multiplayer.is_server():
		return
	_set_state.rpc(is_open, value)


# ------------------------------------------------------------------ tween

func _swing_to(target_angle: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()

	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "rotation_degrees:y", target_angle, open_duration)
