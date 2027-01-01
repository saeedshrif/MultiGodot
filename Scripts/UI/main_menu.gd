extends Control
## Main menu controller for MultiGodot.
## Lobby networking and scene transitions are intentionally kept for the next implementation stage.

@onready var create_lobby_button: Button = $MenuCenter/MenuLayout/HostButton
@onready var join_lobby_button: Button = $MenuCenter/MenuLayout/JoinButton
@onready var exit_button: Button = $MenuCenter/MenuLayout/ExitButton

var _create_dialog: ConfirmationDialog
var _lobby_name_input: LineEdit
var _information_dialog: AcceptDialog


func _ready() -> void:
	create_lobby_button.pressed.connect(_on_create_lobby_pressed)
	join_lobby_button.pressed.connect(_on_join_lobby_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	_setup_dialogs()


func _setup_dialogs() -> void:
	_create_dialog = ConfirmationDialog.new()
	_create_dialog.title = "CREATE LOBBY"
	_create_dialog.dialog_text = "Choose a name for your lobby."
	_create_dialog.ok_button_text = "CONTINUE"
	_create_dialog.min_size = Vector2i(420, 170)
	add_child(_create_dialog)

	_lobby_name_input = LineEdit.new()
	_lobby_name_input.placeholder_text = "Enter lobby name"
	_lobby_name_input.max_length = 32
	_lobby_name_input.custom_minimum_size = Vector2(360, 42)
	_create_dialog.add_child(_lobby_name_input)
	_create_dialog.confirmed.connect(_on_create_lobby_confirmed)
	_create_dialog.about_to_popup.connect(_on_create_dialog_opening)

	_information_dialog = AcceptDialog.new()
	_information_dialog.title = "MULTIGODOT"
	_information_dialog.dialog_text = ""
	_information_dialog.min_size = Vector2i(420, 150)
	add_child(_information_dialog)


func _on_create_dialog_opening() -> void:
	_lobby_name_input.clear()


func _on_create_lobby_pressed() -> void:
	_create_dialog.popup_centered()


func _on_create_lobby_confirmed() -> void:
	var lobby_name := _lobby_name_input.text.strip_edges()
	if lobby_name.is_empty():
		_information_dialog.dialog_text = "Please enter a lobby name before continuing."
		_information_dialog.popup_centered()
		return

	# The next stage will pass this name to the lobby setup and ENet host flow.
	print("Lobby name selected: ", lobby_name)
	_information_dialog.dialog_text = "Lobby name saved: %s\nThe lobby setup and character selection screen will be connected in the next stage." % lobby_name
	_information_dialog.popup_centered()


func _on_join_lobby_pressed() -> void:
	_information_dialog.dialog_text = "The lobby browser will appear here once the lobby directory and network discovery are implemented."
	_information_dialog.popup_centered()


func _on_exit_pressed() -> void:
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _create_dialog.visible:
			_create_dialog.hide()
		elif _information_dialog.visible:
			_information_dialog.hide()
			get_viewport().set_input_as_handled()
