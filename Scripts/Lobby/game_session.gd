extends Node2D
## Builds the arena, spawns the synchronized roster and broadcasts authoritative snapshots.

const PLAYER_SCENE := preload("res://Scenes/Game/player.tscn")
const SNAPSHOT_INTERVAL := 0.05
const SPAWN_POINTS := [
	Vector2(-72, -24),
	Vector2(72, -24),
	Vector2(-72, 24),
	Vector2(72, 24),
	Vector2(-24, -72),
	Vector2(24, -72),
	Vector2(-24, 72),
	Vector2(24, 72)
]

var _players_root: Node2D
var _snapshot_timer: Timer
var _players_by_peer: Dictionary = {}
var _arena_size := Vector2(1100, 760)

func _ready() -> void:
	_build_world()
	_spawn_roster()
	NetworkManager.world_state_received.connect(_on_world_state_received)
	if NetworkManager.is_host:
		_snapshot_timer = Timer.new()
		_snapshot_timer.wait_time = SNAPSHOT_INTERVAL
		_snapshot_timer.timeout.connect(_broadcast_world_state)
		add_child(_snapshot_timer)
		_snapshot_timer.start()

func _build_world() -> void:
	queue_redraw()
	_players_root = Node2D.new()
	_players_root.name = "Players"
	add_child(_players_root)

func _draw() -> void:
	draw_rect(Rect2(-_arena_size * 0.5, _arena_size), Color("#101d2b"))
	var grid_color := Color("#1a2c3d")
	var half := _arena_size * 0.5
	var step := 32
	for x in range(-int(half.x), int(half.x) + 1, step):
		draw_line(Vector2(x, -half.y), Vector2(x, half.y), grid_color, 1.0)
	for y in range(-int(half.y), int(half.y) + 1, step):
		draw_line(Vector2(-half.x, y), Vector2(half.x, y), grid_color, 1.0)
	draw_rect(Rect2(-half, _arena_size), Color("#4c7188"), false, 5.0)
	draw_rect(Rect2(Vector2(-90, -90), Vector2(180, 180)), Color("#263d4d"), false, 2.0)

func _spawn_roster() -> void:
	var roster := NetworkManager.get_game_roster()
	var local_peer_id := 1 if NetworkManager.is_host else multiplayer.get_unique_id()
	for index in range(roster.size()):
		var entry: Dictionary = roster[index]
		var player_peer_id := int(entry.get("peer_id", 0))
		var character := str(entry.get("character", "Gladiator"))
		var player := PLAYER_SCENE.instantiate()
		player.name = "Peer_%d" % player_peer_id
		_players_root.add_child(player)
		player.global_position = SPAWN_POINTS[index % SPAWN_POINTS.size()]
		player.setup(player_peer_id, character, player_peer_id == local_peer_id)
		_players_by_peer[player_peer_id] = player

func _broadcast_world_state() -> void:
	if not NetworkManager.is_host:
		return
	var state := {}
	for peer_id in _players_by_peer:
		var player: CharacterBody2D = _players_by_peer[peer_id]
		state[int(peer_id)] = player.get_network_state()
	NetworkManager.broadcast_world_state(state)

func _on_world_state_received(world_state: Dictionary) -> void:
	for peer_id_value in world_state:
		var peer_id := int(peer_id_value)
		if _players_by_peer.has(peer_id):
			var player: CharacterBody2D = _players_by_peer[peer_id]
			player.apply_network_state(world_state[peer_id_value])

func _on_leave_pressed() -> void:
	NetworkManager.close_session()
	LobbyConfig.reset()
	get_tree().change_scene_to_file("res://Scenes/MainMenu/main.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_leave_pressed()
		get_viewport().set_input_as_handled()
