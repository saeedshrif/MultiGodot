extends Control
## ENet lobby room. Slot updates are driven by the multiplayer peer list.

const MAX_PLAYERS := 8
const CHARACTER_PORTRAITS := {
	"Gladiator": "res://Assets/Characters/Gladiator/face gladiator.png",
	"King": "res://Assets/Characters/King/Face King.png",
	"Space": "res://Assets/Characters/Space/face space.png",
	"King Gold": "res://Assets/Characters/KingGold/face king gold.png"
}

var _status_label: Label
var _start_button: Button
var _count_label: Label
var _lobby_title_label: Label
var _character_option: OptionButton
var _slot_name_labels: Array[Label] = []
var _slot_status_labels: Array[Label] = []
var _slot_portraits: Array[TextureRect] = []


func _ready() -> void:
	_build_interface()
	NetworkManager.player_list_changed.connect(_refresh_slots)
	NetworkManager.lobby_info_received.connect(_on_lobby_info_received)
	NetworkManager.lobby_roster_changed.connect(_refresh_slots)
	NetworkManager.lobby_selection_changed.connect(_refresh_slots)
	_refresh_slots()


func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("#091326")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var page := MarginContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("margin_left", 24)
	page.add_theme_constant_override("margin_top", 18)
	page.add_theme_constant_override("margin_right", 24)
	page.add_theme_constant_override("margin_bottom", 18)
	add_child(page)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	page.add_child(layout)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	layout.add_child(header)

	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation", 3)
	header.add_child(heading)

	var title := Label.new()
	title.text = "LOBBY ROOM"
	title.add_theme_font_size_override("font_size", 29)
	title.add_theme_color_override("font_color", Color("#eaf4ff"))
	heading.add_child(title)

	_lobby_title_label = Label.new()
	_lobby_title_label.text = LobbyConfig.lobby_name if not LobbyConfig.lobby_name.is_empty() else "Unnamed Lobby"
	_lobby_title_label.add_theme_font_size_override("font_size", 17)
	_lobby_title_label.add_theme_color_override("font_color", Color("#55d8ee"))
	heading.add_child(_lobby_title_label)

	_count_label = Label.new()
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count_label.add_theme_font_size_override("font_size", 15)
	_count_label.add_theme_color_override("font_color", Color("#b8c8dc"))
	header.add_child(_count_label)

	var separator := HSeparator.new()
	separator.add_theme_color_override("separator", Color("#263b59"))
	layout.add_child(separator)

	var description := Label.new()
	description.text = "Waiting for players to join. The lobby owner can start the match."
	description.add_theme_color_override("font_color", Color("#9aacc2"))
	description.add_theme_font_size_override("font_size", 14)
	layout.add_child(description)

	var selection_row := HBoxContainer.new()
	selection_row.add_theme_constant_override("separation", 10)
	layout.add_child(selection_row)
	var selection_label := Label.new()
	selection_label.text = "YOUR CHARACTER"
	selection_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	selection_row.add_child(selection_label)
	_character_option = OptionButton.new()
	_character_option.custom_minimum_size = Vector2(210, 36)
	_character_option.item_selected.connect(_on_character_selected)
	selection_row.add_child(_character_option)
	_refresh_character_options()

	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	layout.add_child(grid)

	for player_index in range(MAX_PLAYERS):
		grid.add_child(_create_player_slot(player_index))

	_status_label = Label.new()
	_status_label.custom_minimum_size.y = 20
	_status_label.add_theme_color_override("font_color", Color("#ffc66d"))
	_status_label.add_theme_font_size_override("font_size", 13)
	layout.add_child(_status_label)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 10)
	layout.add_child(footer)

	var leave_button := Button.new()
	leave_button.text = "LEAVE LOBBY"
	leave_button.custom_minimum_size = Vector2(160, 44)
	leave_button.pressed.connect(_on_leave_pressed)
	footer.add_child(leave_button)

	_start_button = Button.new()
	_start_button.text = "START GAME"
	_start_button.custom_minimum_size = Vector2(180, 44)
	_start_button.add_theme_color_override("font_color", Color("#06202b"))
	_start_button.add_theme_stylebox_override("normal", _make_style(Color("#55d8ee"), Color("#55d8ee"), 10))
	_start_button.add_theme_stylebox_override("hover", _make_style(Color("#83e8f5"), Color("#83e8f5"), 10))
	_start_button.pressed.connect(_on_start_pressed)
	footer.add_child(_start_button)


