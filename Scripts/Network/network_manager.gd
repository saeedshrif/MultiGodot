extends Node
## ENet sessions plus UDP LAN lobby announcements.

signal player_list_changed
signal connection_succeeded
signal connection_failed
signal lobby_info_received
signal lobby_roster_changed

const DEFAULT_PORT := 2456
const DISCOVERY_PORT := 2457
const MAX_PLAYERS := 8
const DISCOVERY_INTERVAL := 1.5
const DISCOVERY_MAGIC := "MULTIGODOT_LOBBY_V1"

var peer: ENetMultiplayerPeer
var is_host := false
var session_active := false
var _advertise_timer: Timer
var _discovery_socket := PacketPeerUDP.new()
var _browser_active := false
var _connection_pending := false
var _lobby_peer_ids: Array[int] = []

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	_advertise_timer = Timer.new()
	_advertise_timer.wait_time = DISCOVERY_INTERVAL
	_advertise_timer.timeout.connect(_broadcast_lobby)
	add_child(_advertise_timer)

func create_host(port: int = DEFAULT_PORT) -> Error:
	close_session()
	var new_peer := ENetMultiplayerPeer.new()
	var result: Error = new_peer.create_server(port, MAX_PLAYERS - 1)
	if result != OK:
		return result
	peer = new_peer
	multiplayer.multiplayer_peer = peer
	session_active = true
	is_host = true
	_advertise_timer.start()
	_broadcast_lobby()
	player_list_changed.emit()
	return OK

func join_host(address: String, port: int = DEFAULT_PORT) -> Error:
	close_session()
	var clean_address := address.strip_edges()
	if clean_address.is_empty():
		return ERR_INVALID_PARAMETER
	var new_peer := ENetMultiplayerPeer.new()
	var result: Error = new_peer.create_client(clean_address, port)
	if result != OK:
		return result
	peer = new_peer
	multiplayer.multiplayer_peer = peer
	session_active = true
	is_host = false
	_connection_pending = true
	return OK

func start_lobby_browser() -> Error:
	stop_lobby_browser()
	var result := _discovery_socket.bind(DISCOVERY_PORT, "*")
	if result != OK:
		return result
	_browser_active = true
	_discovery_socket.set_broadcast_enabled(true)
	return OK

func stop_lobby_browser() -> void:
	if _browser_active:
		_discovery_socket.close()
	_browser_active = false

func poll_lobbies() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if not _browser_active:
		return found
	while _discovery_socket.get_available_packet_count() > 0:
		var packet := _discovery_socket.get_packet()
		var parsed: Variant = JSON.parse_string(packet.get_string_from_utf8())
		if not parsed is Dictionary:
			continue
		if parsed.get("magic", "") != DISCOVERY_MAGIC:
			continue
		var lobby: Dictionary = parsed
		lobby["address"] = _discovery_socket.get_packet_ip()
		found.append(lobby)
	return found

func get_player_count() -> int:
	if not session_active:
		return 0
	if is_host:
		return multiplayer.get_peers().size() + 1
	return _lobby_peer_ids.size() + 1

func get_connected_peer_ids() -> Array[int]:
	if is_host:
		var ids: Array[int] = []
		if multiplayer.multiplayer_peer != null:
			for peer_id in multiplayer.get_peers():
				ids.append(int(peer_id))
		ids.sort()
		return ids
	return _lobby_peer_ids.duplicate()

func get_local_lobby_slot() -> int:
	if is_host:
		return 0
	var local_id := multiplayer.get_unique_id()
	var index := _lobby_peer_ids.find(local_id)
	return index + 1 if index >= 0 else 1

func _broadcast_lobby_roster() -> void:
	if not is_host or not session_active:
		return
	var ids := get_connected_peer_ids()
	_lobby_peer_ids = ids
	rpc("receive_lobby_roster", ids)
	lobby_roster_changed.emit()

@rpc("authority", "call_remote", "reliable")
func receive_lobby_roster(peer_ids: Array) -> void:
	_lobby_peer_ids.clear()
	for peer_id in peer_ids:
		_lobby_peer_ids.append(int(peer_id))
	_lobby_peer_ids.sort()
	lobby_roster_changed.emit()

func close_session() -> void:
	_advertise_timer.stop()
	stop_lobby_browser()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	peer = null
	is_host = false
	session_active = false
	_connection_pending = false
	_lobby_peer_ids.clear()
	player_list_changed.emit()

func _broadcast_lobby() -> void:
	if not is_host or not session_active:
		return
	var packet := {
		"magic": DISCOVERY_MAGIC,
		"name": LobbyConfig.lobby_name,
		"players": get_player_count(),
		"capacity": MAX_PLAYERS,
		"port": DEFAULT_PORT,
		"characters": LobbyConfig.allowed_characters
	}
	var sender := PacketPeerUDP.new()
	if sender.bind(0) != OK:
		return
	sender.set_broadcast_enabled(true)
	if sender.set_dest_address("255.255.255.255", DISCOVERY_PORT) == OK:
		sender.put_packet(JSON.stringify(packet).to_utf8_buffer())
	sender.close()

func _on_peer_connected(peer_id: int) -> void:
	player_list_changed.emit()
	if is_host:
		_send_lobby_info.call_deferred(peer_id)
		_broadcast_lobby_roster.call_deferred()

func _send_lobby_info(peer_id: int) -> void:
	rpc_id(peer_id, "receive_lobby_info", LobbyConfig.lobby_name, LobbyConfig.allowed_characters)

@rpc("authority", "call_remote", "reliable")
func receive_lobby_info(lobby_name: String, allowed_characters: Array) -> void:
	LobbyConfig.lobby_name = lobby_name
	LobbyConfig.allowed_characters.clear()
	for character in allowed_characters:
		LobbyConfig.allowed_characters.append(str(character))
	lobby_info_received.emit()

func _on_peer_disconnected(_peer_id: int) -> void:
	player_list_changed.emit()
	if is_host:
		_broadcast_lobby_roster.call_deferred()

func _on_connected_to_server() -> void:
	_connection_pending = false
	connection_succeeded.emit()

func _on_connection_failed() -> void:
	_connection_pending = false
	close_session()
	connection_failed.emit()

func _on_server_disconnected() -> void:
	close_session()
	connection_failed.emit()
