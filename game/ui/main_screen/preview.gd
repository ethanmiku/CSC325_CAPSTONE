extends Control
## Title-screen account controls. Gameplay routing uses menu_requested.
signal menu_requested(action: String)

@onready var _account_status: Label = %ConnectHint
@onready var _confirmation_code: Label = %ConfirmationCode
@onready var _connect_account: Button = %ConnectAccount
@onready var _manage_api_keys: Button = %ManageApiKeys
@onready var _open_browser: LinkButton = %OpenBrowser

## Opens a web page. Tests replace it to capture the URL instead of opening a browser.
var open_url: Callable = func(url: String) -> int: return OS.shell_open(url)

func _ready() -> void:
	for button in [%NewGame, %Continue]:
		button.pressed.connect(func(): menu_requested.emit(button.text))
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
	_manage_api_keys.disabled = not connected
	_manage_api_keys.modulate.a = 1.0 if connected else 0.45
	if GameAuth.is_connecting():
		_connect_account.text = "Cancel"
	elif connected:
		_connect_account.text = "Disconnect"
	else:
		_connect_account.text = "Connect Account"
