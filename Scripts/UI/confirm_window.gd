extends Control

signal confirmed
signal cancelled

@export var yes_button: Button
@export var no_button: Button
@export var cancel_delay := 1.0

var _open_time := 0.0

func _ready() -> void:
	hide()
	if yes_button:
		yes_button.pressed.connect(_on_yes)
	if no_button:
		no_button.pressed.connect(_on_no)

func open() -> void:
	show()
	_open_time = Time.get_ticks_msec() / 1000.0

func _on_yes() -> void:
	confirmed.emit()
	hide()

func _on_no() -> void:
	cancelled.emit()
	hide()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_try_cancel()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("Cancel"):
		_try_cancel()

func _try_cancel() -> void:
	if Time.get_ticks_msec() / 1000.0 - _open_time >= cancel_delay:
		cancelled.emit()
		hide()