extends Control
## Main menu controller for MultiGodot.

@onready var create_lobby_button: Button = $MenuCenter/MenuLayout/HostButton
@onready var join_lobby_button: Button = $MenuCenter/MenuLayout/JoinButton
@onready var exit_button: Button = $MenuCenter/MenuLayout/ExitButton

func _ready() -> void:
	create_lobby_button.pressed.connect(_on_create_lobby_pressed)
	join_lobby_button.pressed.connect(_on_join_lobby_pressed)
	exit_button.pressed.connect(_on_exit_pressed)

func _on_create_lobby_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/CharacterSelection/host_setup.tscn")

func _on_join_lobby_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/LobbyBrowser/lobby_browser.tscn")

func _on_exit_pressed() -> void:
	get_tree().quit()
