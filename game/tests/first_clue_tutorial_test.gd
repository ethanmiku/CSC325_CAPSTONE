extends Node

func _ready() -> void:
	get_tree().create_timer(20.0).timeout.connect(func(): _fail("First-clue lesson timed out"))
	get_tree().root.size = Vector2i(1152, 648)
	await get_tree().process_frame
	EvidenceState.reset()
	get_tree().current_scene = null
	var launcher := preload("res://maps/first_clue_tutorial/first_clue_tutorial.tscn").instantiate()
	get_tree().root.add_child(launcher)
	get_tree().current_scene = launcher
	await get_tree().scene_changed
	var study := get_tree().current_scene
	if not _check(study.scene_file_path == RoomTransition.GRAND_STUDY,
			"The direct tutorial launcher must open the normal Grand Study"):
		return
	SaveGame.set_account_id("first-clue-test")
	SaveGame.begin_investigation()
	var lesson = study.get_node("FirstClueTutorial")
	var watch: EvidenceObject = study.get_node("Entities/Clue_broken_pocket_watch")
	var display: EvidenceDisplay = study.get_node("EvidenceDisplay")
	var journal := display.journal
	var interaction: InteractionButton = study.get_node("InteractionButton")
	var player: CharacterBody2D = study.get_node("Entities/Player")

	var settings := study.get_node("SettingsOverlay")
	settings.get_node("SettingsButton").pressed.emit()
	var menu := settings.get_node("SettingsMenu")
	var save_button: Button = menu.get_node("%SaveGameButton")
	var save_feedback: Label = menu.get_node("%SaveFeedback")
	if not _check(save_button.disabled and save_feedback.is_visible_in_tree()
			and save_feedback.text == SaveGame.save_current_game(),
			"Settings must explain the tutorial save restriction before the player tries to save"):
		return
	settings.get_node("SettingsButton").pressed.emit()

	if not _check(not journal.visible and not display.interactor.investigate(),
			"Clues starts hidden and the watch is out of reach"):
		return
	# Use the production watch's authored interaction point.
	player.global_position = watch.global_position + Vector2(16, 3)
	player.face("left")
	for frame in range(3):
		await get_tree().physics_frame
	if not _check(interaction.visible and player.get_interact_target(true) == watch,
			"The production watch is selected by the shared Interact control"):
		return
	interaction.get_node("Button").pressed.emit()
	if not _check(display.clue_notice.visible and EvidenceState.is_discovered(watch.evidence.evidence_id),
			"Interact must collect the watch using the normal evidence system"):
		return
	if not _check(journal.visible and lesson._step == lesson.Step.OPEN_JOURNAL,
			"Collecting the clue should reveal Clues and prompt the player to review"):
		return

	var highlight: Panel = journal.tab_button.get_node_or_null("NewEvidenceHighlight")
	if not _check(highlight != null and highlight.is_visible_in_tree()
			and highlight.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"The highlight must guide the player without blocking the Clues button"):
		return
	journal.tab_button.pressed.emit()
	await get_tree().create_timer(0.45).timeout
	if not _check(is_instance_valid(highlight) and highlight.visible, "The shared unread highlight stays until clue details are viewed"):
		return
	var entry: Button = journal.found_entries.get_child(0)
	if not _check(journal.panel.visible and entry.text == watch.evidence.evidence_name
			and lesson._journal_hints[0].is_visible_in_tree() and lesson._journal_hints[1].is_visible_in_tree()
			and not lesson._continue.visible, "The journal must show both list callouts before offering completion"):
		return
	entry.pressed.emit()
	if not _check(journal.detail.visible and lesson._detail_hint.is_visible_in_tree() and lesson._continue.is_visible_in_tree(),
			"Viewing the watch must show the acknowledgment"):
		return
	lesson._continue.pressed.emit()
	if not _check(lesson._step == lesson.Step.COMPLETE and not journal.panel.visible and journal.visible,
			"Acknowledging the detail should complete the lesson and return to exploration"):
		return

	interaction.get_node("Button").pressed.emit()
	if not _check(EvidenceState.discovered_count() == 1 and lesson._step == lesson.Step.COMPLETE,
			"Inspecting the watch again must not duplicate it or restart the tutorial"):
		return
	var opener: EvidenceObject = study.get_node("Entities/Clue_bloodstained_letter_opener")
	if not _check(lesson._next_clue() == opener, "Watch-first practice must guide players to the opener next"):
		return
	player.global_position = opener.global_position + Vector2(0, 16)
	player.face("up")
	await get_tree().physics_frame
	await get_tree().physics_frame
	interaction.get_node("Button").pressed.emit()
	if not _check(EvidenceState.is_discovered(opener.evidence.evidence_id),
			"The letter opener must be collected through Interact"):
		return
	if not _check(journal._new_evidence_highlight != null and journal._new_evidence_highlight.is_visible_in_tree(), "The second clue must bring back the review cue"):
		return
	journal.tab_button.pressed.emit()
	journal.tab_button.pressed.emit()
	if not _check(journal._new_evidence_highlight.visible,
			"Closing the list must keep the current review pending"):
		return
	journal.tab_button.pressed.emit()
	if not _check(not journal.found_entries.get_child(0).get_node("TutorialHighlight").visible
			and journal.found_entries.get_child(1).get_node("TutorialHighlight").is_visible_in_tree(),
			"Only the pending clue entry should be highlighted"):
		return
	journal.found_entries.get_child(1).pressed.emit()
	if not _check(lesson._continue.is_visible_in_tree(), "The second clue must offer the same review step"):
		return
	journal.tab_button.pressed.emit()
	if not _check(not journal.panel.visible and not journal._new_evidence_highlight.visible,
			"Closing Clues from the active detail must acknowledge the review"):
		return
	study.free()
	EvidenceState.reset()
	DayProgressionGuide._reset()
	if not await _check_opener_first():
		return
	print("PASS: collect and review clues in either order, then return to exploration")
	GameAudio.end_investigation()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()