func _create_player_slot(player_index: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 142)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		_make_style(Color("#14243b") if player_index == 0 else Color("#101d31"),
			Color("#347f9b") if player_index == 0 else Color("#263b59"), 12)
	)

	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 5)
	card.add_child(content)

	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(60, 60)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if player_index == 0 and not LobbyConfig.allowed_characters.is_empty():
		var selected_character: String = LobbyConfig.allowed_characters[0]
		var portrait_path: String = CHARACTER_PORTRAITS.get(selected_character, "")
		if not portrait_path.is_empty() and ResourceLoader.exists(portrait_path):
			portrait.texture = load(portrait_path)
	content.add_child(portrait)
	_slot_portraits.append(portrait)

	var player_name := Label.new()
	player_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_name.add_theme_font_size_override("font_size", 15)
	player_name.add_theme_color_override("font_color", Color("#eff7ff"))
	player_name.text = "YOU  •  HOST" if player_index == 0 else "PLAYER %d" % (player_index + 1)
	content.add_child(player_name)
	_slot_name_labels.append(player_name)

	var player_status := Label.new()
	player_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_status.add_theme_font_size_override("font_size", 12)
	player_status.add_theme_color_override("font_color", Color("#63dfa5") if player_index == 0 else Color("#8193aa"))
	player_status.text = "Ready" if player_index == 0 else "Waiting for player..."
	content.add_child(player_status)
	_slot_status_labels.append(player_status)
	return card


func _refresh_character_options() -> void:
	if _character_option == null:
		return
	_character_option.clear()
	for character_name in LobbyConfig.allowed_characters:
		_character_option.add_item(character_name)
	if _character_option.item_count == 0:
		_character_option.disabled = true
		return
	_character_option.disabled = false
	var local_id := multiplayer.get_unique_id()
	var current := str(NetworkManager.selected_characters_by_peer.get(local_id, LobbyConfig.allowed_characters[0]))
	var index := LobbyConfig.allowed_characters.find(current)
	if index < 0:
		index = 0
	_character_option.select(index)
	NetworkManager.set_local_character_selection(LobbyConfig.allowed_characters[index])

func _on_character_selected(index: int) -> void:
	if index >= 0 and index < LobbyConfig.allowed_characters.size():
		NetworkManager.set_local_character_selection(LobbyConfig.allowed_characters[index])

func _on_lobby_info_received() -> void:
	_refresh_character_options()
	if _lobby_title_label != null:
		_lobby_title_label.text = LobbyConfig.lobby_name if not LobbyConfig.lobby_name.is_empty() else "Unnamed Lobby"


func _refresh_slots() -> void:
	if not is_inside_tree() or _count_label == null:
		return
	var peer_ids := NetworkManager.get_connected_peer_ids()
	var player_count := NetworkManager.get_player_count()
	var local_slot := NetworkManager.get_local_lobby_slot()
	_count_label.text = "%d / %d PLAYERS" % [player_count, MAX_PLAYERS]
	for slot_index in range(MAX_PLAYERS):
		if slot_index == 0:
			_slot_name_labels[slot_index].text = "YOU  •  HOST" if NetworkManager.is_host else "HOST"
			var host_character := str(NetworkManager.selected_characters_by_peer.get(1, ""))
			_slot_status_labels[slot_index].text = host_character if not host_character.is_empty() else "Owner  •  Ready"
			var host_portrait_path := str(CHARACTER_PORTRAITS.get(host_character, ""))
			_slot_portraits[slot_index].texture = load(host_portrait_path) if not host_portrait_path.is_empty() and ResourceLoader.exists(host_portrait_path) else null
		elif slot_index - 1 < peer_ids.size():
			var peer_id: int = peer_ids[slot_index - 1]
			var is_local_player := not NetworkManager.is_host and slot_index == local_slot
			_slot_name_labels[slot_index].text = "YOU  •  PLAYER %d" % (slot_index + 1) if is_local_player else "PLAYER %d" % (slot_index + 1)
			var player_character := str(NetworkManager.selected_characters_by_peer.get(peer_id, ""))
			_slot_status_labels[slot_index].text = player_character if not player_character.is_empty() else "Choosing character..."
			var player_portrait_path := str(CHARACTER_PORTRAITS.get(player_character, ""))
			_slot_portraits[slot_index].texture = load(player_portrait_path) if not player_portrait_path.is_empty() and ResourceLoader.exists(player_portrait_path) else null
		else:
			_slot_name_labels[slot_index].text = "PLAYER %d" % (slot_index + 1)
			_slot_status_labels[slot_index].text = "Waiting for player..."
			_slot_portraits[slot_index].texture = null
	_start_button.visible = NetworkManager.is_host
	_start_button.disabled = not NetworkManager.is_host

func _make_style(fill_color: Color, border_color: Color, corner_radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(corner_radius)
	style.content_margin_left = 8
	style.content_margin_top = 8
	style.content_margin_right = 8
	style.content_margin_bottom = 8
	return style


func _on_start_pressed() -> void:
	if not NetworkManager.is_host:
		return
	_status_label.text = "Starting match for all connected players..."
	_start_button.disabled = true
	NetworkManager.request_game_start()


func _on_leave_pressed() -> void:
	NetworkManager.close_session()
	LobbyConfig.reset()
	get_tree().change_scene_to_file("res://Scenes/MainMenu/main.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_leave_pressed()
		get_viewport().set_input_as_handled()
