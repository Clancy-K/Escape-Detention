# res://Scripts/network_manager.gd
extends Node

## P2P mesh networking over WebRTC, up to `max_players`.
## Requires a signaling server relaying JSON between peers in the same room.
##
## Client -> server:  {"type": "join", "room": "ABCD", "max": 4}
## Server -> client:  {"type": "connected"}
##                    {"type": "id", "id": 1}
##                    {"type": "peer_connected", "id": 2}
##                    {"type": "peer_disconnected", "id": 2}
##                    {"type": "full"}
## Peer -> peer:      {"type": "offer"|"answer", "from": 1, "to": 2, "data": "<sdp>"}
##                    {"type": "candidate", "from": 1, "to": 2, "data": {...}}

signal connection_succeeded
signal connection_failed
signal lobby_changed

const DEFAULT_SIGNALING_URL := "ws://127.0.0.1:9080"

@export var signaling_url := DEFAULT_SIGNALING_URL
@export var max_players := 4
@export var ice_servers: Array[String] = ["stun:stun.l.google.com:19302"]

var local_id := 0
var is_host := false

var _socket := WebSocketPeer.new()
var _rtc := WebRTCMultiplayerPeer.new()
var _connections: Dictionary = {}   # peer_id -> WebRTCPeerConnection
var _room := ""
var _joined := false
var _signaled_success := false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(_delta: float) -> void:
	if _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		return
	_socket.poll()
	while _socket.get_available_packet_count() > 0:
		_handle_signaling(_socket.get_packet().get_string_from_utf8())


## Host a game. `room` is any code the other players type in.
func host(room: String) -> void:
	is_host = true
	_connect_signaling(room)


func join(room: String) -> void:
	is_host = false
	_connect_signaling(room)


func leave() -> void:
	multiplayer.multiplayer_peer = null
	_rtc.close()
	_rtc = WebRTCMultiplayerPeer.new()
	_connections.clear()
	_joined = false
	_signaled_success = false
	if _socket.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_socket.close()


func get_player_ids() -> Array[int]:
	var ids: Array[int] = []
	if multiplayer.multiplayer_peer != null:
		for id in multiplayer.get_peers():
			ids.append(id)
		ids.append(multiplayer.get_unique_id())
	ids.sort()
	return ids


func _connect_signaling(room: String) -> void:
	_room = room
	if _socket.connect_to_url(signaling_url) != OK:
		push_error("NetworkManager: cannot reach %s" % signaling_url)
		connection_failed.emit()


func _send_signaling(message: Dictionary) -> void:
	if _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_socket.send_text(JSON.stringify(message))


func _handle_signaling(text: String) -> void:
	var message: Variant = JSON.parse_string(text)
	if typeof(message) != TYPE_DICTIONARY:
		return

	match String(message.get("type", "")):
		"connected":
			_send_signaling({"type": "join", "room": _room, "max": max_players})
		"id":
			local_id = int(message.get("id", 0))
			_setup_peer()
		"peer_connected":
			# Only the host initiates the WebRTC handshake.
			_create_connection(int(message.get("id", 0)), is_host)
		"peer_disconnected":
			_remove_connection(int(message.get("id", 0)))
		"offer":
			_handle_offer(message)
		"answer":
			_handle_answer(message)
		"candidate":
			_handle_candidate(message)
		"full":
			push_warning("NetworkManager: room is full.")
			connection_failed.emit()


func _setup_peer() -> void:
	if _joined:
		return
	_joined = true
	if is_host:
		# The host is always peer 1 and relays for everyone else.
		_rtc.create_mesh(1)
		multiplayer.multiplayer_peer = _rtc
		connection_succeeded.emit()
	else:
		# create_client(peer_id, channels): the server is always id 1,
		# so only this peer's own id is passed.
		_rtc.create_client(local_id)
		multiplayer.multiplayer_peer = _rtc

func _create_connection(peer_id: int, send_offer: bool = false) -> void:
	if peer_id == local_id or _connections.has(peer_id):
		return

	var conn := WebRTCPeerConnection.new()
	var config := {"iceServers": []}
	for url in ice_servers:
		config["iceServers"].append({"urls": [url]})
	conn.initialize(config)

	_connections[peer_id] = conn
	_rtc.add_peer(conn, peer_id)

	conn.session_description_created.connect(_on_description_created.bind(peer_id))
	conn.ice_candidate_created.connect(_on_candidate_created.bind(peer_id))

	# Only the host offers; clients wait for one.
	if send_offer:
		conn.create_offer()


func _remove_connection(peer_id: int) -> void:
	_connections.erase(peer_id)
	lobby_changed.emit()


func _handle_offer(message: Dictionary) -> void:
	var from := int(message.get("from", 0))
	_create_connection(from)
	var conn: WebRTCPeerConnection = _connections.get(from)
	if conn != null:
		conn.set_remote_description("offer", String(message.get("data", "")))


func _handle_answer(message: Dictionary) -> void:
	var from := int(message.get("from", 0))
	var conn: WebRTCPeerConnection = _connections.get(from)
	if conn != null:
		conn.set_remote_description("answer", String(message.get("data", "")))


func _handle_candidate(message: Dictionary) -> void:
	var from := int(message.get("from", 0))
	var conn: WebRTCPeerConnection = _connections.get(from)
	var data: Dictionary = message.get("data", {})
	if conn != null:
		conn.add_ice_candidate(
			String(data.get("media", "audio")),
			int(data.get("index", 0)),
			String(data.get("name", "")))


func _on_description_created(type: String, sdp: String, peer_id: int) -> void:
	var conn: WebRTCPeerConnection = _connections.get(peer_id)
	if conn == null:
		return
	conn.set_local_description(type, sdp)
	_send_signaling({"type": type, "from": local_id, "to": peer_id, "data": sdp})


func _on_candidate_created(media: String, index: int, name: String, peer_id: int) -> void:
	_send_signaling({
		"type": "candidate", "from": local_id, "to": peer_id,
		"data": {"media": media, "index": index, "name": name},
	})


func _on_peer_connected(id: int) -> void:
	if not is_host and not _signaled_success:
		_signaled_success = true
		connection_succeeded.emit()
	lobby_changed.emit()


func _on_peer_disconnected(id: int) -> void:
	_remove_connection(id)
	lobby_changed.emit()


func _on_server_disconnected() -> void:
	leave()
