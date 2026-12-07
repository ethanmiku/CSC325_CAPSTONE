extends Node
## Holds the developer's console chat for the current account connection.

signal access_changed
signal chat_changed
signal reply_received

const EXCHANGE_LIMIT := 4
const MESSAGE_LIMIT := 1000

var history: Array[Dictionary] = []
var pending := false
var status := ""

var _allowed := false
var _token := ""
var _pending_message := ""
var _capability_http := HTTPRequest.new()
var _chat_http := HTTPRequest.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_capability_http.timeout = 10.0
	_capability_http.max_redirects = 0
	_capability_http.body_size_limit = 4096
	_capability_http.request_completed.connect(_capability_completed)
	add_child(_capability_http)
	_chat_http.timeout = 60.0
	_chat_http.max_redirects = 0
	_chat_http.body_size_limit = 65536
	_chat_http.request_completed.connect(_chat_completed)
	add_child(_chat_http)
	GameAuth.status_changed.connect(_account_changed)
	_account_changed()


func has_access() -> bool:
	return _allowed and not _token.is_empty() and _token == GameAuth.access_token()


func refresh_access() -> void:
	if not _token.is_empty() and _token == GameAuth.access_token():
		_capability_http.request(
			GameAuth.backend_url() + "/api/account/capabilities/", _headers()
		)


func send_message(text: String) -> void:
	var message := text.strip_edges()
	if not has_access() or pending or message.is_empty() or message.length() > MESSAGE_LIMIT:
		return
	var body := JSON.stringify({"message": message, "history": history})
	var error := _chat_http.request(
		GameAuth.backend_url() + "/api/dev-console/message/", _headers(), HTTPClient.METHOD_POST, body
	)
	if error != OK:
		status = "Could not reach the backend. Try again."
	else:
		_pending_message = message
		pending = true
		status = "Waiting for Claude…"
	chat_changed.emit()


func new_chat() -> void:
	if pending:
		_chat_http.cancel_request()
	_pending_message = ""
	pending = false
	history.clear()
	status = ""
	chat_changed.emit()


func _account_changed() -> void:
	var token := GameAuth.access_token()
	if token != _token:
		_token = token
		_set_access(false)


func _set_access(allowed: bool) -> void:
	if not allowed:
		_capability_http.cancel_request()
		new_chat()
	if _allowed != allowed:
		_allowed = allowed
		access_changed.emit()


func _capability_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if _token.is_empty() or _token != GameAuth.access_token() or result != HTTPRequest.RESULT_SUCCESS:
		return
	if code == 401:
		GameAuth.reject_token(_token)
	elif code == 200:
		var data := _decode_json(body)
		_set_access(data.get("dev_console") == true)


func _chat_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not pending:
		return
	if not has_access():
		new_chat()
		return
	if result == HTTPRequest.RESULT_SUCCESS and code == 401:
		GameAuth.reject_token(_token)
		return
	if result == HTTPRequest.RESULT_SUCCESS and code == 403:
		_set_access(false)
		return

	var message := _pending_message
	_pending_message = ""
	pending = false
	if result == HTTPRequest.RESULT_TIMEOUT:
		status = "The backend took too long to respond. Try again."
	elif result != HTTPRequest.RESULT_SUCCESS:
		status = "Could not read the backend response. Try again."
	else:
		var data := _decode_json(body)
		var reply: Variant = data.get("reply")
		if code == 200 and reply is String and not reply.strip_edges().is_empty():
			history.append({"message": message, "reply": reply})
			if history.size() > EXCHANGE_LIMIT:
				history.pop_front()
			status = ""
			reply_received.emit()
		else:
			var error: Variant = data.get("error")
			status = "The backend returned an unexpected response (HTTP %d)." % code
			if error is Dictionary and error.get("message") is String:
				status = error["message"]
	chat_changed.emit()


func _headers() -> PackedStringArray:
	return PackedStringArray([
		"Accept: application/json", "Content-Type: application/json", "Authorization: Bearer " + _token,
	])


func _decode_json(body: PackedByteArray) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(body.get_string_from_utf8()) == OK and parser.data is Dictionary:
		return parser.data
	return {}
