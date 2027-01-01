extends Control
## LAN lobby browser. UDP discovery finds hosts; ENet performs the actual join.

var _lobby_list: VBoxContainer
var _address_input: LineEdit
var _status: Label
var _refresh_timer: Timer
var _lobbies: Dictionary = {}
var _joining := false

func _ready() -> void:
	_build_ui()
	var result := NetworkManager.start_lobby_browser()
	if result != OK:
		_status.text = "LAN scan could not start (error %d). You can still enter an IP manually." % result
	_refresh_timer = Timer.new()
	_refresh_timer.wait_time = 0.5
	_refresh_timer.timeout.connect(_scan)
	add_child(_refresh_timer)
	_refresh_timer.start()
	NetworkManager.connection_succeeded.connect(_on_join_succeeded)
	NetworkManager.connection_failed.connect(_on_join_failed)

func _exit_tree() -> void:
	if NetworkManager.connection_succeeded.is_connected(_on_join_succeeded):
		NetworkManager.connection_succeeded.disconnect(_on_join_succeeded)
	if NetworkManager.connection_failed.is_connected(_on_join_failed):
		NetworkManager.connection_failed.disconnect(_on_join_failed)
	NetworkManager.stop_lobby_browser()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#091326")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	margin.add_child(page)
	var title := Label.new()
	title.text = "JOIN A LOBBY"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#eaf4ff"))
	page.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Available games on your local network"
	subtitle.add_theme_color_override("font_color", Color("#9aacc2"))
	page.add_child(subtitle)
	var separator := HSeparator.new()
	page.add_child(separator)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	_lobby_list = VBoxContainer.new()
	_lobby_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_lobby_list)
	_status = Label.new()
	_status.text = "Searching for LAN lobbies..."
	_status.add_theme_color_override("font_color", Color("#ffc66d"))
	page.add_child(_status)
	var manual_row := HBoxContainer.new()
	manual_row.add_theme_constant_override("separation", 8)
	page.add_child(manual_row)
	_address_input = LineEdit.new()
	_address_input.placeholder_text = "Host IP address (e.g. 192.168.1.10 or 127.0.0.1)"
	_address_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	manual_row.add_child(_address_input)
	var connect_button := Button.new()
	connect_button.text = "CONNECT BY IP"
	connect_button.pressed.connect(_join_address.bind(""))
	manual_row.add_child(connect_button)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	page.add_child(footer)
	var back := Button.new()
	back.text = "BACK"
	back.custom_minimum_size = Vector2(130, 42)
	back.pressed.connect(_go_back)
	footer.add_child(back)

func _scan() -> void:
	var discovered := NetworkManager.poll_lobbies()
	for lobby in discovered:
		var address := str(lobby.get("address", ""))
		if address.is_empty():
			continue
		var key := "%s:%s" % [address, str(lobby.get("port", NetworkManager.DEFAULT_PORT))]
		_lobbies[key] = lobby
	_render_lobbies()

func _render_lobbies() -> void:
	for child in _lobby_list.get_children():
		child.queue_free()
	if _lobbies.is_empty():
		_status.text = "No LAN lobbies found. Check the firewall or connect by IP."
		return
	_status.text = "%d lobby/lobbies found." % _lobbies.size()
	for key in _lobbies:
		var lobby: Dictionary = _lobbies[key]
		var row := PanelContainer.new()
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		row.add_child(line)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(info)
		var name_label := Label.new()
		name_label.text = str(lobby.get("name", "Unnamed Lobby"))
		name_label.add_theme_font_size_override("font_size", 18)
		name_label.add_theme_color_override("font_color", Color("#eaf4ff"))
		info.add_child(name_label)
		var details := Label.new()
		details.text = "%s  •  %s/%s players" % [str(lobby.get("address", "")), str(lobby.get("players", "?")), str(lobby.get("capacity", "?"))]
		details.add_theme_color_override("font_color", Color("#9aacc2"))
		info.add_child(details)
		var join := Button.new()
		join.text = "JOIN"
		join.pressed.connect(_join_address.bind(str(lobby.get("address", ""))))
		line.add_child(join)
		_lobby_list.add_child(row)

func _join_address(discovered_address: String) -> void:
	if _joining:
		return
	var address := discovered_address if not discovered_address.is_empty() else _address_input.text.strip_edges()
	if address.is_empty():
		_status.text = "Enter the host IP address first."
		return
	_joining = true
	_status.text = "Connecting to %s..." % address
	NetworkManager.stop_lobby_browser()
	var result := NetworkManager.join_host(address)
	if result != OK:
		_joining = false
		_status.text = "Could not start connection (error %d)." % result

func _on_join_succeeded() -> void:
	get_tree().change_scene_to_file("res://Scenes/LobbyRoom/lobby_room.tscn")

func _on_join_failed() -> void:
	_joining = false
	_status.text = "Connection failed or the host disconnected. Check the IP and firewall."

func _go_back() -> void:
	NetworkManager.stop_lobby_browser()
	get_tree().change_scene_to_file("res://Scenes/MainMenu/main.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_go_back()
		get_viewport().set_input_as_handled()
