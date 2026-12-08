extends Node
## Links a browser account to this game and restores a protected session when supported.

signal status_changed
signal approval_ready

const JSON_HEADERS := ["Content-Type: application/json", "Accept: application/json"]
const LOOPBACK_URL := "^http://(127\\.0\\.0\\.1|localhost)(:[0-9]+)?(/[^?#]*)?$"
const CREDENTIAL_LENGTH := 43
const CONFIG_PATH := "res://config/backend.json"
const BASE_URL_ENV := "BLACKWOOD_BACKEND_URL"
const APPROVAL_INSTRUCTIONS := "Enter this code in the browser."

const SessionStore = preload("res://services/game_auth/session_store.gd")
const WindowsSessionStore = preload("res://services/game_auth/windows_session_store.gd")
const MAX_SESSION_MS := 12 * 60 * 60 * 1000

enum RequestStage { IDLE, STARTING, POLLING }

var confirmation_code := ""
var status_message := "Not connected."

var _base_url := ""
var _session_store: SessionStore
var _http: HTTPRequest
var _stage := RequestStage.IDLE
var _approval_path := ""
var _poll_path := ""
var _poll_secret := ""
var _poll_interval_ms := 0
var _next_poll_ms := 0
var _link_expires_ms := 0
var _token := ""
var _token_expires_ms := 0
var _token_expires_unix_ms := 0
# Kept through token expiry so local saving keeps working; cleared on disconnect.
var _account_id := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_base_url = _resolve_backend_url()
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	_http.max_redirects = 0
	_http.request_completed.connect(_request_completed)
	add_child(_http)
	if OS.has_feature("windows") and DisplayServer.get_name() != "headless":
		_session_store = WindowsSessionStore.new("user://game-session.dat")
	elif OS.has_feature("android"):
		_session_store = preload("res://services/game_auth/android_session_store.gd").create_store()
	if _session_store != null:
		_restore_session()


func backend_url() -> String:
	return _base_url


func _resolve_backend_url() -> String:
	var url := OS.get_environment(BASE_URL_ENV).strip_edges()
	if url.is_empty():
		var config: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
		if config is Dictionary and config.get("base_url") is String:
			url = config["base_url"].strip_edges()
	if url.is_empty():
		push_error("No backend URL: set \"base_url\" in %s or %s." % [CONFIG_PATH, BASE_URL_ENV])
	return url.trim_suffix("/")


func account_page_url() -> String:
	return backend_url() + "/accounts/"


func is_connecting() -> bool:
	return _stage == RequestStage.STARTING or not _poll_path.is_empty()


func access_token() -> String:
	return _token if _token_is_current(Time.get_ticks_msec()) else ""


func _token_is_current(now_ms: int) -> bool:
	return now_ms < _token_expires_ms and (
		_token_expires_unix_ms == 0 or _unix_time_ms() < _token_expires_unix_ms
	)


func _unix_time_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000)


## The linked account's stable ID from the server, or "" when none is linked.
func account_id() -> String:
	return _account_id


func start_link() -> void:
	if is_connecting() or not access_token().is_empty():
		return
	var url := backend_url()
	if not url.begins_with("https://") and RegEx.create_from_string(LOOPBACK_URL).search(url) == null:
		_set_status("Configure an HTTPS backend URL or use a local development server.")
		return
	if _request(RequestStage.STARTING, "/accounts/game-link/", {}):
		_set_status("Starting account connection…")


func open_approval_page(opener: Callable = Callable()) -> void:
	if not _approval_path.is_empty():
		var url := backend_url() + _approval_path
		var error: int = opener.call(url) if opener.is_valid() else OS.shell_open(url)
		if error != OK:
			_set_status("Could not open the browser. Select Open browser to try again.")
		elif status_message != APPROVAL_INSTRUCTIONS:
			_set_status(APPROVAL_INSTRUCTIONS)


func disconnect_account() -> void:
	_clear_link()
	_account_id = ""
	_invalidate_token("Not connected.")


func reject_token(token: String) -> void:
	if not token.is_empty() and token == _token:
		_invalidate_token("Account connection expired. Connect again.")


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if not _token.is_empty() and not _token_is_current(now):
		_invalidate_token("Account connection expired. Connect again.")
	if _poll_path.is_empty():
		return
	if now >= _link_expires_ms:
		_end_link("The code expired. Connect again for a new code.")
	elif _stage == RequestStage.IDLE and now >= _next_poll_ms:
		_request(RequestStage.POLLING, _poll_path, {"poll_secret": _poll_secret})


func _request(stage: RequestStage, path: String, data: Dictionary) -> bool:
	var error := _http.request(backend_url() + path, JSON_HEADERS, HTTPClient.METHOD_POST, JSON.stringify(data))
	if error != OK:
		_end_link("Could not reach the account server. Connect again to retry.")
		return false
	_stage = stage
	return true


