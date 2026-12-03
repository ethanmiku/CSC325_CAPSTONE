extends Node
## Run: godot --headless --path game res://tests/investigation_intro_test.tscn

const TEST_STORAGE_PATH := "user://tutorial_progress_test.cfg"
var _finished := false

func _ready() -> void:
	get_tree().create_timer(20.0).timeout.connect(func(): _fail("Tutorial test timed out"))
	# Wait for the test scene to become SceneTree.current_scene.
	await get_tree().process_frame
	TutorialProgress.storage_path = TEST_STORAGE_PATH
	TutorialProgress.has_finished_intro = false
	TutorialProgress.tutorial_in_progress = false
	get_tree().current_scene = null
	TutorialProgress.complete_step(&"investigation_intro")
	var area := preload("res://maps/snowy_backyard/snowy_backyard.tscn").instantiate()
	get_tree().root.add_child(area)
	get_tree().current_scene = area
	if not _check(area.has_node("InvestigationIntro") and TutorialProgress.has_finished_intro
			and not TutorialProgress.is_completed(&"investigation_intro"),
			"Opening the room must show the lesson even with saved completion"):
		return
	var intro = area.get_node("InvestigationIntro")
	var player = area.get_node("Entities/Player")
	if not _check(not player._controls_enabled, "Expected: not player._controls_enabled"):
		return
	var button: Button = intro.get_node("Backdrop/Center/Panel/Margin/Content/Next")
	if not _check(button.text == "Next", "The first page should lead to the walking instructions"):
		return
	button.pressed.emit()
	if not _check(not player._controls_enabled, "Reading the walking instructions must keep movement locked"):
		return
	if not _check(button.text == "Start walking", "The last page should offer Start walking"):
		return
	if not _check(not TutorialProgress.is_completed(&"investigation_intro"), "Expected: not TutorialProgress.is_completed(&\"investigation_intro\")"):
		return
	button.pressed.emit()
	if not _check(not TutorialProgress.is_completed(&"investigation_intro"), "Text alone must not complete the task"):
		return
	if not _check(player._controls_enabled, "Expected: player._controls_enabled"):
		return
	for frame in range(5):
		await get_tree().physics_frame
	if not _check(not TutorialProgress.is_completed(&"investigation_intro"), "Waiting must not complete the task"):
		return
	var cue: Label = area.get_node("HUD/Margin/Content/MoveCue")
	if not _check(cue.visible and not area._searching,
			"The keyboard guide must appear before the door marker"):
		return
	_send_key(KEY_A, true)
	_send_key(KEY_W, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not _check(area._practiced_directions.is_empty(), "Two directions held together must not count"):
		return
	_send_key(KEY_A, false)
	_send_key(KEY_W, false)
	await get_tree().physics_frame
	for key: Key in [KEY_A, KEY_W, KEY_S, KEY_A]:
		await _tap_movement_key(key)
	if not _check(area._practiced_directions.size() == 3 and not area._searching and "✓" in cue.text,
			"The key guide must show progress without counting repeated directions"):
		return
	await _tap_movement_key(KEY_RIGHT)
	if not _check(area._searching and not cue.visible and player.velocity.is_zero_approx(),
			"All four directions must reveal the door marker, and letting go must stop the player"):
		return
	if not _check(not TutorialProgress.is_completed(&"investigation_intro"),
			"Key practice alone must not complete the lesson"):
		return
	Input.action_press("left")
	var destination := ""
	for frame in range(240):
		await get_tree().physics_frame
		var current := get_tree().current_scene
		if current != null and current != area:
			destination = current.get_meta("room_key", "")
			break
	Input.action_release("left")
	if not _check(destination == "kitchen" and TutorialProgress.is_completed(&"investigation_intro")
			and not TutorialProgress.tutorial_in_progress,
			"Walking through the marked door must complete the lesson and enter the kitchen"):
		return
	while RoomTransition.is_busy():
		await get_tree().physics_frame
	RoomTransition.go_to("res://maps/snowy_backyard/snowy_backyard.tscn", "from_kitchen")
	await RoomTransition.transition_finished
	var returned := get_tree().current_scene
	if not _check(returned != null and returned.get_meta("room_key", "") == "snowy_backyard"
			and not returned.has_node("InvestigationIntro")
			and not returned.get_node("Doors/Door_D2").locked,
			"Returning through a normal door must leave the tutorial inactive"):
		return
	print("PASS: backyard key practice, kitchen door transition, and normal backyard re-entry")
	_finish(0)

func _tap_movement_key(key: Key) -> void:
	_send_key(key, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_send_key(key, false)
	await get_tree().physics_frame
	await get_tree().physics_frame

func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)

func _check(condition: bool, message: String = "Tutorial expectation failed") -> bool:
	if not condition:
		_fail(message)
		return false
	return true

func _fail(message: String) -> void:
	if _finished:
		return
	push_error(message)
	_finish(1)

func _finish(exit_code: int) -> void:
	if _finished:
		return
	_finished = true
	Input.action_release("left")
	DirAccess.remove_absolute(TEST_STORAGE_PATH)
	get_tree().quit(exit_code)
