extends Node

const HALL := "res://maps/main_hall/main_hall.tscn"
const UPSTAIRS := "res://maps/upstairs_hallway/upstairs_hallway.tscn"
const INTRO := "res://maps/story_intro/story_intro.tscn"
const DIALOGUE := preload("res://ui/dialogue_box/dialogue_box.tscn")
const TITLE := "res://ui/main_screen/main_screen_preview.tscn"
const WATCH := preload("res://entities/evidence/blackwood_manor/broken_pocket_watch.tres")
const OPENER := preload("res://entities/evidence/blackwood_manor/bloodstained_letter_opener.tres")
const VIAL := preload("res://entities/evidence/blackwood_manor/medicine_vial.tres")
const FABRIC := preload("res://entities/evidence/blackwood_manor/torn_fabric.tres")
const FOOTPRINTS := preload("res://entities/evidence/blackwood_manor/mysterious_footprints.tres")
const LETTER := preload("res://entities/evidence/blackwood_manor/torn_letter.tres")
const LEDGER := preload("res://entities/evidence/blackwood_manor/financial_ledger.tres")
const KEY := preload("res://entities/evidence/blackwood_manor/brass_key.tres")

var _failures := 0
var _manual_path := ""


func _ready() -> void:
	# Keep this harness alive when the current room is replaced.
	get_tree().current_scene = null
	await get_tree().process_frame
	_check_account_follows_game_auth()
	var account := "save-test-" + Crypto.new().generate_random_bytes(16).hex_encode()
	SaveGame.set_account_id(account)
	var path := "user://saves/" + account.sha256_text() + ".json"
	await _enter(HALL)
	var original_uuid := ClaudeDialogue.get_playthrough_id()
	_check(SaveGame.reset_for_new_game() == OK and CaseProgression.current_day() == 1
		and ClaudeDialogue.get_playthrough_id() != original_uuid, "Fresh New Game starts a new UUID")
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
	_check(save_button.visible and menu.get_node("%LogOutButton").visible and not menu.get_node("%LogOutButton").disabled,
		"Room Settings shows Save Game and an enabled Log Out")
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
	_check(SaveGame.save_current_game().is_empty(), "A second save replaces the account slot")
	var saved := FileAccess.get_file_as_string(path)
	if saved.is_empty():
		_check(false, "Slot file is readable")
		get_tree().quit(1)
		return
	var snapshot: Dictionary = JSON.parse_string(saved)
	_check(snapshot.day == 1 and snapshot.room == "upstairs_hallway", "Slot records current day and room")
	_check(snapshot.evidence_ids == [String(WATCH.evidence_id), String(OPENER.evidence_id)], "Slot records evidence IDs in order")

	DirAccess.make_dir_absolute(path + ".tmp")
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
	_check(not SaveGame.has_save() and not (await SaveGame.load_saved_game()).is_empty(), "Other account cannot see or load the slot")
	SaveGame.begin_investigation()
	_check(SaveGame.save_current_game().is_empty() and SaveGame.has_save()
		and FileAccess.get_file_as_string(path) == saved, "Other account writes a separate slot")
	DirAccess.remove_absolute("user://saves/" + (account + "-other").sha256_text() + ".json")
	SaveGame.set_account_id("")
	_check(not SaveGame.has_save() and not SaveGame.save_current_game().is_empty(), "Signed-out client cannot access slots")
	SaveGame.set_account_id(account)

	for change in [
		{"version": 999}, {"account": "other"}, {"room": "../story_intro"},
		{"day": 2.5}, {"day": 4}, {"checkpoint": "tutorial"}, {"playthrough_id": "bad-id"},
		{"evidence_ids": ["unknown"]}, {"evidence_ids": [String(WATCH.evidence_id), String(LETTER.evidence_id)]}, {"evidence_ids": [String(KEY.evidence_id), String(KEY.evidence_id)]},
	]:
		var invalid := snapshot.duplicate()
		invalid.merge(change, true)
		_write(path, JSON.stringify(invalid))
		_check(not SaveGame.has_save() and not (await SaveGame.load_saved_game()).is_empty(), "Rejects invalid %s" % change.keys()[0])
	_write(path, "{broken")
	_check(not (await SaveGame.load_saved_game()).is_empty() and CaseProgression.current_day() == 1
		and EvidenceState.get_discovered() == [WATCH, OPENER] and ClaudeDialogue.get_playthrough_id() == uuid
		and get_tree().current_scene.scene_file_path == UPSTAIRS, "Corrupt JSON leaves live state and room intact")

	_write(path, saved)
	await _enter(TITLE)
	var music: AudioStreamPlayer = GameAudio.get_node("InvestigationMusic")
	var footsteps: AudioStreamPlayer = GameAudio.get_node("Footstep")
	_check(not music.playing, "Continue begins with investigation audio off")
	ClaudeDialogue.start_new_playthrough()
	EvidenceState.reset()
	# Force a mid-restore disruption after preflight accepts the valid slot.
	EvidenceState.evidence_discovered.connect(
		func(_clue: EvidenceData) -> void: EvidenceState.reset(), CONNECT_ONE_SHOT
	)
	_check(not (await SaveGame.load_saved_game()).is_empty()
		and EvidenceState.discovered_count() == 0 and CaseProgression.current_day() == 1 and not music.playing
		and get_tree().current_scene.scene_file_path == TITLE and ClaudeDialogue.get_playthrough_id() != uuid,
		"A partial restore falls back to a fresh case without opening the room or starting audio")
	var session_before_continue := ClaudeDialogue.get_playthrough_id()
	var load_error := await SaveGame.load_saved_game()
	_check(load_error.is_empty(), "Continue accepts the valid Day 1 slot")
	if load_error.is_empty():
		var restored: Room = get_tree().current_scene
		var marker: Marker2D = restored.get_node("SpawnPoints/start")
		var player: Node2D = get_tree().get_first_node_in_group("player")
		_check(restored.scene_file_path == UPSTAIRS and player.global_position.is_equal_approx(marker.global_position),
			"Continue enters the saved room at its default marker")
		_check(CaseProgression.current_day() == 1 and EvidenceState.get_discovered() == [WATCH, OPENER]
			and SaveGame.save_block_reason().is_empty(),
			"Continue restores all clues in order and the investigation checkpoint")
		_check(ClaudeDialogue.get_playthrough_id() != uuid
			and ClaudeDialogue.get_playthrough_id() != session_before_continue,
			"Continue creates a fresh dialogue session")
		GameAudio.update_footsteps(GameAudio.STEP_DISTANCE)
		_check(footsteps.playing, "Continue enables gameplay footsteps")

	await _enter(TITLE)
	var later := snapshot.duplicate()
	var day_two_ids: Array[String] = []
	for clue in [WATCH, OPENER, VIAL, FABRIC, FOOTPRINTS, LETTER]:
		day_two_ids.append(String(clue.evidence_id))
	later.day = 2
	later.room = "main_hall"
	later.evidence_ids = day_two_ids
	_write(path, JSON.stringify(later))
	var story_events := DayProgression.get_node("StoryEvents")
	# A notice left over from the case in memory must not follow the player into the save.
	story_events.pending.append("story_day_1")
	DayProgression.show_alert("Old alert")
	_check(CaseProgression.current_day() == 1 and SaveGame.has_save()
		and (await SaveGame.load_saved_game()).is_empty() and CaseProgression.current_day() == 2
		and EvidenceState.get_discovered() == [WATCH, OPENER, VIAL, FABRIC, FOOTPRINTS, LETTER],
		"Cold Day 2 Continue restores the day and all six clues in order")
	_check(not "story_day_1" in story_events.pending and not DayProgression.state.event_history().has("story_day_1")
		and "story_day_2" in story_events.pending and not DayProgression.alert_panel.visible,
		"Day 2 Continue drops old notices and only queues the current day's")
	var fireplace := get_tree().current_scene.get_node_or_null("FireplaceAmbience") as AudioStreamPlayer2D
	_check(fireplace != null and fireplace.playing, "Continue starts the saved room's fireplace ambience")

	await _enter(TITLE)
	later.day = 3
	later.evidence_ids = day_two_ids + [String(LEDGER.evidence_id)]
	_write(path, JSON.stringify(later))
	_check(not SaveGame.has_save() and not (await SaveGame.load_saved_game()).is_empty()
		and EvidenceState.discovered_count() == 6 and not music.playing,
		"A slot with a missing prerequisite is rejected before any state or audio changes")
	later.evidence_ids = day_two_ids + [String(KEY.evidence_id), String(LEDGER.evidence_id)]
	_write(path, JSON.stringify(later))
	_check(SaveGame.has_save() and (await SaveGame.load_saved_game()).is_empty()
		and CaseProgression.current_day() == 3
		and EvidenceState.get_discovered() == [WATCH, OPENER, VIAL, FABRIC, FOOTPRINTS, LETTER, KEY, LEDGER],
		"Cold Day 3 Continue restores the ordered prerequisites and ledger")
	var day_three_session := ClaudeDialogue.get_playthrough_id()
	_check(SaveGame.reset_for_new_game() == OK and CaseProgression.current_day() == 1
		and EvidenceState.discovered_count() == 0 and ClaudeDialogue.get_playthrough_id() != day_three_session
		and DayProgression.state.event_history().keys() == ["story_day_1"]
		and story_events.pending == ["story_day_1"] and SaveGame.has_save()
		and not SaveGame.save_block_reason().is_empty(),
		"New Game from Day 3 resets the case and notices, rotates the UUID, and keeps the slot")
	# The old slot uses the same UUID as the later interviews it must leave behind.
	snapshot.playthrough_id = day_three_session
	_write(path, JSON.stringify(snapshot))
	await _enter(TITLE)
	_check((await SaveGame.load_saved_game()).is_empty() and CaseProgression.current_day() == 1
		and EvidenceState.get_discovered() == [WATCH, OPENER]
		and ClaudeDialogue.get_playthrough_id() != day_three_session,
		"Continuing an earlier save leaves later clues and interview history behind")
	var request: Dictionary = JSON.parse_string(ClaudeDialogue._request_body("eve_appleton", "What do you remember?"))
	_check(request.current_day == 1
		and request.discovered_evidence_ids == [String(WATCH.evidence_id), String(OPENER.evidence_id)]
		and request.game_session_id == ClaudeDialogue.get_playthrough_id()
		and request.game_session_id != day_three_session,
		"An interview after Continue sends only the restored progress and the fresh session")
	GameAudio.end_investigation()
	DirAccess.remove_absolute(path)
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(1 if _failures else 0)


