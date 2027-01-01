extends Control
## Main menu controller for MultiGodot.

@onready var create_lobby_button: Button = $MenuCenter/MenuLayout/HostButton
@onready var join_lobby_button: Button = $MenuCenter/MenuLayout/JoinButton
@onready var exit_button: Button = $MenuCenter/MenuLayout/ExitButton

var _information_dialog: AcceptDialog


func _ready() -> void:
	create_lobby_button.pressed.connect(_on_create_lobby_pressed)
	join_lobby_button.pressed.connect(_on_join_lobby_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	_information_dialog = AcceptDialog.new()
	_information_dialog.title = "MULTIGODOT"
	_information_dialog.min_size = Vector2i(420, 150)
	add_child(_information_dialog)


func _on_create_lobby_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/CharacterSelection/host_setup.tscn")


func _on_join_lobby_pressed() -> void:
	_information_dialog.dialog_text = "The lobby browser will appear here once LAN discovery and the online lobby directory are implemented."
	_information_dialog.popup_centered()


func _on_exit_pressed() -> void:
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _information_dialog.visible:
		_information_dialog.hide()
		get_viewport().set_input_as_handled()
