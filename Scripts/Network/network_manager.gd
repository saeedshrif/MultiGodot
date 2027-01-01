extends Node
## ENet host/client entry point. The first networking milestone starts LAN hosts.

signal player_list_changed

const DEFAULT_PORT := 2456
const MAX_PLAYERS := 8

var peer: ENetMultiplayerPeer
var is_host := false
var session_active := false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func create_host(port: int = DEFAULT_PORT) -> Error:
	close_session()
	var new_peer := ENetMultiplayerPeer.new()
	var result: Error = new_peer.create_server(port, MAX_PLAYERS)
	if result != OK:
		return result

	peer = new_peer
	multiplayer.multiplayer_peer = peer
	session_active = true
	is_host = true
	player_list_changed.emit()
	return OK


func join_host(address: String, port: int = DEFAULT_PORT) -> Error:
	close_session()
	var new_peer := ENetMultiplayerPeer.new()
	var result: Error = new_peer.create_client(address.strip_edges(), port)
	if result != OK:
		return result

	peer = new_peer
	multiplayer.multiplayer_peer = peer
	session_active = true
	is_host = false
	return OK


func get_player_count() -> int:
	if not session_active:
		return 0
	if multiplayer.is_server():
		return multiplayer.get_peers().size() + 1
	return multiplayer.get_peers().size() + 1


func get_connected_peer_ids() -> Array[int]:
	var ids: Array[int] = []
	if multiplayer.multiplayer_peer != null:
		for peer_id in multiplayer.get_peers():
			ids.append(int(peer_id))
	ids.sort()
	return ids


func close_session() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	peer = null
	is_host = false
	session_active = false
	player_list_changed.emit()


func _on_peer_connected(_peer_id: int) -> void:
	player_list_changed.emit()


func _on_peer_disconnected(_peer_id: int) -> void:
	player_list_changed.emit()


func _on_server_disconnected() -> void:
	close_session()
