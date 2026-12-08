extends CanvasLayer


@onready var main_menu: Control = $MainMenu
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


			

#func update_player_list(player_list: PackedStringArray):
	#print("[Guest %s]: Received updated player list from host")
	#itemlist_peers.clear()
	#for username in player_list:
		#if username == host_username:
			#itemlist_peers.add_item("%s (host)" % username, null, false)
		#else:
			#itemlist_peers.add_item(username, null, false)


#signal player_connected(peer_id, peer_username)
#signal player_disconnected(peer_id)
signal player_connected(peer_id, player_info)
signal player_disconnected(peer_id)
signal server_disconnected
#signal enough_players_

const DEFAULT_SERVER_IP = "127.0.0.1"
const PORT = 9218
@export var max_clients: int = 32

const SERVER_ID := 1

var my_username: String:
	get():
		if is_hosting:
			return "%s (host)" % lineedit_host_username.text
		else:
			return lineedit_guest_username.text
var host_username: String = ''


class SyncedPlayerList:
	var _item_list: ItemList
	#@onready var itemlist_peers: ItemList = $MultiplayerInfo/PeerList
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
			


# Player info for every player
# key: peer_id; value: player info
var players: SyncedPlayerList

# Local player info. Modify locally before making a connection
#var local_player_info := {"username": ""}
var local_player_info: Dictionary:
	get():
		return { "username": my_username }

var players_loaded := 0


#var players: PackedStringArray = []



#var is_hosting := false
#var is_guest := false
#var can_start_game := false

var _is_hosting := false
var is_hosting: bool:
	get():
		return _is_hosting
	set(val):
		_is_hosting = val
		if _is_hosting:
			button_start_hosting.text = "Stop hosting"
			multiplayer_info.show()
		else:
			button_start_hosting.text = "Start hosting"
			multiplayer_info.hide()

var _is_guest := false
var is_guest: bool:
	get():
		return _is_guest
	set(val):
		_is_guest = val
		if _is_guest:
			button_join_game.text = "Leave game"
			multiplayer_info.show()
		else:
			button_join_game.text = "Join game"
			multiplayer_info.hide()

#var is_hosting: bool:
	#get():
		#return multiplayer.multiplayer_peer != null
#var is_in_multiplayer_game := false



#var in_multiplayer: bool:
	#get():
		#if multiplayer.multiplayer_peer != null:
			#return multiplayer.multiplayer_peer.get_connection_status() != 0
		#else:
			#return false
#
#var hosting: bool:
	#get():
		#if in_multiplayer:
			#return multiplayer.is_server()
		#else:
			#return false
			#
#var guest: bool:
	#get():
		#if in_multiplayer:
			#return not multiplayer.is_server()
		#else:
			#return false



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
	
	#if is_hosting:
		#button_start_hosting.text = "Stop hosting"
	#else:
		#button_start_hosting.text = "Start hosting"
	
	host_menu.show()


func _on_join_game_pressed() -> void:
	main_menu.hide()
	join_menu.show()
	
	#if is_guest:
		#button_join_game.text = "Leave game"
	#else:
		#button_join_game.text = "Join game"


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
		#_start_hosting()
		create_game()
		is_hosting = true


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
		#_join_game()
		


func _on_back_from_join_pressed() -> void:
	join_menu.hide()
	main_menu.show()


# UI HELPERS
#
#func get_peers() -> Array[Dictionary]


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
	#if not multiplayer.is_server():
		#multiplayer.peer_disconnected.emit(multiplayer.get_unique_id())
	multiplayer.multiplayer_peer = null
	#is_hosting = false
	#is_guest = false
	players.clear()
		


func create_game():
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_server(PORT, max_clients)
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
			pass  # start the game


# When a peer connects, send them my player info.
# This allows all desired data for each player be transferred to all others, not 
# only the unique ID.
func _on_player_connected(id: int):
	_register_player.rpc_id(id, local_player_info)


@rpc("any_peer", "reliable")
func _register_player(new_player_info: Dictionary):
	var new_player_id = multiplayer.get_remote_sender_id()
	#players[new_player_id] = new_player_info
	players.add_or_update(new_player_id, new_player_info)
	player_connected.emit(new_player_id, new_player_info)



