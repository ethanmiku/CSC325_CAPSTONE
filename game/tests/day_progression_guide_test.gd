extends Node
var failures := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	TutorialProgress.storage_path = "user://sleep_tutorial_test.cfg"
	EvidenceState.reset()
	var room = preload("res://maps/guest_room/guest_room.tscn").instantiate()
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	var player = room.get_node("Entities/Player")
	player.position = Vector2(48, 91)
	await get_tree().process_frame
	DayProgressionGuide.begin()
	check(DayProgressionGuide._message.text.contains("3 required"), "Guide reads production requirements")
	var bed = DayProgression.get_node("BedSleep")
	bed.request_sleep()
	check(CaseProgression.current_day() == 1 and not DayProgressionGuide.completed and not bed.prompt.visible, "Blocked sleep cannot complete the lesson")
	for clue in CaseProgression.CLUES:
		if clue.available_from_day == 1:
			EvidenceState.discover(clue)
	check(CaseProgression.current_day() == 1 and not DayProgressionGuide.completed, "Collecting every clue alone does not advance or complete the lesson")
	check(DayProgressionGuide._message.text.contains("Guest Room bed") and DayProgressionGuide._message.text.contains("Keep investigating"), "Ready guidance explains the bed, confirmation, and cancellation")
	bed.request_sleep()
	check(bed.prompt.visible, "The production bed offers confirmation")
	bed.cancel_sleep()
	check(CaseProgression.current_day() == 1 and not DayProgressionGuide.completed, "Canceling sleep keeps tutorial progress pending")
	bed.request_sleep()
	bed.prompt.confirm_button.pressed.emit()
	await get_tree().create_timer(2.0, true).timeout
	check(CaseProgression.current_day() == 2 and DayProgressionGuide.completed, "Only successful confirmed sleep completes the day-change objective")
	check(DayProgressionGuide._message.text.contains("Confirming Sleep"), "The success message explains the actual action")
	await get_tree().create_timer(5.0, true).timeout
	check(TutorialProgress.is_completed(&"day_progression"), "The explanation records shared tutorial completion")
	var message: String = DayProgressionGuide._message.text
	DayProgressionGuide._on_day_changed(3)
	check(DayProgressionGuide._message.text == message, "Later day changes do not repeat the introduction")
	EvidenceState.reset()
	check(CaseProgression.current_day() == 2 and DayProgressionGuide.completed, "Clearing evidence does not pretend to start a new Day 1 case")
	DayProgressionGuide._reset()
	check(not DayProgressionGuide.completed and not DayProgressionGuide._active, "A coordinated lesson reset clears tutorial state without changing gameplay")
	print("Sleep tutorial: %d failures" % failures)
	get_tree().quit(1 if failures else 0)

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
