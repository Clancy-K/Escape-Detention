# res://Scenes/UI/settings_menu.gd
extends Control

signal closed

@onready var done_button: Button = $PanelContainer/Finalize/Done


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	done_button.pressed.connect(_close)

	# Wire focus visuals for all buttons inside SettingsMenu
	for node in find_children("*", "Button", true, false):
		var btn := node as Button
		btn.focus_mode = Control.FOCUS_ALL
		btn.mouse_entered.connect(func(): btn.grab_focus())
		btn.focus_entered.connect(func(): btn.modulate = Color(1.25, 1.25, 1.0))
		btn.focus_exited.connect(func(): btn.modulate = Color.WHITE)

	done_button.call_deferred("grab_focus")


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed("Cancel") or event.is_action_pressed("Pause"):
		get_viewport().set_input_as_handled()
		_close()
		return

	if event.is_action_pressed("Accept"):
		var focused := get_viewport().gui_get_focus_owner()
		if focused is BaseButton and not focused.disabled:
			get_viewport().set_input_as_handled()
			focused.pressed.emit()


func _close() -> void:
	closed.emit()
