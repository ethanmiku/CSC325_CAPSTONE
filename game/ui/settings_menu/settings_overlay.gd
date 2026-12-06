extends CanvasLayer

## False hides the Settings button while the menu is closed, for screens that open
## the menu from their own button. The button still shows "Close Settings" when open.
@export var show_button_when_closed := true

@onready var _menu = $SettingsMenu
@onready var _backdrop: ColorRect = $Backdrop
@onready var _button: Button = $SettingsButton

func _ready() -> void:
	_button.pressed.connect(_toggle_settings)
	_button.visible = show_button_when_closed

## Opens the menu. Returns false when it is already open or can't open yet.
func open_settings() -> bool:
	return not _menu.visible and _toggle_settings()

func is_open() -> bool:
	return _menu.visible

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
	_button.visible = opening or show_button_when_closed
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
