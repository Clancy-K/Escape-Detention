class_name MenuLayer
extends CanvasLayer


class SyncedPlayerList:
	var _item_list: ItemList
	var _players: Dictionary[int, Dictionary] = {}
	
	func _init(sync_with: ItemList):
		self._item_list = sync_with
	## Add or update this player from the UI peer list
	func add_or_update(id: int, info: Dictionary):
		_players[id] = info
		_sync()
	## Remove this player from the UI peer list
	func erase(id: int):
		_players.erase(id)
		_sync()
	func clear():
		_players.clear()
		_sync()
	func size() -> int:
		return _players.size()
	func _sync():
		_item_list.clear()
		for info in _players.values():
			var username = info.get("username")
			_item_list.add_item(username)


const GAME_SCENE_PATH := "res://Scenes/school.tscn"
const MAX_CLIENTS := 2
const DEFAULT_SERVER_IP := "127.0.0.1"
const PORT := 9218
const SERVER_ID := 1


@onready var main_menu: Control = $MainMenu
@onready var button_start_game: Button = $MainMenu/VBoxContainer/StartSinglePlayer
@onready var button_open_join_menu: Button = $MainMenu/VBoxContainer/JoinGame
@onready var button_open_host_menu: Button = $MainMenu/VBoxContainer/HostGame

@onready var join_menu: Control = $JoinMenu
@onready var lineedit_host_ip: LineEdit = $JoinMenu/VBoxContainer/LineEditHostIP
@onready var lineedit_guest_username: LineEdit = $JoinMenu/VBoxContainer/GuestUsername
@onready var button_join_game: Button = $JoinMenu/VBoxContainer/Join

@onready var host_menu: Control = $HostMenu
@onready var button_start_hosting: Button = $HostMenu/VBoxContainer/StartHosting
@onready var lineedit_host_username: LineEdit = $HostMenu/VBoxContainer/HostUsername

@onready var settings_menu: Control = $SettingsMenu
@onready var button_settings_done: Button = $SettingsMenu/PanelContainer/Finalize/Done

@onready var multiplayer_info: VBoxContainer = $MultiplayerInfo
@onready var itemlist_peers: ItemList = $MultiplayerInfo/PeerList



signal player_connected(peer_id, player_info)
signal player_disconnected(peer_id)
signal server_disconnected



var my_username: String:
	get():
		if is_hosting:
			return "%s (host)" % lineedit_host_username.text
		else:
			return lineedit_guest_username.text

var host_username: String = ''


# Player info for every player
# key: peer_id; value: player info
var players: SyncedPlayerList

# Local player info. Set dynamically based on the GUI input fields.
var local_player_info: Dictionary:
	get():
		return { "username": my_username }

var players_loaded := 0


var _is_hosting := false
var is_hosting: bool:
	get():
		return _is_hosting
	set(val):
		_is_hosting = val
		if _is_hosting:
			button_start_hosting.text = "Stop hosting"
			button_start_game.text = "Start Multiplayer"
			multiplayer_info.show()
		else:
			button_start_hosting.text = "Start hosting"
			button_start_game.text = "Start Singleplayer"
			multiplayer_info.hide()

var _is_guest := false
var is_guest: bool:
	get():
		return _is_guest
	set(val):
		_is_guest = val
		if _is_guest:
			button_join_game.text = "Leave game"
			button_start_game.text = "Start Multiplayer"
			multiplayer_info.show()
		else:
			button_join_game.text = "Join game"
			button_start_game.text = "Start Singleplayer"
			multiplayer_info.hide()

var is_multiplayer: bool:
	get():
		return is_guest or is_hosting



# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	multiplayer.peer_connected.connect(_on_player_connected)
	multiplayer.peer_disconnected.connect(_on_player_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_ok)
	multiplayer.connection_failed.connect(_on_connection_fail)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	
	button_settings_done.pressed.connect(_on_settings_done_pressed)
	
	main_menu.show()
	host_menu.hide()
	join_menu.hide()
	settings_menu.hide()
	players = SyncedPlayerList.new(itemlist_peers)

	

# Main menu
func _on_host_game_pressed() -> void:
	main_menu.hide()
	host_menu.show()


func _on_join_game_pressed() -> void:
	main_menu.hide()
	join_menu.show()


func _on_settings_pressed() -> void:
	main_menu.hide()
	settings_menu.show()
	

func _on_exit_pressed() -> void:
	get_tree().quit()


# Settings menu
func _on_settings_done_pressed() -> void:
	settings_menu.hide()
	main_menu.show()


# Hosting menu
func _on_start_hosting_pressed() -> void:
	if is_hosting:
		leave_game()
		is_hosting = false
	else:
		create_game()
		is_hosting = true
		host_menu.hide()
		main_menu.show()


func _on_back_from_host_pressed() -> void:
	host_menu.hide()
	main_menu.show()


# Join menu
func _on_join_pressed() -> void:
	if is_guest:
		leave_game()
		is_guest = false
	else:
		join_game()
		is_guest = true
		join_menu.hide()
		main_menu.show()
		


func _on_back_from_join_pressed() -> void:
	join_menu.hide()
	main_menu.show()
	

func _on_start_single_player_pressed() -> void:
	if not is_multiplayer:
		start_game()
	else:
		player_loaded.rpc()
		button_start_game.text = "Waiting for others..."



# LOGIC


func join_game():
	var address = lineedit_host_ip.text
	if address.is_empty():
		address = DEFAULT_SERVER_IP
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_client(address, PORT)
	if error:
		return error
	multiplayer.multiplayer_peer = peer


func leave_game():
	multiplayer.multiplayer_peer = null
	players.clear()
		


func create_game():
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_server(PORT, MAX_CLIENTS)
	if error:
		return error
	multiplayer.multiplayer_peer = peer
	
	#players[1] = local_player_info
	players.add_or_update(1, local_player_info)
	player_connected.emit(SERVER_ID, local_player_info)
	
	is_hosting = true
	players.add_or_update(SERVER_ID, local_player_info)


func remove_multiplayer_peer():
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players.clear()


# When the server decides to start the game from a UI scene,
# do load_game.rpc(scene_path)
@rpc("call_local", "reliable")
func load_game(game_scene_path: String):
	get_tree().change_scene_to_file(game_scene_path)


# Every peer will call this when they have loaded the game scene.
@rpc("any_peer", "call_local", "reliable")
func player_loaded():
	if multiplayer.is_server():
		players_loaded += 1
		if players_loaded == players.size():
			start_game.rpc()

@rpc("authority", "call_local", "reliable")
func start_game():
	get_tree().change_scene_to_file(GAME_SCENE_PATH)


# When a peer connects, send them my player info.
# This allows all desired data for each player be transferred to all others, not 
# only the unique ID.
func _on_player_connected(id: int):
	_register_player.rpc_id(id, local_player_info)


@rpc("any_peer", "reliable")
func _register_player(new_player_info: Dictionary):
	var new_player_id = multiplayer.get_remote_sender_id()
	players.add_or_update(new_player_id, new_player_info)
	player_connected.emit(new_player_id, new_player_info)



func _on_player_disconnected(id: int):
	players.erase(id)
	player_disconnected.emit(id)

	

func _on_connected_ok():
	var peer_id = multiplayer.get_unique_id()
	players.add_or_update(peer_id, local_player_info)
	player_connected.emit(peer_id, local_player_info)
	
	is_guest = true


func _on_connection_fail():
	remove_multiplayer_peer()


func _on_server_disconnected():
	remove_multiplayer_peer()
	players.clear()
	server_disconnected.emit()
	is_guest = false
