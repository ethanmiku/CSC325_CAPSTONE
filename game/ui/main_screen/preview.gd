extends Control
## Preview wiring: gameplay routing belongs to the host game.
signal menu_requested(action: String)

func _ready() -> void:
	for button in [$NewGame, $Continue, $Settings]:
		button.pressed.connect(func(): menu_requested.emit(button.text))
