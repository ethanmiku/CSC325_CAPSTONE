extends CanvasLayer

@onready var _menu = $SettingsMenu
@onready var _backdrop: ColorRect = $Backdrop
@onready var _button: Button = $SettingsButton

func _ready() -> void:
	_button.pressed.connect(_toggle_settings)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if _toggle_settings():
			get_viewport().set_input_as_handled()

func _toggle_settings() -> bool:
	var opening: bool = not _menu.visible
	if opening and (get_tree().paused or RoomTransition.is_busy()):
		return false

	get_tree().call_group("touch_controls", "set_enabled", not opening, &"settings")
	if opening:
		# Clear any held movement, including a joystick drag interrupted by the menu.
		for action in ["left", "right", "up", "down"]:
			Input.action_release(action)

	_menu.visible = opening
	_backdrop.visible = opening
	_button.text = "Close Settings" if opening else "Settings"
	get_tree().paused = opening
	if opening:
		_button.grab_focus()
	else:
		_button.release_focus()
		_menu.test_sfx_player.stop()
	return true

func _exit_tree() -> void:
	if is_instance_valid(_menu) and _menu.visible:
		get_tree().call_group("touch_controls", "set_enabled", true, &"settings")
		get_tree().paused = false
