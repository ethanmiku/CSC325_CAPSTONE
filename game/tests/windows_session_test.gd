extends Node

const Auth = preload("res://services/game_auth/game_auth.gd")
const Store = preload("res://services/game_auth/windows_session_store.gd")


func _ready() -> void:
	if not OS.has_feature("windows"):
		print("Windows session storage test skipped on this platform")
		get_tree().quit(0)
		return
	var path := "user://game-session-test-%d.dat" % OS.get_process_id()
	var store := Store.new(path)
	var token := "a".repeat(43)
	var first := Auth.new()
	first._base_url = "https://example.test"
	first._session_store = store
	var accepted := first._receive_token({"access_token": token, "expires_in_seconds": 43200, "account_id": "test-account"})
	var second := Auth.new()
	second._base_url = first._base_url
	second._session_store = Store.new(path)
	second._restore_session()
	var restored := second.access_token() == token and second.account_id() == "test-account"
	var same_expiry := second._token_expires_unix_ms == first._token_expires_unix_ms
	var protected := FileAccess.file_exists(path) and not FileAccess.get_file_as_string(path).contains(token)

	second.reject_token(token)
	var rejected := second.access_token().is_empty() and not FileAccess.file_exists(path)
	first._receive_token({"access_token": token, "expires_in_seconds": 43200})
	second._base_url = "https://other.example.test"
	second._restore_session()
	var isolated := second.access_token().is_empty() and not FileAccess.file_exists(path)
	store.save_session({
		"access_token": token,
		"backend_url": second._base_url,
		"expires_unix_ms": second._unix_time_ms() - 1,
	})
	second._restore_session()
	var expired := second.access_token().is_empty() and not FileAccess.file_exists(path)
	first._receive_token({"access_token": token, "expires_in_seconds": 43200})
	first.disconnect_account()
	var logged_out := first.access_token().is_empty() and not FileAccess.file_exists(path)
	var corrupt_file := FileAccess.open(path, FileAccess.WRITE)
	corrupt_file.store_string(Marshalls.utf8_to_base64("invalid encrypted data"))
	corrupt_file.close()
	second._restore_session()
	var unreadable := second.access_token().is_empty() and not FileAccess.file_exists(path)
	first.free()
	second.free()
	var results := {"accepted": accepted, "restored": restored, "same expiry": same_expiry,
		"encrypted": protected, "rejected": rejected, "isolated": isolated, "expired": expired, "logged out": logged_out, "unreadable": unreadable}
	for check in results:
		if not results[check]:
			push_error("Windows session check failed: " + check)
	print("Windows session checks: ", results)
	get_tree().quit(1 if false in results.values() else 0)
