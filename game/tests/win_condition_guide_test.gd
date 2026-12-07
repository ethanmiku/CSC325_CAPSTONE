extends Node

var failures := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	TutorialProgress.storage_path = "user://win_condition_test.cfg"
	TutorialProgress.reset_progress()
	EvidenceState.reset()
	get_tree().current_scene = null
	get_tree().change_scene_to_file(DayProgressionGuide.GUEST_ROOM)
	await get_tree().scene_changed
	var original_scene := get_tree().current_scene
	var player := original_scene.get_node("Entities/Player") as Node2D
	player.position = Vector2(48, 91)
	await get_tree().process_frame
	DayProgressionGuide.begin()
	for clue in CaseProgression.CLUES:
		if clue.available_from_day == 1:
			EvidenceState.discover(clue)
	var bed = DayProgression.get_node("BedSleep")
	bed.request_sleep()
	check(bed.prompt.visible and not WinConditionGuide.visible, "The final lesson waits through the sleep prompt")
	bed.prompt.confirm_button.pressed.emit()
	await get_tree().create_timer(2.0).timeout
	check(CaseProgression.current_day() == 2 and DayProgressionGuide.visible
			and DayProgressionGuide._message.text.begins_with("Day 2") and not WinConditionGuide.visible,
			"The Day 2 explanation appears before the final lesson")
	await get_tree().create_timer(4.5).timeout
	check(TutorialProgress.is_completed(&"day_progression") and not DayProgressionGuide.visible
			and WinConditionGuide._acknowledge.is_visible_in_tree(),
			"Finishing the Day 2 explanation opens the acknowledgment in the actual Guest Room")
	var story_panel: PanelContainer = DayProgression.get_node("StoryEvents").panel
	check(not story_panel.visible or WinConditionGuide._panel.get_rect().position.y >= story_panel.get_rect().end.y,
			"The final lesson leaves the story banner visible")
	var day := CaseProgression.current_day()
	var count := EvidenceState.discovered_count()
	check(not TutorialProgress.is_completed(&"tutorial"), "Showing instructions does not complete the tutorial")
	check(WinConditionGuide._message.text.contains("not the same as solving"), "Instructions distinguish day progression from solving the case")
	check(WinConditionGuide._message.text.contains("Brass Key and Financial Ledger"), "Instructions describe the final evidence objective")
	WinConditionGuide._acknowledge.pressed.emit()
	check(TutorialProgress.is_completed(&"win_condition") and TutorialProgress.is_completed(&"tutorial"), "Acknowledgment records shared tutorial completion")
	check(WinConditionGuide._message.text.begins_with("Tutorial complete!"), "Acknowledgment shows a tutorial-completion message")
	check(CaseProgression.current_day() == day and EvidenceState.discovered_count() == count, "Tutorial completion does not grant evidence or advance the case")
	check(get_tree().current_scene == original_scene and bool(player.get("_controls_enabled"))
			and not get_tree().paused, "Tutorial completion leaves normal investigation controls available")
	WinConditionGuide.hide()
	WinConditionGuide.begin()
	check(not WinConditionGuide.visible, "Completed instructions do not repeat")
	# A case with all authored clues also remains under the gameplay system's ownership.
	for investigation_day in range(2, 4):
		for clue in CaseProgression.CLUES:
			if clue.available_from_day == investigation_day:
				EvidenceState.discover(clue)
		if investigation_day < 3:
			DayProgression.requirements.refresh()
			check(DayProgression.state.end_day(investigation_day), "The fixture advances only after production requirements are met")
			await get_tree().process_frame
	check(EvidenceState.discovered_count() == CaseProgression.CLUES.size(), "The fully investigated fixture includes all eight clues")
	TutorialProgress.clear_step(&"win_condition")
	TutorialProgress.clear_step(&"tutorial")
	day = CaseProgression.current_day()
	count = EvidenceState.discovered_count()
	WinConditionGuide.begin()
	WinConditionGuide._acknowledge.pressed.emit()
	check(CaseProgression.current_day() == day and EvidenceState.discovered_count() == count and get_tree().current_scene == original_scene, "Acknowledgment also leaves a fully investigated case unchanged")
	EvidenceState.reset()
	check(TutorialProgress.is_completed(&"win_condition") and TutorialProgress.is_completed(&"tutorial"), "Evidence reset preserves final tutorial completion")
	TutorialProgress.reset_progress()
	check(not TutorialProgress.is_completed(&"win_condition") and not TutorialProgress.is_completed(&"tutorial") and not WinConditionGuide.visible, "An explicit tutorial reset clears final completion and hides the guide")
	print("Win condition tutorial: %d failures" % failures)
	get_tree().quit(1 if failures else 0)

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