func _unhandled_key_input(event: InputEvent) -> void:
	if not _manual_path.is_empty() and event is InputEventKey \
			and event.pressed and not event.echo and event.keycode == KEY_F8:
		var error := await SaveGame.load_saved_game()
		print("Game loaded." if error.is_empty() else error)
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if not _manual_path.is_empty():
		DirAccess.remove_absolute(_manual_path)


func _check_account_follows_game_auth() -> void:
	var token := "t".repeat(GameAuth.CREDENTIAL_LENGTH)
	GameAuth._receive_token({"access_token": token, "expires_in_seconds": 60, "account_id": "65a1f0c2e4b0a1b2c3d4e5f6"})
	_check(GameAuth.account_id() == "65a1f0c2e4b0a1b2c3d4e5f6" and SaveGame._account_id == GameAuth.account_id(),
		"An approved link sets the save account from the server's account ID")
	GameAuth._receive_token({"access_token": token, "expires_in_seconds": 60, "account_id": "../escape"})
	_check(GameAuth.account_id().is_empty() and SaveGame._account_id.is_empty(),
		"A malformed account ID leaves saving signed out")
	GameAuth._receive_token({"access_token": token, "expires_in_seconds": 60, "account_id": "65a1f0c2e4b0a1b2c3d4e5f6"})
	GameAuth.disconnect_account()
	_check(GameAuth.account_id().is_empty() and SaveGame._account_id.is_empty(),
		"Disconnect clears the save account")


func _seed_progress() -> void:
	EvidenceState.discover(WATCH)
	EvidenceState.discover(OPENER)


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
