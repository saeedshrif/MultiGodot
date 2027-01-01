extends Node
## Temporary local lobby configuration.
## The ENet host flow will consume these values in the networking stage.

var lobby_name: String = ""
var allowed_characters: Array[String] = ["Gladiator", "King", "Space", "King Gold"]


func reset() -> void:
	lobby_name = ""
	allowed_characters = ["Gladiator", "King", "Space", "King Gold"]
