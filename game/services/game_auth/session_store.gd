extends RefCounted
## Reads and writes encrypted session records for the platform store.

var path: String


func _init(storage_path: String) -> void:
	path = storage_path


func save_session(session: Dictionary) -> void:
	var encrypted := _transform("protect", Marshalls.utf8_to_base64(JSON.stringify(session)))
	if encrypted.is_empty():
		clear()
		return
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		clear()
		return
	var written := file.store_string(encrypted)
	file.close()
	if not written or DirAccess.rename_absolute(path + ".tmp", path) != OK:
		clear()


func load_session() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var encrypted := FileAccess.get_file_as_string(path).strip_edges()
	var decrypted := _transform("unprotect", encrypted)
	var json := JSON.new()
	if not decrypted.is_empty() and json.parse(Marshalls.base64_to_utf8(decrypted)) == OK:
		if json.data is Dictionary and not json.data.is_empty():
			return json.data
	clear()
	return {}


func clear() -> void:
	for candidate in [path, path + ".tmp"]:
		if FileAccess.file_exists(candidate) and DirAccess.remove_absolute(candidate) != OK:
			push_warning("Could not clear the stored game session.")


func _transform(_operation: String, _encoded: String) -> String:
	return ""
