extends Control
## Initial synchronized game-space test. Gameplay mechanics will be designed in a later milestone.

const CHARACTER_PORTRAITS := {
	"Gladiator": "res://Assets/Characters/Gladiator/face gladiator.png",
	"King": "res://Assets/Characters/King/Face King.png",
	"Space": "res://Assets/Characters/Space/face space.png",
	"King Gold": "res://Assets/Characters/KingGold/face king gold.png"
}

var _players_grid: GridContainer
var _status_label: Label

func _ready() -> void:
	_build_interface()
	_render_players()

func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("#07101f")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var page := MarginContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("margin_left", 38)
	page.add_theme_constant_override("margin_right", 38)
	page.add_theme_constant_override("margin_top", 28)
	page.add_theme_constant_override("margin_bottom", 28)
	add_child(page)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	page.add_child(layout)

	var title := Label.new()
	title.text = "MULTIGODOT  /  GAME SESSION"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#eaf4ff"))
	layout.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "The host started the match. All connected players have transitioned together."
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", Color("#91a6c1"))
	layout.add_child(subtitle)

	var divider := HSeparator.new()
	layout.add_child(divider)

	var arena := PanelContainer.new()
	arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena.add_theme_stylebox_override("panel", _make_style(Color("#101e33"), Color("#294663"), 18))
	layout.add_child(arena)

	var arena_content := VBoxContainer.new()
	arena_content.add_theme_constant_override("separation", 14)
	arena.add_child(arena_content)

	var arena_title := Label.new()
	arena_title.text = "PLAYER SPAWN PREVIEW"
	arena_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arena_title.add_theme_font_size_override("font_size", 18)
	arena_title.add_theme_color_override("font_color", Color("#55d8ee"))
	arena_content.add_child(arena_title)

	_players_grid = GridContainer.new()
	_players_grid.columns = 4
	_players_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_players_grid.add_theme_constant_override("h_separation", 12)
	_players_grid.add_theme_constant_override("v_separation", 12)
	arena_content.add_child(_players_grid)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_color_override("font_color", Color("#91a6c1"))
	layout.add_child(_status_label)

	var leave_button := Button.new()
	leave_button.text = "LEAVE SESSION"
	leave_button.custom_minimum_size = Vector2(170, 44)
	leave_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	leave_button.pressed.connect(_on_leave_pressed)
	layout.add_child(leave_button)

func _render_players() -> void:
	var roster := NetworkManager.get_game_roster()
	for player in roster:
		var peer_id := int(player.get("peer_id", 0))
		var character_name := str(player.get("character", ""))
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(150, 170)
		card.add_theme_stylebox_override("panel", _make_style(Color("#172a43"), Color("#3a6a87"), 12))
		_players_grid.add_child(card)

		var content := VBoxContainer.new()
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", 8)
		card.add_child(content)

		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(76, 76)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var portrait_path := str(CHARACTER_PORTRAITS.get(character_name, ""))
		if not portrait_path.is_empty() and ResourceLoader.exists(portrait_path):
			portrait.texture = load(portrait_path)
		content.add_child(portrait)

		var player_label := Label.new()
		player_label.text = "HOST" if peer_id == 1 else "PLAYER  %d" % (NetworkManager.get_connected_peer_ids().find(peer_id) + 2)
		player_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		player_label.add_theme_color_override("font_color", Color("#eff7ff"))
		content.add_child(player_label)

		var character_label := Label.new()
		character_label.text = character_name
		character_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		character_label.add_theme_color_override("font_color", Color("#55d8ee"))
		content.add_child(character_label)
	_status_label.text = "%d player(s) spawned in this session." % roster.size()

func _make_style(fill_color: Color, border_color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10
	style.content_margin_top = 10
	style.content_margin_right = 10
	style.content_margin_bottom = 10
	return style

func _on_leave_pressed() -> void:
	NetworkManager.close_session()
	LobbyConfig.reset()
	get_tree().change_scene_to_file("res://Scenes/MainMenu/main.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_leave_pressed()
		get_viewport().set_input_as_handled()