func _check_opener_first() -> bool:
	TutorialProgress.resume_study_lesson = true
	var study := preload("res://maps/grand_study/grand_study.tscn").instantiate()
	get_tree().root.add_child(study)
	get_tree().current_scene = study
	var lesson = study.get_node("FirstClueTutorial")
	var opener: EvidenceObject = study.get_node("Entities/Clue_bloodstained_letter_opener")
	var player: CharacterBody2D = study.get_node("Entities/Player")
	var display: EvidenceDisplay = study.get_node("EvidenceDisplay")
	var journal := display.journal
	player.global_position = opener.global_position + Vector2(0, 16)
	player.face("up")
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not _check(lesson._guided_clue == opener and display.interactor.investigate(),
			"The nearby opener should be guided and inspectable before the watch"):
		return false
	if not _check(journal.visible and lesson._clue_to_review == opener.evidence,
			"Collecting the opener first must reveal Clues and select it for review"):
		return false
	var watch: EvidenceObject = study.get_node("Entities/Clue_broken_pocket_watch")
	player.global_position = watch.global_position + Vector2(16, 3)
	player.face("left")
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not _check(lesson._guided_clue == watch and display.interactor.investigate(),
			"The uncollected watch must still be guided while the opener awaits review"):
		return false
	journal.tab_button.pressed.emit()
	journal.found_entries.get_child(1).pressed.emit()
	if not _check(lesson._continue.is_visible_in_tree(), "Reviewing the second-collected clue first must offer acknowledgment"):
		return false
	journal.back_button.pressed.emit()
	var opener_entry: Button = journal.found_entries.get_child(0)
	var watch_entry: Button = journal.found_entries.get_child(1)
	if not _check(journal.panel.visible and journal.scroll.visible and not journal.detail.visible
			and opener_entry.get_node("TutorialHighlight").is_visible_in_tree()
			and not watch_entry.get_node("TutorialHighlight").visible
			and TutorialProgress.has_acknowledged_clue(watch.evidence.evidence_id)
			and not TutorialProgress.has_acknowledged_clue(opener.evidence.evidence_id) and not DayProgressionGuide._active,
			"Back to clues must acknowledge the open watch and keep guiding the opener"):
		return false
	var vial := preload("res://entities/evidence/blackwood_manor/medicine_vial.tres")
	if not _check(EvidenceState.discover(vial) and DayProgression.requirements.missing_count() == 0
			and not DayProgressionGuide._active and DayProgressionGuide._route_day == 0,
			"Collecting the last required clue must wait for the pending study acknowledgment"):
		return false
	journal.tab_button.pressed.emit()
	if not await _cross_door("Door_D1", &"down", "res://maps/upstairs_hallway/upstairs_hallway.tscn"):
		return false
	if not await _cross_door("Door_D3", &"up", RoomTransition.GRAND_STUDY):
		return false
	study = get_tree().current_scene
	lesson = study.get_node("FirstClueTutorial")
	display = study.get_node("EvidenceDisplay")
	journal = display.journal
	journal.tab_button.pressed.emit()
	opener_entry = journal.found_entries.get_child(0)
	watch_entry = journal.found_entries.get_child(1)
	if not _check(opener_entry.get_node("TutorialHighlight").is_visible_in_tree()
			and not watch_entry.get_node("TutorialHighlight").visible,
			"The ordinary door must restore only the unfinished opener guidance"):
		return false
	opener_entry.pressed.emit()
	if not _check(not lesson._detail_hint.visible and lesson._continue.is_visible_in_tree(),
			"The second detail should skip the introduction and retain its continue control"):
		return false
	journal.back_button.pressed.emit()
	if not _check(journal.panel.visible and not opener_entry.get_node("TutorialHighlight").visible
			and lesson._step == lesson.Step.COMPLETE and not TutorialProgress.resume_study_lesson
			and DayProgressionGuide._active and DayProgressionGuide._route_day == 1,
			"Returning from the remaining detail must clear its highlight and finish the lesson"):
		return false
	journal.tab_button.pressed.emit()
	if not _check(SaveGame.save_block_reason().is_empty(),
			"The regular Grand Study can be saved after the lesson finishes"):
		return false
	if not await _cross_door("Door_D1", &"down", "res://maps/upstairs_hallway/upstairs_hallway.tscn"):
		return false
	if not await _cross_door("Door_D3", &"up", RoomTransition.GRAND_STUDY):
		return false
	return _check(not get_tree().current_scene.has_node("FirstClueTutorial"),
		"Returning after completion must leave the normal study without tutorial guidance")


func _cross_door(door_name: String, action: StringName, destination: String) -> bool:
	var room := get_tree().current_scene
	var door := room.get_node("Doors/" + door_name) as Area2D
	var trigger := door.get_node("Trigger") as CollisionShape2D
	var player := room.get_node("Entities/Player") as CharacterBody2D
	player.global_position = trigger.global_position
	await _walk(action, 12)
	if not _check(RoomTransition.is_busy(), "Walking into %s must start the room transition" % door_name):
		return false
	await RoomTransition.transition_finished
	return _check(get_tree().current_scene.scene_file_path == destination,
		"The normal door must lead to %s" % destination)


func _walk(action: StringName, frames: int) -> void:
	Input.action_press(action)
	for frame in range(frames):
		await get_tree().physics_frame
	Input.action_release(action)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_fail(message)
	return condition


func _fail(message: String) -> void:
	for action in ["right", "up", "left", "down"]:
		Input.action_release(action)
	push_error(message)
	get_tree().quit(1)
