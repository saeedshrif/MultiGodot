extends Control
## Local lobby-room prototype. ENet synchronization will be added in the networking stage.

const MAX_PLAYERS := 8
const CHARACTER_PORTRAITS := {
	"Gladiator": "res://Assets/Characters/Gladiator/face gladiator.png",
	"King": "res://Assets/Characters/King/Face King.png",
	"Space": "res://Assets/Characters/Space/face space.png",
	"King Gold": "res://Assets/Characters/KingGold/face king gold.png"
}

var _status_label: Label
var _start_button: Button


func _ready() -> void:
	_build_interface()


func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("#091326")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var page := MarginContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("margin_left", 48)
	page.add_theme_constant_override("margin_top", 32)
	page.add_theme_constant_override("margin_right", 48)
	page.add_theme_constant_override("margin_bottom", 32)
	add_child(page)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 18)
	page.add_child(layout)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	layout.add_child(header)

	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation", 5)
	header.add_child(heading)

	var title := Label.new()
	title.text = "LOBBY ROOM"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("#eaf4ff"))
	heading.add_child(title)

	var lobby_title := Label.new()
	lobby_title.text = LobbyConfig.lobby_name if not LobbyConfig.lobby_name.is_empty() else "Unnamed Lobby"
	lobby_title.add_theme_font_size_override("font_size", 18)
	lobby_title.add_theme_color_override("font_color", Color("#55d8ee"))
	heading.add_child(lobby_title)

	var count_label := Label.new()
	count_label.text = "1 / %d PLAYERS" % MAX_PLAYERS
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_label.add_theme_font_size_override("font_size", 16)
	count_label.add_theme_color_override("font_color", Color("#b8c8dc"))
	header.add_child(count_label)

	var separator := HSeparator.new()
	separator.add_theme_color_override("separator", Color("#263b59"))
	layout.add_child(separator)

	var description := Label.new()
	description.text = "Waiting for players to join. The lobby owner can start the match."
	description.add_theme_color_override("font_color", Color("#9aacc2"))
	description.add_theme_font_size_override("font_size", 15)
	layout.add_child(description)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	layout.add_child(grid)

	for player_index in range(MAX_PLAYERS):
		grid.add_child(_create_player_slot(player_index))

	_status_label = Label.new()
	_status_label.custom_minimum_size.y = 24
	_status_label.add_theme_color_override("font_color", Color("#ffc66d"))
	_status_label.add_theme_font_size_override("font_size", 14)
	layout.add_child(_status_label)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 12)
	layout.add_child(footer)

	var leave_button := Button.new()
	leave_button.text = "LEAVE LOBBY"
	leave_button.custom_minimum_size = Vector2(170, 48)
	leave_button.pressed.connect(_on_leave_pressed)
	footer.add_child(leave_button)

	_start_button = Button.new()
	_start_button.text = "START GAME"
	_start_button.custom_minimum_size = Vector2(190, 48)
	_start_button.add_theme_color_override("font_color", Color("#06202b"))
	_start_button.add_theme_stylebox_override("normal", _make_style(Color("#55d8ee"), Color("#55d8ee"), 10))
	_start_button.add_theme_stylebox_override("hover", _make_style(Color("#83e8f5"), Color("#83e8f5"), 10))
	_start_button.pressed.connect(_on_start_pressed)
	footer.add_child(_start_button)


func _create_player_slot(player_index: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 190)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		_make_style(Color("#14243b") if player_index == 0 else Color("#101d31"),
			Color("#347f9b") if player_index == 0 else Color("#263b59"), 12)
	)

	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 8)
	card.add_child(content)

	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(76, 76)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	if player_index == 0:
		var selected_character: String = "Gladiator"
		if not LobbyConfig.allowed_characters.is_empty():
			selected_character = LobbyConfig.allowed_characters[0]
		var portrait_path: String = CHARACTER_PORTRAITS.get(selected_character, "")
		if not portrait_path.is_empty() and ResourceLoader.exists(portrait_path):
			portrait.texture = load(portrait_path)
	content.add_child(portrait)

	var player_name := Label.new()
	player_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_name.add_theme_font_size_override("font_size", 17)
	player_name.add_theme_color_override("font_color", Color("#eff7ff"))
	if player_index == 0:
		player_name.text = "YOU  •  HOST"
	else:
		player_name.text = "PLAYER %d" % (player_index + 1)
	content.add_child(player_name)

	var player_status := Label.new()
	player_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_status.add_theme_font_size_override("font_size", 13)
	if player_index == 0:
		player_status.text = "Ready"
		player_status.add_theme_color_override("font_color", Color("#63dfa5"))
	else:
		player_status.text = "Waiting for player..."
		player_status.add_theme_color_override("font_color", Color("#8193aa"))
	content.add_child(player_status)

	return card


func _make_style(fill_color: Color, border_color: Color, corner_radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(corner_radius)
	style.content_margin_left = 12
	style.content_margin_top = 12
	style.content_margin_right = 12
	style.content_margin_bottom = 12
	return style


func _on_start_pressed() -> void:
	_status_label.text = "Lobby is ready. The gameplay scene will be connected in the next stage."
	_start_button.disabled = true


func _on_leave_pressed() -> void:
	LobbyConfig.reset()
	get_tree().change_scene_to_file("res://Scenes/MainMenu/main.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_leave_pressed()
		get_viewport().set_input_as_handled()
