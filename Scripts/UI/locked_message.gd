# res://Scripts/LockedMessage.gd
extends CanvasLayer

@onready var _panel: PanelContainer = $Panel
@onready var _label: Label = $Panel/Margin/Label
@onready var _timer: Timer = $Timer


func _ready() -> void:
	_panel.visible = false
	_timer.timeout.connect(func() -> void: _panel.visible = false)


func show_message(text: String, duration := 2.5) -> void:
	_label.text = text
	_panel.visible = true
	_timer.start(duration)
