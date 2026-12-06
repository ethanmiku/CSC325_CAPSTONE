extends Node

const HALL := "res://maps/main_hall/main_hall.tscn"
const UPSTAIRS := "res://maps/upstairs_hallway/upstairs_hallway.tscn"
const INTRO := "res://maps/story_intro/story_intro.tscn"
const DIALOGUE := preload("res://ui/dialogue_box/dialogue_box.tscn")
const LETTER := preload("res://entities/evidence/blackwood_manor/torn_letter.tres")
const KEY := preload("res://entities/evidence/blackwood_manor/brass_key.tres")

var _failures := 0
var _manual_path := ""


func _ready() -> void:
	# Keep this harness alive when the current room is replaced.
	get_tree().current_scene = null
	await get_tree().process_frame
	var account := "save-test-" + Crypto.new().generate_random_bytes(16).hex_encode()
	SaveGame.set_account_id(account)
	var path := "user://saves/" + account.sha256_text() + ".json"
	await _enter(HALL)
	if "--manual" in OS.get_cmdline_user_args():
		_manual_path = path
		SaveGame.begin_investigation()
		_seed_progress()
		print("Manual save test. Close Settings and press F8 to load.")
		return

	_check(not SaveGame.has_save(), "Fresh account has no slot")
	_check(not SaveGame.save_current_game().is_empty(), "Pre-investigation room cannot save")
	await _enter(INTRO)
	_check(not SaveGame.save_current_game().is_empty(), "Opening cutscene cannot save")
	await get_tree().process_frame
	await _enter(HALL)
	SaveGame.begin_investigation()
	_seed_progress()
	var uuid := ClaudeDialogue.get_playthrough_id()

	var room := get_tree().current_scene
	var overlay := room.get_node("SettingsOverlay")
	var toggle: Button = overlay.get_node("SettingsButton")
	var menu := overlay.get_node("SettingsMenu")
	var save_button: Button = menu.get_node("%SaveGameButton")
	var yes: Button = menu.get_node("%ConfirmSave")
	var no: Button = menu.get_node("%CancelSave")
	var feedback: Label = menu.get_node("%SaveFeedback")
	toggle.pressed.emit()
	_check(menu.get_node("%LogOutButton").disabled, "Log Out is disabled")
	save_button.pressed.emit()
	_check(no.is_visible_in_tree() and not SaveGame.has_save(), "Save Game prompts before writing")
	no.pressed.emit()
	_check(not no.is_visible_in_tree() and not SaveGame.has_save(), "No leaves the slot empty")
	save_button.pressed.emit()
	yes.pressed.emit()
	_check(feedback.visible and feedback.text == "Game saved." and SaveGame.has_save(), "Yes writes while paused and shows success")
	toggle.pressed.emit()

	var dialogue := DIALOGUE.instantiate()
	room.add_child(dialogue)
	dialogue.open("Suspect")
	_check(not SaveGame.save_current_game().is_empty(), "Open conversation blocks saving without an HTTP request")
	dialogue.free()
	RoomTransition.go_to(UPSTAIRS, "from_main_hall")
	_check(not SaveGame.save_current_game().is_empty(), "Room transition blocks saving")
	await RoomTransition.transition_finished
	DayProgression.set_displayed_day(3)
	_check(SaveGame.save_current_game().is_empty(), "A second save replaces the account slot")
	var saved := FileAccess.get_file_as_string(path)
	if saved.is_empty():
		_check(false, "Slot file is readable")
		get_tree().quit(1)
		return
	var snapshot: Dictionary = JSON.parse_string(saved)
	_check(snapshot.day == 3 and snapshot.room == "upstairs_hallway", "Slot records current day and room")
	_check(snapshot.evidence_ids == [String(LETTER.evidence_id), String(KEY.evidence_id)], "Slot records evidence IDs in order")

	DirAccess.make_dir_absolute(path + ".tmp")
	DayProgression.set_displayed_day(4)
	overlay = get_tree().current_scene.get_node("SettingsOverlay")
	toggle = overlay.get_node("SettingsButton")
	menu = overlay.get_node("SettingsMenu")
	toggle.pressed.emit()
	menu.get_node("%SaveGameButton").pressed.emit()
	menu.get_node("%ConfirmSave").pressed.emit()
	feedback = menu.get_node("%SaveFeedback")
	_check(feedback.visible and feedback.text == "Could not open the save file."
		and FileAccess.get_file_as_string(path) == saved,
		"A failed write preserves the previous slot")
	toggle.pressed.emit()
	DirAccess.remove_absolute(path + ".tmp")
	DirAccess.rename_absolute(path, path + ".previous")
	_check(SaveGame.has_save(), "Previous slot is readable after an interrupted replacement")
	DirAccess.make_dir_absolute(path)
	_check(not SaveGame.save_current_game().is_empty()
		and FileAccess.get_file_as_string(path + ".previous") == saved and SaveGame.has_save(),
		"A failed promotion keeps the previous slot readable")
	DirAccess.remove_absolute(path)
	_check(SaveGame.save_current_game().is_empty() and not FileAccess.file_exists(path + ".previous"),
		"Saving after an interrupted replacement installs the new slot")
	_write(path, saved)

	SaveGame.set_account_id(account + "-other")
	_check(not SaveGame.has_save() and not SaveGame.load_saved_game().is_empty(), "Other account cannot see or load the slot")
	SaveGame.begin_investigation()
	_check(SaveGame.save_current_game().is_empty() and SaveGame.has_save()
		and FileAccess.get_file_as_string(path) == saved, "Other account writes a separate slot")
	DirAccess.remove_absolute("user://saves/" + (account + "-other").sha256_text() + ".json")
	SaveGame.set_account_id("")
	_check(not SaveGame.has_save() and not SaveGame.save_current_game().is_empty(), "Signed-out client cannot access slots")
	SaveGame.set_account_id(account)
	_check(SaveGame.reset_for_new_game() == OK and DayProgression.get_displayed_day() == 1
		and EvidenceState.discovered_count() == 0 and ClaudeDialogue.get_playthrough_id() != uuid
		and SaveGame.has_save(), "New Game resets live state and keeps the manual slot")

	for change in [
		{"version": 999}, {"account": "other"}, {"room": "../story_intro"},
		{"day": 2.5}, {"checkpoint": "tutorial"}, {"playthrough_id": "bad-id"},
		{"evidence_ids": ["unknown"]}, {"evidence_ids": [String(KEY.evidence_id), String(KEY.evidence_id)]},
	]:
		var invalid := snapshot.duplicate()
		invalid.merge(change, true)
		_write(path, JSON.stringify(invalid))
		_check(not SaveGame.has_save() and not SaveGame.load_saved_game().is_empty(), "Rejects invalid %s" % change.keys()[0])
	_write(path, "{broken")
	_check(not SaveGame.load_saved_game().is_empty() and DayProgression.get_displayed_day() == 1
		and EvidenceState.discovered_count() == 0 and ClaudeDialogue.get_playthrough_id() != uuid
		and get_tree().current_scene.scene_file_path == UPSTAIRS, "Corrupt JSON leaves live state and room intact")

	_write(path, saved)
	await _enter(HALL)
	var load_error := SaveGame.load_saved_game()
	_check(load_error.is_empty(), "Continue accepts the valid slot")
	if load_error.is_empty():
		await get_tree().scene_changed
		var restored: Room = get_tree().current_scene
		var marker: Marker2D = restored.get_node("SpawnPoints/start")
		var player: Node2D = get_tree().get_first_node_in_group("player")
		_check(restored.scene_file_path == UPSTAIRS and player.global_position.is_equal_approx(marker.global_position),
			"Continue enters the saved room at its default marker")
		_check(DayProgression.get_displayed_day() == 3 and EvidenceState.get_discovered() == [LETTER, KEY]
			and ClaudeDialogue.get_playthrough_id() == uuid and SaveGame.save_block_reason().is_empty(),
			"Continue restores day, evidence order, UUID, and investigation checkpoint")
	DirAccess.remove_absolute(path)
	get_tree().quit(1 if _failures else 0)


func _unhandled_key_input(event: InputEvent) -> void:
	if not _manual_path.is_empty() and event is InputEventKey \
			and event.pressed and not event.echo and event.keycode == KEY_F8:
		var error := SaveGame.load_saved_game()
		print("Game loaded." if error.is_empty() else error)
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if not _manual_path.is_empty():
		DirAccess.remove_absolute(_manual_path)


func _seed_progress() -> void:
	DayProgression.set_displayed_day(2)
	EvidenceState.discover(LETTER)
	EvidenceState.discover(KEY)


func _enter(path: String) -> void:
	get_tree().change_scene_to_file(path)
	await get_tree().scene_changed


func _write(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(contents)
	file.close()


func _check(passed: bool, message: String) -> void:
	print("%s %s" % ["PASS" if passed else "FAIL", message])
	if not passed:
		_failures += 1
