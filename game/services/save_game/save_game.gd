extends Node

const VERSION := 1
const CHECKPOINT := "investigation"
const SAVE_DIRECTORY := "user://saves"
const MAX_SAVE_BYTES := 65536
const ROOMS := [
	"main_hall", "dining_room", "kitchen", "library_study", "guest_room",
	"snowy_backyard", "master_bedroom", "attached_bathroom", "upstairs_hallway",
	"curio_room", "guest_room_b", "grand_study", "edmund_bedroom", "clara_bedroom",
]

var _account_id := ""
var _investigation := false
var _loading := false


## Call after sign-in, and pass an empty string when the account session ends.
func set_account_id(account_id: String) -> void:
	if _account_id != account_id:
		_account_id = account_id
		_investigation = false


## Call before entering the tutorial on New Game.
func reset_for_new_game() -> Error:
	if _gameplay_busy():
		return ERR_BUSY
	# Progression and queued story events have no public case reset API yet.
	if _investigation or CaseProgression.current_day() != 1 or EvidenceState.discovered_count() > 0:
		return ERR_UNAVAILABLE
	EvidenceState.reset()
	ClaudeDialogue.start_new_playthrough()
	return OK


## Called when the opening cutscene finishes.
func begin_investigation() -> void:
	_investigation = true


func is_in_study_lesson() -> bool:
	var scene := get_tree().current_scene
	return TutorialProgress.resume_study_lesson and scene != null and scene.has_node("FirstClueTutorial")


## Returns an empty string when the current scene and account can be saved.
func save_block_reason() -> String:
	if is_in_study_lesson():
		return "Finish the study tutorial or leave the room to save your game."
	if _account_id.is_empty():
		return "Sign in to save your game."
	if _gameplay_busy():
		return "Finish the conversation or room transition before saving."
	var scene := get_tree().current_scene
	if not _investigation or not scene is Room or _room_path(scene.scene_file_path.get_file().get_basename()) != scene.scene_file_path:
		return "You can save once the investigation begins."
	return ""


func has_save() -> bool:
	return not _read_slot().is_empty()


func save_current_game() -> String:
	var blocked := save_block_reason()
	if not blocked.is_empty():
		return blocked

	var ids: Array[String] = []
	for clue in EvidenceState.get_discovered():
		ids.append(String(clue.evidence_id))
	var snapshot := {
		"version": VERSION,
		"account": _account_id.sha256_text(),
		"day": CaseProgression.current_day(),
		"room": get_tree().current_scene.scene_file_path.get_file().get_basename(),
		"evidence_ids": ids,
		"playthrough_id": ClaudeDialogue.get_playthrough_id(),
		"checkpoint": CHECKPOINT,
	}
	if _validate(snapshot).is_empty():
		return "This game contains progress that cannot be saved."
	if DirAccess.make_dir_recursive_absolute(SAVE_DIRECTORY) != OK:
		return "Could not open the save folder."

	var path := _slot_path()
	var temporary_path := path + ".tmp"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return "Could not open the save file."
	var contents := JSON.stringify(snapshot)
	var written := file.store_string(contents)
	file.flush()
	var error := file.get_error()
	file.close()
	if not written or error != OK or FileAccess.get_file_as_string(temporary_path) != contents:
		DirAccess.remove_absolute(temporary_path)
		return "Could not write the save file."

	error = _replace_slot(path, temporary_path)
	if error != OK:
		DirAccess.remove_absolute(temporary_path)
		return "Could not write the save file."
	return ""


func _replace_slot(path: String, temporary_path: String) -> Error:
	var previous := path + ".previous"
	var had_slot := FileAccess.file_exists(path)
	# Windows Godot removes the destination before renaming over it. Keep the
	# old slot separately until the new file has been promoted.
	if had_slot:
		if FileAccess.file_exists(previous) and DirAccess.remove_absolute(previous) != OK:
			return ERR_CANT_CREATE
		var move_error := DirAccess.rename_absolute(path, previous)
		if move_error != OK:
			return move_error

	var error := DirAccess.rename_absolute(temporary_path, path)
	if error == OK:
		if FileAccess.file_exists(previous):
			DirAccess.remove_absolute(previous)
	elif had_slot:
		# If rollback also fails, _read_slot can still read the previous file.
		DirAccess.rename_absolute(previous, path)
	return error


