extends Node
## ENet sessions, LAN discovery and authoritative player movement.

signal player_list_changed
signal connection_succeeded
signal connection_failed
signal lobby_info_received
signal lobby_roster_changed
signal lobby_selection_changed
signal game_starting
signal world_state_received(world_state: Dictionary)

const DEFAULT_PORT := 2456
const DISCOVERY_PORT := 2457
const MAX_PLAYERS := 8
const DISCOVERY_INTERVAL := 1.5
const DISCOVERY_MAGIC := "MULTIGODOT_LOBBY_V1"

var peer: ENetMultiplayerPeer
var is_host := false
var session_active := false
var selected_characters_by_peer: Dictionary = {}
var _game_start_received := false
var _advertise_timer: Timer
var _discovery_socket := PacketPeerUDP.new()
var _browser_active := false
var _connection_pending := false
var _lobby_peer_ids: Array[int] = []
var _player_inputs: Dictionary = {}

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
	_game_start_received = false
	selected_characters_by_peer.clear()
	_player_inputs.clear()
	if not LobbyConfig.allowed_characters.is_empty():
		selected_characters_by_peer[1] = LobbyConfig.allowed_characters[0]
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
	_game_start_received = false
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

func set_local_character_selection(character_name: String) -> void:
	if not session_active or not LobbyConfig.allowed_characters.has(character_name):
		return
	if is_host:
		selected_characters_by_peer[1] = character_name
		_broadcast_character_selections()
	else:
		rpc_id(1, "request_character_selection", character_name)

func _broadcast_character_selections() -> void:
	if not is_host:
		return
	rpc("receive_character_selections", selected_characters_by_peer)
	lobby_selection_changed.emit()

func request_game_start() -> void:
	if not is_host or not session_active or _game_start_received:
		return
	for peer_id in get_connected_peer_ids():
		if not selected_characters_by_peer.has(peer_id):
			selected_characters_by_peer[peer_id] = _default_character()
	_game_start_received = true
	rpc("begin_game", selected_characters_by_peer)

func _default_character() -> String:
	return LobbyConfig.allowed_characters[0] if not LobbyConfig.allowed_characters.is_empty() else ""

func get_game_roster() -> Array[Dictionary]:
	var roster: Array[Dictionary] = []
	if not session_active:
		return roster
	var all_ids: Array[int] = [1]
	all_ids.append_array(get_connected_peer_ids())
	for peer_id in all_ids:
		roster.append({"peer_id": peer_id, "character": str(selected_characters_by_peer.get(peer_id, _default_character()))})
	return roster

# Clients send input to the host. The host alone simulates player movement.
func send_player_input(input_vector: Vector2) -> void:
	if not session_active:
		return
	var safe_input := input_vector.limit_length(1.0)
	if is_host:
		_player_inputs[1] = safe_input
	else:
		rpc_id(1, "submit_player_input", safe_input)

func get_remote_player_input(peer_id: int) -> Vector2:
	return _player_inputs.get(peer_id, Vector2.ZERO)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func submit_player_input(input_vector: Vector2) -> void:
	if not is_host or not session_active:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1 or not multiplayer.get_peers().has(sender_id):
		return
	_player_inputs[sender_id] = input_vector.limit_length(1.0)

func broadcast_world_state(world_state: Dictionary) -> void:
	if is_host and session_active:
		rpc("receive_world_state", world_state)

@rpc("authority", "call_remote", "unreliable_ordered")
func receive_world_state(world_state: Dictionary) -> void:
	world_state_received.emit(world_state)

@rpc("any_peer", "call_remote", "reliable")
func request_character_selection(character_name: String) -> void:
	if not is_host:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1 or not LobbyConfig.allowed_characters.has(character_name):
		return
	selected_characters_by_peer[sender_id] = character_name
	_broadcast_character_selections()

@rpc("authority", "call_remote", "reliable")
func receive_character_selections(selections: Dictionary) -> void:
	selected_characters_by_peer = selections.duplicate(true)
	lobby_selection_changed.emit()

@rpc("authority", "call_local", "reliable")
func begin_game(selections: Dictionary) -> void:
	if _game_start_received and not is_host:
		return
	_game_start_received = true
	selected_characters_by_peer = selections.duplicate(true)
	game_starting.emit()
	var result := get_tree().change_scene_to_file("res://Scenes/Game/game.tscn")
	if result != OK:
		push_error("Could not load game scene. Error: %d" % result)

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
	selected_characters_by_peer.clear()
	_player_inputs.clear()
	_game_start_received = false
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
		selected_characters_by_peer[peer_id] = _default_character()
		_player_inputs[peer_id] = Vector2.ZERO
		_send_lobby_info.call_deferred(peer_id)
		_broadcast_lobby_roster.call_deferred()
		_broadcast_character_selections.call_deferred()

func _send_lobby_info(peer_id: int) -> void:
	rpc_id(peer_id, "receive_lobby_info", LobbyConfig.lobby_name, LobbyConfig.allowed_characters)
	rpc_id(peer_id, "receive_lobby_roster", get_connected_peer_ids())
	rpc_id(peer_id, "receive_character_selections", selected_characters_by_peer)

@rpc("authority", "call_remote", "reliable")
func receive_lobby_info(lobby_name: String, allowed_characters: Array) -> void:
	LobbyConfig.lobby_name = lobby_name
	LobbyConfig.allowed_characters.clear()
	for character in allowed_characters:
		LobbyConfig.allowed_characters.append(str(character))
	lobby_info_received.emit()

func _on_peer_disconnected(peer_id: int) -> void:
	player_list_changed.emit()
	if is_host:
		selected_characters_by_peer.erase(peer_id)
		_player_inputs.erase(peer_id)
		_broadcast_lobby_roster.call_deferred()
		_broadcast_character_selections.call_deferred()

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
