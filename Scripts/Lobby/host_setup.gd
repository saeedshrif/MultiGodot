extends Control
## Host lobby setup screen. Stores the host's choices locally for the next stage.

@onready var lobby_name_input: LineEdit = $MainLayout/ContentPanel/ContentMargin/Content/NameSection/LobbyNameInput
@onready var gladiator_toggle: CheckButton = $MainLayout/ContentPanel/ContentMargin/Content/CharactersSection/CharacterGrid/GladiatorCard/CardContent/CharacterToggle
@onready var king_toggle: CheckButton = $MainLayout/ContentPanel/ContentMargin/Content/CharactersSection/CharacterGrid/KingCard/CardContent/CharacterToggle
@onready var space_toggle: CheckButton = $MainLayout/ContentPanel/ContentMargin/Content/CharactersSection/CharacterGrid/SpaceCard/CardContent/CharacterToggle
@onready var king_gold_toggle: CheckButton = $MainLayout/ContentPanel/ContentMargin/Content/CharactersSection/CharacterGrid/KingGoldCard/CardContent/CharacterToggle
@onready var status_label: Label = $MainLayout/StatusLabel


func _ready() -> void:
	LobbyConfig.reset()
	lobby_name_input.grab_focus()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/MainMenu/main.tscn")


func _on_create_lobby_pressed() -> void:
	var lobby_name := lobby_name_input.text.strip_edges()
	if lobby_name.is_empty():
		_show_status("Please enter a lobby name.")
		lobby_name_input.grab_focus()
		return

	var selected_characters: Array[String] = []
	if gladiator_toggle.button_pressed:
		selected_characters.append("Gladiator")
	if king_toggle.button_pressed:
		selected_characters.append("King")
	if space_toggle.button_pressed:
		selected_characters.append("Space")
	if king_gold_toggle.button_pressed:
		selected_characters.append("King Gold")

	if selected_characters.is_empty():
		_show_status("Enable at least one character for this lobby.")
		return

	LobbyConfig.lobby_name = lobby_name
	LobbyConfig.allowed_characters = selected_characters
	var network_result: Error = NetworkManager.create_host()
	if network_result != OK:
		_show_status("Could not start the LAN host (error %d). Try another port or check your firewall." % network_result)
		return
	get_tree().change_scene_to_file("res://Scenes/LobbyRoom/lobby_room.tscn")


func _show_status(message: String) -> void:
	status_label.text = message


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_back_pressed()
		get_viewport().set_input_as_handled()
