extends Node
## Run: godot --headless --path game res://tests/investigation_intro_test.tscn

const TEST_STORAGE_PATH := "user://tutorial_progress_test.cfg"
var _finished := false

func _ready() -> void:
	get_tree().create_timer(20.0).timeout.connect(func(): _fail("Tutorial test timed out"))
	# Wait for the test scene to become SceneTree.current_scene.
	await get_tree().process_frame
	TutorialProgress.storage_path = TEST_STORAGE_PATH
	TutorialProgress.reset_progress()
	TutorialProgress.has_finished_intro = false
	TutorialProgress.tutorial_in_progress = false
	get_tree().current_scene = null
	TutorialProgress.complete_step(&"investigation_intro")
	var area := preload("res://maps/movement_tutorial/movement_tutorial.tscn").instantiate()
	get_tree().root.add_child(area)
	get_tree().current_scene = area
	if not _check(area.has_node("InvestigationIntro") and TutorialProgress.has_finished_intro
			and not TutorialProgress.is_completed(&"investigation_intro"),
			"Opening the room must show the lesson even with saved completion"):
		return
	var intro = area.get_node("InvestigationIntro")
	var player = area.get_node("Entities/Player")
	if not _check(player.position == Vector2(168, 207), "The lesson starts at the Main Hall entrance"):
		return
	var touch_controls: TouchControls = area.get_node("TouchControls")
	var clues: EvidenceDisplay = area.get_node("EvidenceDisplay")
	if not _check(not clues.journal.visible and not touch_controls.visible,
			"The intro must hide Clues and lock touch controls while reading"):
		return
	clues.interactor.try_open_display()
	clues.interactor.dismiss()
	if not _check(not player._controls_enabled, "Closing Clues must preserve the intro movement lock"):
		return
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
	var settings_button: Button = area.get_node("SettingsOverlay/SettingsButton")
	var guide_panel: Control = area.get_node("HUD/Margin")
	if not _check(settings_button.get_global_rect().position.y >= guide_panel.get_global_rect().end.y,
			"Settings should sit below the movement guide"):
		return
	settings_button.pressed.emit()
	if not _check(get_tree().paused and not touch_controls.visible, "Settings must still open during practice"):
		return
	settings_button.pressed.emit()
	if not _check(not get_tree().paused and touch_controls.visible, "Closing Settings must restore the joystick"):
		return
	var cue: Label = area.get_node("HUD/Margin/Content/MoveCue")
	if not _check(cue.visible and not area._searching,
			"The keyboard guide must appear before the door marker"):
		return
	if not _check(touch_controls.visible and not clues.journal.visible,
			"The joystick must be available during practice while Clues stays hidden"):
		return
	var touch_hint: Panel = area.get_node_or_null("HUD/TouchHint")
	if "--preview-touch-tutorial" in OS.get_cmdline_user_args():
		if not _check(touch_hint != null and touch_hint.visible
				and touch_hint.get_global_rect().position.y > guide_panel.get_global_rect().end.y,
				"The touch highlight must be visible below the guide"):
			return
		if not _check(touch_hint.mouse_filter == Control.MOUSE_FILTER_IGNORE,
				"The highlight must let joystick input through"):
			return
	var joystick: Control = touch_controls.get_node("VirtualJoystick")
	var touch_area := joystick.get_global_rect().intersection(get_viewport().get_visible_rect())
	var touch_start := touch_area.position + touch_area.size * 0.25
	var touch := InputEventScreenTouch.new()
	touch.position = touch_start
	touch.pressed = true
	get_viewport().push_input(touch, true)
	var drag := InputEventScreenDrag.new()
	drag.position = touch_start + Vector2(100, -90)
	drag.relative = Vector2(100, -90)
	get_viewport().push_input(drag, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not _check(area._practiced_directions == [&"right", &"up"], "A diagonal joystick drag must count both directions"):
		return
	touch.position = drag.position
	touch.pressed = false
	get_viewport().push_input(touch, true)
	if touch_hint != null:
		await get_tree().create_timer(0.4).timeout
		if not _check(not is_instance_valid(touch_hint), "The touch highlight must fade after the first move"):
			return
	await get_tree().physics_frame
	_send_key(KEY_A, true)
	_send_key(KEY_W, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not _check(area._practiced_directions.size() == 3 and area._practiced_directions.has(&"left")
			and player.velocity.x < 0.0 and player.velocity.y < 0.0 and "✓" in cue.text,
			"Two simultaneous keys must move diagonally and count any new direction"):
		return
	_send_key(KEY_W, false)
	_send_key(KEY_DOWN, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_send_key(KEY_A, false)
	_send_key(KEY_DOWN, false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not _check(area._searching and not cue.visible and player.velocity.is_zero_approx(),
			"All four directions must reveal the door marker, and letting go must stop the player"):
		return
	if not _check(not TutorialProgress.is_completed(&"investigation_intro"),
			"Key practice alone must not complete the lesson"):
		return
	# Walk straight from the entrance height, near the doorway's lower edge.
	# This intentionally avoids the exact center: a 10px ring-radius check gets stuck here.
	player.position = Vector2(168, 207)
	Input.action_press("left")
	var destination := ""
	for frame in range(240):
		await get_tree().physics_frame
		var current := get_tree().current_scene
		if current != null and current != area:
			destination = current.get_meta("room_key", "")
			break
	Input.action_release("left")
	if not _check(destination == "guest_room" and TutorialProgress.is_completed(&"investigation_intro")
			and not TutorialProgress.tutorial_in_progress,
			"Walking into the lower edge of the marked doorway must complete the lesson and enter the Guest Room"):
		return
	while RoomTransition.is_busy():
		await get_tree().physics_frame
	RoomTransition.go_to("res://maps/main_hall/main_hall.tscn", "from_guest_room")
	await RoomTransition.transition_finished
	var returned := get_tree().current_scene
	if not _check(returned != null and returned.get_meta("room_key", "") == "main_hall"
			and not returned.has_node("InvestigationIntro")
			and not returned.get_node("Doors/Door_D2").locked
			and returned.get_node("EvidenceDisplay").journal.visible,
			"Returning through a normal door must leave the tutorial inactive"):
		return
	RoomTransition.go_to("res://maps/snowy_backyard/snowy_backyard.tscn", "from_kitchen")
	await RoomTransition.transition_finished
	if not _check(not get_tree().current_scene.has_node("InvestigationIntro"), "The backyard no longer starts movement practice"):
		return
	print("PASS: Main Hall key practice, Guest Room transition, normal hall re-entry, and ordinary backyard")
	_finish(0)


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
	for action in ["left", "right", "up", "down"]:
		Input.action_release(action)
	DirAccess.remove_absolute(TEST_STORAGE_PATH)
	GameAudio.end_investigation()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(exit_code)