func _on_player_disconnected(id: int):
	players.erase(id)
	player_disconnected.emit(id)

	

func _on_connected_ok():
	var peer_id = multiplayer.get_unique_id()
	#players[peer_id] = local_player_info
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





#func _start_hosting() -> void:
	#var peer = ENetMultiplayerPeer.new()
	#if peer.create_server(PORT, max_clients) != OK:
		#printerr("[Host]: Failed to create ENet server on port %d" % PORT)
		#return
	#
	#multiplayer.multiplayer_peer = peer
	##multiplayer.multiplayer_peer.peer_connected.connect()
	#
	#is_hosting = true
	#my_username = lineedit_host_username.text
	#host_username = my_username
	##peers.append(my_username)
	#
	#button_start_hosting.text = "Stop hosting"
	#button_open_join_menu.disabled = true
	#multiplayer_info.show()
	#
#
#func _stop_hosting() -> void:
	#host_disconnected.emit()
	#multiplayer.multiplayer_peer = null
	#is_hosting = false
	#
	#my_username = ''
	#host_username = ''
	#players = []
	#itemlist_peers.clear()
	#
	#lineedit_host_username.text = ''
	#button_start_hosting.text = "Start hosting"
	#button_open_join_menu.disabled = false
	#multiplayer_info.hide()
#
#
#func _join_game() -> void:
	#var peer = ENetMultiplayerPeer.new()
	#if peer.create_client(lineedit_host_ip.text, PORT) != OK:
		#printerr("[Guest]: Failed to connect to host IP %s at port %d" % [lineedit_host_ip.text % PORT])
		#return
	#
	#multiplayer.multiplayer_peer = peer
	#join_game.rpc_id(SERVER_ID, my_username)
	#
	#button_join_game.text = "Leave game"
	#button_open_host_menu.disabled = true
	#multiplayer_info.show()
#
#
#func _leave_game() -> void:
	#leave_game.rpc_id(SERVER_ID, my_username)
	#
	#multiplayer.multiplayer_peer = null
	#players = []
	#itemlist_peers.clear()
	#
	#button_join_game.text = "Join game"
	#button_open_host_menu.disabled = false
	#multiplayer_info.hide()
#
#
#func _on_host_disconnected():
	#print("[Guest]: Host disconnected")
	#_leave_game()
#
#
#
#
## RPCs
##
##func host_req_peer_username(peer_id: int) -> str:
	##pass
	##
##func peer_provide_peer_username()
#
#@rpc("any_peer", "call_remote", "reliable")
#func join_game(peer_username: String):
	#var peer_id := multiplayer.get_remote_sender_id()
	#print("[Host]: Peer '%s' (username '%s') is joining my game. Will broadcast updated peer list momentarily" % [peer_id, peer_username])
	#players.append(peer_username)
	#get_tree().create_timer(2).timeout.connect(func():
		#update_player_list.rpc(players))
#
#
#@rpc("any_peer", "call_remote", "reliable")
#func leave_game(peer_username: String):
	#var peer_id := multiplayer.get_remote_sender_id()
	#print("[Host]: Peer '%s' (username '%s') is leaving my game. Will broadcast updated peer list momentarily" % [peer_id, peer_username])
	#players.erase(peer_username)
	#get_tree().create_timer(2).timeout.connect(func():
		#update_player_list.rpc(players))
#
	#
#@rpc("authority", "call_local", "reliable")
#func update_player_list(player_list: PackedStringArray):
	#print("[Guest %s]: Received updated player list from host")
	#itemlist_peers.clear()
	#for username in player_list:
		#if username == host_username:
			#itemlist_peers.add_item("%s (host)" % username, null, false)
		#else:
			#itemlist_peers.add_item(username, null, false)


#func _on_player_connected(peer_id):
	#_register_player.rpc_id()

#@rpc("any_peer", "call_remote", "reliable")
#func signal_join(peer_username: String):
	#add_peer_username.rpc(peer_username)
	
	
#@rpc("authority", "call_local", "reliable")
#func register_player(peer_username: String):
	#pass
	#peers.append(peer_username)


#@rpc("")
#func peer_joined(username: String):