func _request_completed(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var stage := _stage
	_stage = RequestStage.IDLE
	if result != HTTPRequest.RESULT_SUCCESS:
		_end_link("Could not reach the account server. Connect again to retry.")
		return
	if stage == RequestStage.POLLING and (status == 202 or status == 429):
		var delay_ms := maxi(_poll_interval_ms, 15000) if status == 429 else _poll_interval_ms
		_next_poll_ms = Time.get_ticks_msec() + delay_ms
		return
	if (stage == RequestStage.STARTING and status == 201) or (stage == RequestStage.POLLING and status == 200):
		var data: Variant = JSON.parse_string(body.get_string_from_utf8())
		if data is Dictionary:
			if stage == RequestStage.STARTING and _receive_link(data):
				return
			if stage == RequestStage.POLLING and _receive_token(data):
				return
	if status == 410 or status == 409:
		_end_link("This link is no longer available. Connect again for a new code.")
	elif status == 429:
		_end_link("Too many connection attempts. Try again later.")
	else:
		_end_link("Could not complete the account connection. Try again.")


func _receive_link(data: Dictionary) -> bool:
	var code: Variant = data.get("confirmation_code")
	var approval_path: Variant = data.get("approval_path")
	var poll_path: Variant = data.get("poll_path")
	var poll_secret: Variant = data.get("poll_secret")
	var interval: Variant = data.get("poll_interval_seconds")
	var lifetime: Variant = data.get("expires_in_seconds")
	if not code is String or code.length() != 8 or not code.is_valid_int() or code != "%08d" % int(code):
		return false
	if not _is_local_path(approval_path) or not _is_local_path(poll_path):
		return false
	if not _is_game_credential(poll_secret):
		return false
	if not _is_positive_number(interval) or not _is_positive_number(lifetime):
		return false
	var now := Time.get_ticks_msec()
	confirmation_code = code
	_approval_path = approval_path
	_poll_path = poll_path
	_poll_secret = poll_secret
	_poll_interval_ms = int(interval * 1000)
	_next_poll_ms = now + _poll_interval_ms
	_link_expires_ms = now + int(lifetime * 1000)
	_set_status(APPROVAL_INSTRUCTIONS)
	approval_ready.emit()
	return true


func _receive_token(data: Dictionary) -> bool:
	var token: Variant = data.get("access_token")
	var lifetime: Variant = data.get("expires_in_seconds")
	if not _is_game_credential(token) or not _is_positive_number(lifetime):
		return false
	_clear_link()
	_token = token
	var lifetime_ms := int(lifetime * 1000)
	_token_expires_ms = Time.get_ticks_msec() + lifetime_ms
	_token_expires_unix_ms = _unix_time_ms() + lifetime_ms
	# Older backends omit the ID; saving then stays blocked until they're updated.
	var account: Variant = data.get("account_id")
	_account_id = account if _is_account_id(account) else ""
	if _session_store != null:
		_session_store.save_session({
			"access_token": _token,
			"account_id": _account_id,
			"backend_url": _base_url,
			"expires_unix_ms": _token_expires_unix_ms,
		})
	_set_status("Account connected.")
	return true



func _restore_session() -> void:
	var session := _session_store.load_session()
	if session.is_empty():
		return
	var token: Variant = session.get("access_token")
	var expiry: Variant = session.get("expires_unix_ms")
	var now := _unix_time_ms()
	if session.get("backend_url") != _base_url or not _is_game_credential(token) or not _is_positive_number(expiry):
		_session_store.clear()
		return
	var remaining_ms := int(expiry) - now
	if remaining_ms <= 0 or remaining_ms > MAX_SESSION_MS:
		_session_store.clear()
		return
	var account: Variant = session.get("account_id")
	_token = token
	_account_id = account if _is_account_id(account) else ""
	_token_expires_unix_ms = int(expiry)
	_token_expires_ms = Time.get_ticks_msec() + remaining_ms
	_set_status("Account connected.")



func _is_local_path(path: Variant) -> bool:
	return path is String and path.begins_with("/") and not path.begins_with("//") and not "\\" in path


func _is_game_credential(value: Variant) -> bool:
	# Prefix a letter so the identifier check also accepts credentials starting with a digit.
	return (value is String and value.length() == CREDENTIAL_LENGTH
		and ("a" + value.replace("-", "_")).is_valid_ascii_identifier())


func _is_account_id(value: Variant) -> bool:
	# Server IDs are short strings of letters, digits, "-" and "_", such as a MongoDB ObjectId.
	return value is String and not value.is_empty() and value.length() <= 64 \
		and ("a" + value.replace("-", "_")).is_valid_ascii_identifier()


func _is_positive_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= 1


func _clear_link() -> void:
	if _stage != RequestStage.IDLE:
		_http.cancel_request()
	_stage = RequestStage.IDLE
	confirmation_code = ""
	_approval_path = ""
	_poll_path = ""
	_poll_secret = ""


func _end_link(message: String) -> void:
	_clear_link()
	_set_status(message)


func _invalidate_token(message: String) -> void:
	if _session_store != null:
		_session_store.clear()
	_token = ""
	_token_expires_ms = 0
	_token_expires_unix_ms = 0
	_set_status(message)


func _set_status(message: String) -> void:
	status_message = message
	status_changed.emit()
