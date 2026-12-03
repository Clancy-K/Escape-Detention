extends Node3D

const CHARACTER_SELECT_SCENE := "res://UI/character_select.tscn"

@onready var _single_player: Button = $MenuLayer/Menu/VBoxContainer/SinglePlayer
@onready var _host: Button = $MenuLayer/Menu/VBoxContainer/Host
@onready var _join: Button = $MenuLayer/Menu/VBoxContainer/Join
@onready var _settings: Button = $MenuLayer/Menu/VBoxContainer/Settings
@onready var _exit: Button = $MenuLayer/Menu/VBoxContainer/Exit

func _ready() -> void:
	_single_player.pressed.connect(_on_single_player)
	_host.pressed.connect(_on_host)
	_join.pressed.connect(_on_join)
	_settings.pressed.connect(_on_settings)
	_exit.pressed.connect(_on_exit)

func _on_single_player() -> void:
	# No lobby: straight to character select.
	GameState.is_host = false
	get_tree().change_scene_to_file(CHARACTER_SELECT_SCENE)

func _on_host() -> void:
	# TODO (Stage 2): open the lobby scene and start an ENet server.
	print("Host: lobby not implemented yet")

func _on_join() -> void:
	# TODO (Stage 2): open the lobby scene and connect to a host.
	print("Join: lobby not implemented yet")

func _on_settings() -> void:
	# TODO: open the settings menu.
	print("Settings: not implemented yet")

func _on_exit() -> void:
	get_tree().quit()
