extends Control
## Preview wiring: gameplay routing belongs to the host game.
signal menu_requested(action: String)

const SIGNUP_PATH := "/accounts/signup/"
const ACCOUNT_PATH := "/accounts/"

## Opens a web page. Tests replace it to capture the URL instead of opening a browser.
var open_url: Callable = func(url: String) -> void: OS.shell_open(url)

func _ready() -> void:
	for button in [%NewGame, %Continue]:
		button.pressed.connect(func(): menu_requested.emit(button.text))
	%Settings.pressed.connect($SettingsOverlay.open_settings)
	%ConnectAccount.pressed.connect(func(): open_url.call(account_url(SIGNUP_PATH)))
	%ManageApiKeys.pressed.connect(func(): open_url.call(account_url(ACCOUNT_PATH)))

## Account pages live on the same site as the dialogue backend (game/config/backend.json).
func account_url(path: String) -> String:
	return ClaudeDialogue.base_url + path
