extends CanvasLayer

## False hides the Settings button while the menu is closed, for screens that open
## the menu from their own button. The button still shows "Close Settings" when open.
@export var show_button_when_closed := true
@export var dev_console_enabled := false
## Rooms set this. It shows Save Game and Log Out, and turns Quit Game into Quit to Title.
@export var in_game := false

const TITLE_SCREEN := "res://ui/main_screen/main_screen_preview.tscn"

@onready var _menu = $SettingsMenu
@onready var _console = $DevConsolePanel
@onready var _backdrop: ColorRect = $Backdrop
@onready var _button: Button = $SettingsButton

func _ready() -> void:
	_button.pressed.connect(_toggle_settings)
	_button.visible = show_button_when_closed
	_menu.set_in_game(in_game)
	_menu.leave_requested.connect(_leave_to_title)
	if dev_console_enabled:
		_menu.dev_console_button.pressed.connect(_open_console)
		_console.back_pressed.connect(_close_console)
		DevConsole.access_changed.connect(_refresh_console_access)
		_refresh_console_access()

## Opens the menu. Returns false when it is already open or can't open yet.
func open_settings() -> bool:
	return not is_open() and _toggle_settings()

func is_open() -> bool:
	return _backdrop.visible

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if _console.visible:
			_close_console()
			get_viewport().set_input_as_handled()
		elif _toggle_settings():
			get_viewport().set_input_as_handled()

func _toggle_settings() -> bool:
	var opening := not is_open()
	if opening and (get_tree().paused or RoomTransition.is_busy()):
		return false

	get_tree().call_group("touch_controls", "set_enabled", not opening, &"settings")
	if opening:
		# Clear any held movement, including a joystick drag interrupted by the menu.
		for action in ["left", "right", "up", "down"]:
			Input.action_release(action)

	_menu.visible = opening
	_console.hide()
	_backdrop.visible = opening
	_button.text = "Close Settings" if opening else "Settings"
	_button.visible = opening or show_button_when_closed
	get_tree().paused = opening
	if opening:
		_button.grab_focus()
		if dev_console_enabled:
			_refresh_console_access()
			DevConsole.refresh_access()
	else:
		_button.release_focus()
	return true

func _open_console() -> void:
	if _menu.visible and DevConsole.has_access():
		_menu.hide()
		_console.open()

func _close_console() -> void:
	_console.hide()
	_menu.show()
	if _menu.dev_console_button.visible:
		_menu.dev_console_button.grab_focus()
	else:
		_button.grab_focus()

func _refresh_console_access() -> void:
	var allowed := DevConsole.has_access()
	_menu.dev_console_button.visible = allowed
	if not allowed:
		_console.clear_input()
		if _console.visible:
			_close_console()

func _leave_to_title(log_out: bool) -> void:
	if RoomTransition.is_busy():
		return
	# Close first so the tree unpauses and touch controls are released before the scene changes.
	if is_open():
		_toggle_settings()
	if log_out:
		GameAuth.disconnect_account()
	RoomTransition.go_to(TITLE_SCREEN, "")


func _exit_tree() -> void:
	if is_instance_valid(_backdrop) and is_open():
		get_tree().call_group("touch_controls", "set_enabled", true, &"settings")
		get_tree().paused = false
