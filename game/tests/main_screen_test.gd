extends Node
# Checks the start screen: centered title and buttons, account links and Settings.
#   godot --headless --path game res://tests/main_screen_test.tscn

const SITE := "https://blackwood.mozzydash.com"
const ORDER := ["New Game", "Continue", "Connect Account", "Manage API Keys", "Settings"]

var _failures := 0

func _ready() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

func _run() -> void:
	# Keep the test alive while the main screen replaces the current scene.
	get_tree().current_scene = null
	if get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		get_tree().quit(1)
		return
	await get_tree().scene_changed
	await get_tree().process_frame
	await get_tree().process_frame
	var screen: Control = get_tree().current_scene

	_check(screen.find_child("Subtitle", true, false) == null, "the murder mystery subtitle is still shown")
	_check(screen.get_node("Center").find_children("*", "LineEdit", true, false).is_empty(), "the main screen should have no text fields")

	var buttons: Array[Button] = []
	for child in screen.get_node("%Buttons").get_children():
		if child is Button:
			buttons.append(child)
	var labels := buttons.map(func(b: Button) -> String: return b.text)
	_check(labels == ORDER, "button order is %s" % [labels])

	# The default backend config points the links at the account site. Manage API Keys
	# is disabled until sign-in, but its link is still wired for when it is enabled.
	var opened: Array[String] = []
	screen.open_url = func(url: String) -> void: opened.append(url)
	(screen.get_node("%ConnectAccount") as Button).pressed.emit()
	(screen.get_node("%ManageApiKeys") as Button).pressed.emit()
	_check(opened == [SITE + "/accounts/signup/", SITE + "/accounts/"], "account links opened %s" % [opened])

	var settings: Button = screen.get_node("%Settings")
	for locked in ["%NewGame", "%Continue", "%ManageApiKeys"]:
		var button: Button = screen.get_node(locked)
		_check(button.disabled and button.modulate.a < 1.0, "%s should be greyed out until sign-in" % button.text)
	_check(not screen.get_node("%ConnectAccount").disabled, "Connect Account should be enabled")

	# A teal hint above New Game says an account is needed to play.
	var hint: Label = screen.get_node("%ConnectHint")
	_check(hint.is_visible_in_tree() and hint.text == "CONNECT AN ACCOUNT TO PLAY", "the connect-account hint is missing")
	_check(hint.get_theme_color("font_color").is_equal_approx(Color(0.2, 0.678, 0.62)), "the hint should be teal")
	var new_game_top: float = screen.get_node("%NewGame").global_position.y
	_check(hint.get_global_rect().end.y <= new_game_top and new_game_top - hint.get_global_rect().end.y <= 24.0,
		"the hint should sit just above New Game")
	_check(not settings.disabled, "Settings should be enabled")

	# The title and every button share the screen's vertical center line.
	var center_x: float = screen.get_viewport_rect().size.x / 2.0
	var title: Control = screen.find_child("Title", true, false)
	_check(absf(title.get_global_rect().get_center().x - center_x) <= 2.0, "the title is not centered")
	_check(absf(hint.get_global_rect().get_center().x - center_x) <= 2.0, "the hint is not centered")
	for button in buttons:
		var rect := button.get_global_rect()
		_check(absf(rect.get_center().x - center_x) <= 2.0, "%s is not centered" % button.text)
		_check(rect.size == buttons[0].size, "%s is a different size" % button.text)
		_check(rect.size.y >= 48.0, "%s is too small" % button.text)
	_check(buttons[0].global_position.y >= title.get_global_rect().end.y, "the buttons should sit below the title")

	# Settings opens the shared settings overlay and the overlay's button closes it.
	var overlay := screen.get_node("SettingsOverlay")
	var close_button: Button = overlay.get_node("SettingsButton")
	_check(not close_button.visible, "the overlay's Settings button should be hidden while closed")
	settings.pressed.emit()
	_check(overlay.is_open() and get_tree().paused, "Settings should open the menu and pause")
	_check(close_button.visible and close_button.text == "Close Settings", "the close button should show while open")
	close_button.pressed.emit()
	_check(not overlay.is_open() and not get_tree().paused, "Close Settings should close the menu")
	_check(not close_button.visible, "the overlay's button should hide again after closing")

	if _failures > 0:
		get_tree().quit(1)
		return
	print("Main screen checks passed")
	get_tree().quit(0)