## Await from Continue. Success means the room and investigation audio are ready.
func load_saved_game() -> String:
	if _gameplay_busy() or get_tree().paused:
		return "Finish the current activity before loading."
	var restored := _read_slot()
	if restored.is_empty():
		return "No valid save is available for this account."
	# Advancing through sleep would fire live progression events. Wait for a real restore API.
	if restored.day != CaseProgression.current_day():
		return "This save requires restoring the investigation day, which is unavailable."

	var previous := EvidenceState.get_discovered()
	var evidence: Array[EvidenceData] = restored.evidence
	# Rewinding discoveries could leave already-triggered story events in the current case.
	if previous != evidence.slice(0, previous.size()):
		return "This save requires resetting the current investigation, which is unavailable."

	var account := _account_id
	_loading = true
	for clue in evidence.slice(previous.size()):
		if not EvidenceState.discover(clue):
			_restore_previous_evidence(previous)
			_loading = false
			return "Could not restore all saved clues."
	if EvidenceState.get_discovered() != evidence:
		_restore_previous_evidence(previous)
		_loading = false
		return "Could not restore all saved clues."

	var error := get_tree().change_scene_to_packed(restored.scene)
	if error != OK:
		_restore_previous_evidence(previous)
		_loading = false
		return "Could not open the saved room."

	RoomTransition.take_pending_spawn()
	await get_tree().scene_changed
	_loading = false
	if account != _account_id:
		return "The account changed while loading."
	ClaudeDialogue.restore_playthrough_id(restored.playthrough_id)
	begin_investigation()
	GameAudio.begin_investigation()
	return ""


func _restore_previous_evidence(previous: Array[EvidenceData]) -> void:
	EvidenceState.reset()
	for clue in previous:
		EvidenceState.discover(clue)


func _read_slot() -> Dictionary:
	if _account_id.is_empty():
		return {}
	var path := _slot_path()
	if not FileAccess.file_exists(path):
		path += ".previous"
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_SAVE_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return {}
	return _validate(json.data)


func _validate(data: Variant) -> Dictionary:
	if not data is Dictionary or data.get("version") != VERSION \
			or data.get("account") != _account_id.sha256_text() or data.get("checkpoint") != CHECKPOINT:
		return {}

	var day: Variant = data.get("day")
	if not (day is int or day is float) or day < 1 or day > CaseProgression.LAST_DAY or day != floor(day):
		return {}
	var playthrough_id: Variant = data.get("playthrough_id")
	if not playthrough_id is String or not _is_playthrough_uuid(playthrough_id):
		return {}

	var ids: Variant = data.get("evidence_ids")
	if not ids is Array or ids.size() > CaseProgression.CLUES.size():
		return {}
	var evidence: Array[EvidenceData] = []
	var seen: Dictionary[StringName, bool] = {}
	for id in ids:
		if not id is String:
			return {}
		var index := CaseProgression.CLUES.find_custom(func(clue: EvidenceData) -> bool: return String(clue.evidence_id) == id)
		if index == -1 or seen.has(StringName(id)):
			return {}
		var clue: EvidenceData = CaseProgression.CLUES[index]
		if not clue.is_valid() or clue.available_from_day > day:
			return {}
		for prerequisite in clue.prerequisite_evidence_ids:
			if not seen.has(prerequisite):
				return {}
		seen[clue.evidence_id] = true
		evidence.append(clue)

	var room: Variant = data.get("room")
	if not room is String or not room in ROOMS:
		return {}
	var scene := load(_room_path(room)) as PackedScene
	if scene == null:
		return {}
	var instance := scene.instantiate()
	var valid_spawn := instance is Room and instance.get_node_or_null("SpawnPoints/" + instance.default_spawn) is Marker2D
	instance.free()
	if not valid_spawn:
		return {}
	return {"scene": scene, "day": int(day), "playthrough_id": playthrough_id, "evidence": evidence}


func _gameplay_busy() -> bool:
	if _loading or RoomTransition.is_busy() or ClaudeDialogue.is_pending():
		return true
	for dialogue in get_tree().get_nodes_in_group("save_blocking_dialogue"):
		if dialogue.is_open():
			return true
	return false


func _slot_path() -> String:
	return SAVE_DIRECTORY.path_join(_account_id.sha256_text() + ".json")


func _room_path(room: String) -> String:
	return "res://maps/%s/%s.tscn" % [room, room]


func _is_playthrough_uuid(value: String) -> bool:
	var pattern := RegEx.create_from_string(
		"\\A[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\\z"
	)
	return pattern.search(value) != null
