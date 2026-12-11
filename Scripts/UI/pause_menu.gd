# res://UI/pause_menu.gd
extends Control

signal resume_requested

@export var settings_scene: PackedScene # Assign res://UI/SettingsMenu.tscn in Inspector

@onready var main_panel: Control = $MainPanel
@onready var resume_button: Button = $MainPanel/VBoxContainer/Resume
@onready var settings_button: Button = $MainPanel/VBoxContainer/Settings
@onready var quit_button: Button = $MainPanel/VBoxContainer/Quit

@onready var quit_confirm_panel: Control = $QuitConfirmPanel
@onready var yes_button: Button = $QuitConfirmPanel/VBoxContainer/HBoxContainer/YesButton
@onready var no_button: Button = $QuitConfirmPanel/VBoxContainer/HBoxContainer/NoButton

var _settings_instance: Control = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	quit_confirm_panel.visible = false

	# Connect button presses
	resume_button.pressed.connect(_on_resume_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	yes_button.pressed.connect(_on_confirm_quit_yes)
	no_button.pressed.connect(_on_confirm_quit_no)

	# Sync mouse hover and visual highlight across all buttons
	for btn in [resume_button, settings_button, quit_button, yes_button, no_button]:
		_setup_button_focus_visuals(btn)

	# Automatically focus Resume whenever the pause menu becomes visible
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if visible:
		quit_confirm_panel.visible = false
		main_panel.visible = true
		if is_instance_valid(_settings_instance):
			_settings_instance.queue_free()
			_settings_instance = null
		resume_button.call_deferred("grab_focus")


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return

	# Let the active Settings sub-menu handle Cancel/Pause/Accept first if open
	if is_instance_valid(_settings_instance) and _settings_instance.visible:
		return

	if event.is_action_pressed("Cancel") or event.is_action_pressed("Pause"):
		get_viewport().set_input_as_handled()
		if quit_confirm_panel.visible:
			_on_confirm_quit_no()
		else:
			_on_resume_pressed()
		return

	if event.is_action_pressed("Accept"):
		var focused := get_viewport().gui_get_focus_owner()
		if focused is BaseButton and not focused.disabled:
			get_viewport().set_input_as_handled()
			focused.pressed.emit()


func _setup_button_focus_visuals(btn: Button) -> void:
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_entered.connect(func(): btn.grab_focus())
	btn.focus_entered.connect(func():
		btn.modulate = Color(1.25, 1.25, 1.0) # Warm highlight tint
	)
	btn.focus_exited.connect(func():
		btn.modulate = Color.WHITE
	)


func _on_resume_pressed() -> void:
	resume_requested.emit()


func _on_settings_pressed() -> void:
	if settings_scene == null:
		push_warning("PauseMenu: settings_scene is not assigned.")
		return

	main_panel.visible = false
	_settings_instance = settings_scene.instantiate() as Control
	_settings_instance.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_settings_instance)

	if _settings_instance.has_signal("closed"):
		_settings_instance.closed.connect(_on_settings_closed)


func _on_settings_closed() -> void:
	if is_instance_valid(_settings_instance):
		_settings_instance.queue_free()
		_settings_instance = null
	main_panel.visible = true
	settings_button.call_deferred("grab_focus")


func _on_quit_pressed() -> void:
	quit_confirm_panel.visible = true
	# Default focus to "No" so accidental double-taps don't quit immediately
	no_button.call_deferred("grab_focus")


func _on_confirm_quit_yes() -> void:
	get_tree().quit()


func _on_confirm_quit_no() -> void:
	quit_confirm_panel.visible = false
	quit_button.call_deferred("grab_focus")
