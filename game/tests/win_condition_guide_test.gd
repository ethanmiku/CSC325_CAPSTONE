extends Node

var failures := 0

func _ready() -> void:
	await get_tree().process_frame
	TutorialProgress.storage_path = "user://win_condition_test.cfg"
	TutorialProgress.reset_progress()
	EvidenceState.reset()
	var original_scene := get_tree().current_scene
	var day := CaseProgression.current_day()
	var count := EvidenceState.discovered_count()
	WinConditionGuide.begin()
	check(not TutorialProgress.is_completed(&"tutorial"), "Showing instructions does not complete the tutorial")
	check(WinConditionGuide._message.text.contains("not the same as solving"), "Instructions distinguish day progression from solving the case")
	check(WinConditionGuide._message.text.contains("Brass Key and Financial Ledger"), "Instructions describe the final evidence objective")
	WinConditionGuide._acknowledge.pressed.emit()
	check(TutorialProgress.is_completed(&"win_condition") and TutorialProgress.is_completed(&"tutorial"), "Acknowledgment records shared tutorial completion")
	check(WinConditionGuide._message.text.begins_with("Tutorial complete!"), "Acknowledgment shows a tutorial-completion message")
	check(CaseProgression.current_day() == day and EvidenceState.discovered_count() == count, "Tutorial completion does not grant evidence or advance the case")
	check(get_tree().current_scene == original_scene, "Tutorial completion does not launch a victory scene")
	WinConditionGuide.hide()
	WinConditionGuide.begin()
	check(not WinConditionGuide.visible, "Completed instructions do not repeat")
	# A case with all authored clues also remains under the gameplay system's ownership.
	for investigation_day in range(1, 4):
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
