extends CharacterBody2D
## A networked top-down player. Movement simulation is performed by the host.

const MOVE_SPEED := 125.0
const FRAME_SIZE := Vector2i(16, 16)
const CHARACTER_SHEETS := {
	"Gladiator": "res://Assets/Characters/Gladiator/Gladiator.png",
	"King": "res://Assets/Characters/King/King.png",
	"Space": "res://Assets/Characters/Space/Space Chacter.png",
	"King Gold": "res://Assets/Characters/KingGold/kinggold.png"
}

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var camera: Camera2D = $Camera2D

var peer_id := 1
var character_name := "Gladiator"
var _target_position := Vector2.ZERO
var _facing := "down"
var _is_local_player := false

func setup(player_peer_id: int, selected_character: String, local_player: bool) -> void:
	peer_id = player_peer_id
	character_name = selected_character
	_is_local_player = local_player
	_target_position = global_position

func _ready() -> void:
	_build_animations()
	camera.enabled = _is_local_player
	if not _is_local_player:
		camera.queue_free()

func _physics_process(_delta: float) -> void:
	if NetworkManager.is_host:
		var input_vector := _read_local_input() if peer_id == 1 else NetworkManager.get_remote_player_input(peer_id)
		velocity = input_vector * MOVE_SPEED
		move_and_slide()
		_update_facing_and_animation(input_vector)
	elif _is_local_player:
		var input_vector := _read_local_input()
		NetworkManager.send_player_input(input_vector)
		_update_facing_and_animation(input_vector)

func _process(delta: float) -> void:
	if not NetworkManager.is_host:
		global_position = global_position.lerp(_target_position, min(delta * 14.0, 1.0))

func _read_local_input() -> Vector2:
	var direction := Vector2.ZERO
	direction.x = float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	direction.y = float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	return direction.normalized()

func _update_facing_and_animation(input_vector: Vector2) -> void:
	if input_vector.length_squared() > 0.01:
		if absf(input_vector.x) > absf(input_vector.y):
			_facing = "right" if input_vector.x > 0.0 else "left"
		else:
			_facing = "down" if input_vector.y > 0.0 else "up"
		var walk_animation := "walk_" + _facing
		if sprite.animation != walk_animation or not sprite.is_playing():
			sprite.play(walk_animation)
	else:
		_set_idle_animation(_facing)

func _set_idle_animation(direction: String) -> void:
	var idle_animation := "idle_" + direction
	if sprite.animation != idle_animation:
		sprite.play(idle_animation)

func apply_network_state(state: Dictionary) -> void:
	var position_value: Variant = state.get("position", global_position)
	if position_value is Vector2:
		_target_position = position_value
	var animation_name := str(state.get("animation", "idle_down"))
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(animation_name):
		if sprite.animation != animation_name:
			sprite.play(animation_name)

func get_network_state() -> Dictionary:
	return {
		"position": global_position,
		"animation": sprite.animation if sprite.animation != "" else "idle_down"
	}

func _build_animations() -> void:
	var sheet_path: String = CHARACTER_SHEETS.get(character_name, CHARACTER_SHEETS["Gladiator"])
	if not ResourceLoader.exists(sheet_path):
		push_error("Character sprite sheet not found: " + sheet_path)
		return
	var sheet := load(sheet_path) as Texture2D
	if sheet == null:
		push_error("Could not load character sprite sheet: " + sheet_path)
		return
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var directions := ["down", "left", "right", "up"]
	for row_index in range(directions.size()):
		var direction: String = directions[row_index]
		var walk_name := "walk_" + direction
		var idle_name := "idle_" + direction
		frames.add_animation(walk_name)
		frames.set_animation_speed(walk_name, 8.0)
		frames.set_animation_loop(walk_name, true)
		frames.add_animation(idle_name)
		frames.set_animation_speed(idle_name, 1.0)
		frames.set_animation_loop(idle_name, true)
		for column_index in range(4):
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2i(column_index * FRAME_SIZE.x, row_index * FRAME_SIZE.y, FRAME_SIZE.x, FRAME_SIZE.y)
			frames.add_frame(walk_name, atlas)
			if column_index == 1:
				frames.add_frame(idle_name, atlas)
	sprite.sprite_frames = frames
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.play("idle_down")
