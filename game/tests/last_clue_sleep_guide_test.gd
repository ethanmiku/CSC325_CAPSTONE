extends Node
var failures := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	TutorialProgress.storage_path = "user://last_clue_sleep_test.cfg"
	EvidenceState.reset()
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://maps/attached_bathroom/attached_bathroom.tscn")
	await get_tree().scene_changed
	for clue in CaseProgression.CLUES:
		if clue.available_from_day == 1:
			EvidenceState.discover(clue)
	await get_tree().process_frame
	check(DayProgressionGuide._route_day == 1 and DayProgressionGuide.visible, "Final clue activates a reminder without requiring earlier tutorial acknowledgment")
	check(DayProgressionGuide._message.text.contains("feeling tired"), "The reminder explains why to rest")
	check(DayProgressionGuide._message.text.contains("next investigation day") and DayProgressionGuide._message.text.contains("new clues"), "The reminder explains the purpose of sleeping")
	var marker = DayProgressionGuide._route_marker
	check(is_instance_valid(marker) and marker.visible and not marker.bed_target, "The bathroom has a visible route marker")
	var door = DayProgressionGuide._next_door(get_tree().current_scene)
	check(door != null and door.target_scene.ends_with("master_bedroom.tscn"), "The first direction uses the bathroom's actual exit")
	await travel("main_hall")
	check(DayProgressionGuide._next_door(get_tree().current_scene).target_scene == DayProgressionGuide.GUEST_ROOM, "The Main Hall points directly to the Guest Room")
	await travel("guest_room")
	marker = DayProgressionGuide._route_marker
	check(marker.bed_target and marker.get_parent() == get_tree().current_scene, "The destination highlights the actual Guest Room bed")
	check(DayProgressionGuide._message.text.contains("Select Sleep"), "Bed guidance explains the existing control")
	var player = get_tree().get_first_node_in_group("player")
	player.position = Vector2(48, 91)
	await get_tree().process_frame
	var bed = DayProgression.get_node("BedSleep")
	bed.request_sleep()
	await get_tree().process_frame
	check(not DayProgressionGuide.visible, "Guidance yields to sleep confirmation")
	bed.cancel_sleep()
	await get_tree().process_frame
	check(DayProgressionGuide.visible and DayProgressionGuide._route_day == 1, "Canceling sleep keeps the reminder active")
	bed.request_sleep()
	bed.prompt.confirm_button.pressed.emit()
	await get_tree().create_timer(2.0, true).timeout
	check(CaseProgression.current_day() == 2 and DayProgressionGuide._route_day == 0, "Actual sleep advancement clears the first route")
	for clue in CaseProgression.CLUES:
		if clue.available_from_day == 2:
			EvidenceState.discover(clue)
	await get_tree().process_frame
	check(DayProgressionGuide._route_day == 2, "The last Day 2 clue also offers sleep guidance")
	DayProgression.requirements.refresh()
	DayProgression.state.end_day(2)
	await get_tree().process_frame
	check(not DayProgressionGuide.visible, "The sleep reminder disappears on the final day")
	for clue in CaseProgression.CLUES:
		if clue.available_from_day == 3:
			EvidenceState.discover(clue)
	await get_tree().process_frame
	check(DayProgressionGuide._route_day == 0, "The final day never directs players to impossible sleep advancement")
	print("Last-clue sleep guidance: %d failures" % failures)
	get_tree().quit(1 if failures else 0)

func travel(room_name: String) -> void:
	RoomTransition.go_to("res://maps/%s/%s.tscn" % [room_name, room_name], "start")
	await RoomTransition.transition_finished
	await get_tree().process_frame

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
