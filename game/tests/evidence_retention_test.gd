extends Node
## US-22 integration test with the production rooms, stairs, and HUD.

const MAIN_HALL := "res://maps/main_hall/main_hall.tscn"
const UPSTAIRS_HALLWAY := "res://maps/upstairs_hallway/upstairs_hallway.tscn"
const EVIDENCE_OBJECT := preload("res://entities/evidence/evidence_object.tscn")
const TRAVEL_TIMEOUT := 4.0
const HALL_CLUE := {
	"evidence_id": &"retention_hall",
	"evidence_name": "Visitor Pass",
	"description": "A guest signed in after midnight.",
	"location": "Main Hall",
}
const UPSTAIRS_CLUE := {
	"evidence_id": &"retention_upstairs",
	"evidence_name": "Misplaced Key",
	"description": "The key is marked with a star.",
	"location": "Upstairs Hallway",
}

var _checks := 0
var _failures := 0


func _ready() -> void:
	# Keep the test runner alive as the game replaces its current room.
	get_tree().current_scene = null
	await get_tree().process_frame
	EvidenceState.reset()
	var completed := await _test_room_travel()
	EvidenceState.reset()
	print("Evidence retention tests: %d checks, %d failures" % [_checks, _failures])
	GameAudio.end_investigation()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(0 if completed and _failures == 0 else 1)


func _test_room_travel() -> bool:
	var error := get_tree().change_scene_to_file(MAIN_HALL)
	if not _check(error == OK, "The first room loads"):
		return false
	await get_tree().scene_changed
	var hall_clue := _place_clue(HALL_CLUE)
	await _inspect(hall_clue)
	await _check_journal([HALL_CLUE])

	if not await _walk_through_stairs("up", UPSTAIRS_HALLWAY):
		return false
	_check(not is_instance_valid(hall_clue), "The first clue object is freed with its room")
	await _check_journal([HALL_CLUE])

	var upstairs_clue := _place_clue(UPSTAIRS_CLUE)
	await _inspect(upstairs_clue)
	var expected: Array[Dictionary] = [HALL_CLUE, UPSTAIRS_CLUE]
	await _check_journal(expected)
	await _check_journal(expected)

	if not await _walk_through_stairs("down", MAIN_HALL):
		return false
	_check(not is_instance_valid(upstairs_clue), "The second clue object is freed on the return trip")
	await _check_journal(expected)
	return true


func _place_clue(record: Dictionary) -> EvidenceObject:
	var evidence := EvidenceData.new()
	evidence.evidence_id = record.evidence_id
	evidence.evidence_name = record.evidence_name
	evidence.description = record.description
	evidence.location = record.location
	var clue: EvidenceObject = EVIDENCE_OBJECT.instantiate()
	clue.evidence = evidence
	var room := get_tree().current_scene
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	player.face("right")
	clue.position = (room as Node2D).to_local(player.global_position + Vector2(16, -3))
	room.add_child(clue)
	return clue


func _inspect(clue: EvidenceObject) -> void:
	# Wait for the physics engine and the shared interaction button to see the clue.
	for frame in range(3):
		await get_tree().physics_frame
	var room := get_tree().current_scene
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	var button: Button = room.get_node("InteractionButton/Button")
	if not _check(player.get_interact_target() == clue and button.is_visible_in_tree() and not button.disabled,
			"%s is reachable through the shared interaction button" % clue.evidence.evidence_name):
		return
	await _click(button)
	var display: EvidenceDisplay = room.get_node("EvidenceDisplay")
	_check(display.clue_notice.is_visible_in_tree() and display.clue_notice.text == "New Clue Found!"
			and not display.interactor.is_display_open and EvidenceState.is_discovered(clue.evidence.evidence_id),
			"Collecting %s shows the notice while leaving movement available" % clue.evidence.evidence_name)


func _check_journal(expected: Array[Dictionary]) -> void:
	var room := get_tree().current_scene
	var display: EvidenceDisplay = room.get_node("EvidenceDisplay")
	var journal := display.journal
	var room_name: String = room.name
	await _click(journal.tab_button)
	_check(journal.panel.is_visible_in_tree(), "The journal opens in %s" % room_name)
	var collected: Array[Dictionary] = []
	for clue in EvidenceState.get_discovered():
		collected.append({
			"evidence_id": clue.evidence_id,
			"evidence_name": clue.evidence_name,
			"description": clue.description,
			"location": clue.location,
		})
	_check(collected == expected,
		"The session retains all %d ordered clues in %s" % [expected.size(), room_name])
	var expected_names := PackedStringArray()
	for record in expected:
		expected_names.append(record.evidence_name)
	var displayed_names := PackedStringArray()
	for entry in journal.found_entries.get_children():
		if entry is Button and entry.is_visible_in_tree():
			displayed_names.append(entry.text)
	_check(displayed_names == expected_names,
		"The journal shows clue buttons in discovery order in %s. Expected %s, got %s."
		% [room_name, expected_names, displayed_names])
	await _click(journal.tab_button)
	_check(not journal.panel.visible and not display.interactor.is_display_open,
		"Closing the journal restores room controls in %s" % room_name)


func _walk_through_stairs(direction: StringName, destination: String) -> bool:
	var departure := get_tree().current_scene.get_instance_id()
	var elapsed := 0.0
	Input.action_press(direction)
	while elapsed < TRAVEL_TIMEOUT:
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
		if RoomTransition.is_busy():
			Input.action_release(direction)
			continue
		var room := get_tree().current_scene
		if room != null and room.get_instance_id() != departure:
			Input.action_release(direction)
			return _check(room.scene_file_path == destination, "The stairs lead to %s" % destination)
	Input.action_release(direction)
	return _check(false, "The stairs transition to %s completes" % destination)


func _click(button: Button) -> void:
	await get_tree().process_frame
	var position := button.get_global_transform_with_canvas() * (button.size / 2.0)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.global_position = position
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await get_tree().process_frame


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition
