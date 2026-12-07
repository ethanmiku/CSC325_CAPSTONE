extends Control
## Title-screen account controls. New Game opens the story intro once an account is linked;
## Continue loads that account's local save.

const STORY_INTRO := "res://maps/story_intro/story_intro.tscn"

@onready var _account_status: Label = %ConnectHint
@onready var _confirmation_code: Label = %ConfirmationCode
@onready var _connect_account: Button = %ConnectAccount
@onready var _manage_api_keys: Button = %ManageApiKeys
@onready var _new_game: Button = %NewGame
@onready var _continue: Button = %Continue
@onready var _open_browser: LinkButton = %OpenBrowser

## Opens a web page. Tests replace it to capture the URL instead of opening a browser.
var open_url: Callable = func(url: String) -> int: return OS.shell_open(url)

var _loading := false

func _ready() -> void:
	_new_game.pressed.connect(_start_new_game)
	_continue.pressed.connect(_continue_game)
	%Settings.pressed.connect($SettingsOverlay.open_settings)
	_connect_account.pressed.connect(_account_action_pressed)
	_manage_api_keys.pressed.connect(_open_account_page)
	_open_browser.pressed.connect(_open_approval_page)
	GameAuth.approval_ready.connect(_open_approval_page)
	GameAuth.status_changed.connect(_update_account_controls)
	_update_account_controls()


func _account_action_pressed() -> void:
	if GameAuth.is_connecting() or not GameAuth.access_token().is_empty():
		GameAuth.disconnect_account()
	else:
		GameAuth.start_link()


func _start_new_game() -> void:
	# A second tap during the fade must not reset the new playthrough again.
	if RoomTransition.is_busy():
		return
	# The token may have expired since the button was enabled.
	if GameAuth.access_token().is_empty():
		_update_account_controls()
		return
	if SaveGame.reset_for_new_game() != OK:
		return
	RoomTransition.go_to(STORY_INTRO, "")


func _continue_game() -> void:
	# Ignore repeat taps while the saved room loads.
	if _loading or RoomTransition.is_busy() or not _can_continue():
		_update_account_controls()
		return
	_loading = true
	var error: String = await SaveGame.load_saved_game()
	_loading = false
	# On success the title screen is gone; on failure it stays and shows why.
	if not error.is_empty() and is_inside_tree():
		_update_account_controls()
		_account_status.text = error


func _can_continue() -> bool:
	return not GameAuth.access_token().is_empty() and SaveGame.has_save()


func _open_approval_page() -> void:
	GameAuth.open_approval_page(open_url)


func _open_account_page() -> void:
	if GameAuth.access_token().is_empty():
		return
	if open_url.call(GameAuth.account_page_url()) != OK:
		_account_status.text = "Could not open the account website."


func _update_account_controls() -> void:
	var connected := not GameAuth.access_token().is_empty()
	var code := GameAuth.confirmation_code
	_account_status.text = GameAuth.status_message
	_confirmation_code.text = code
	_confirmation_code.visible = not code.is_empty()
	_open_browser.visible = _confirmation_code.visible
	for button in [_new_game, _manage_api_keys]:
		_set_enabled(button, connected)
	_set_enabled(_continue, connected and SaveGame.has_save())
	if GameAuth.is_connecting():
		_connect_account.text = "Cancel"
	elif connected:
		_connect_account.text = "Disconnect"
	else:
		_connect_account.text = "Connect Account"


func _set_enabled(button: Button, enabled: bool) -> void:
	button.disabled = not enabled
	button.modulate.a = 1.0 if enabled else 0.45
