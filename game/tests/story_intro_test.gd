extends Node

const INTRO := "res://maps/story_intro/story_intro.tscn"
const HALL := "res://maps/main_hall/main_hall.tscn"
const EXPECTED_BEATS := [
	"called for his family", "stood Blackwood Manor", "supper and a bed",
	"When I give an order, Graves", "Come and warm yourself",
	"every light in the manor went out", "The door had been locked",
	"no way to send for the police", "question the five suspects",
]

var _failures := 0


func _ready() -> void:
	get_tree().current_scene = null
	await get_tree().process_frame
	get_tree().create_timer(15.0).timeout.connect(func() -> void:
		push_error("Story intro test timed out")
		get_tree().quit(1)
	)
	CaseProgression.start_new_game()
	get_tree().change_scene_to_file(INTRO)
	await get_tree().scene_changed

	var intro := get_tree().current_scene
	var dialogue: DialogueBox = intro.get_node("DialogueBox")
	var panel: PanelContainer = dialogue.get_node("Panel")
	var body: Label = panel.get_node("Margin/VBox/Body")
	var next: Button = panel.get_node("Margin/VBox/Actions/Continue")
	var backdrop: TextureRect = intro.get_node("Artwork/Backdrop")
	while not next.is_visible_in_tree():
		await get_tree().process_frame

	Input.action_press("right")
	await get_tree().physics_frame
	_check(get_tree().get_first_node_in_group("player") == null, "Gameplay player is absent during the opening")
	Input.action_release("right")
	_check(not panel.get_node("Margin/VBox/QuestionRow").is_visible_in_tree(), "Scripted dialogue hides question input")
	_check(not panel.get_node("Margin/VBox/Actions/Close").is_visible_in_tree(), "Scripted dialogue requires completion")
	_check(next.has_focus(), "Continue receives keyboard focus")
	_check(next.text == "▼" and next.size.x >= 48 and next.size.y >= 48
		and panel.size.y <= 170.0 and body.max_lines_visible == 2,
		"Cutscene dialogue is compact and the arrow has a 48 pixel touch target")
	_check(not DayProgression.visible, "The persistent day HUD is hidden during the opening")

	GameSettings.apply_settings(100.0, 100.0, true, 0)
	dialogue._process(0.2)
	_check(body.visible_characters >= 3 and body.visible_characters < 18, "Scripted text uses the slow dialogue rate")
	GameSettings.apply_settings(100.0, 100.0, true, 2)
	var previous_count := body.visible_characters
	dialogue._process(0.2)
	_check(body.visible_characters == previous_count + 18, "Scripted text responds to the fast dialogue rate")
	GameSettings.restore_defaults()

	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var first_page := body.text
	panel.gui_input.emit(click)
	_check(body.text == first_page and body.visible_characters == -1, "Panel tap reveals the current page")

	var accept := InputEventAction.new()
	accept.action = &"ui_accept"
	accept.pressed = true
	get_viewport().push_input(accept)
	accept = accept.duplicate()
	accept.pressed = false
	get_viewport().push_input(accept)
	_check(body.text != first_page or not next.visible, "Keyboard accept advances the focused Continue button")

	var story := first_page
	var saw_blackout := false
	while is_instance_valid(intro) and not RoomTransition.is_busy():
		if next.is_visible_in_tree():
			story += " " + body.text
			if body.text.contains("every light"):
				saw_blackout = backdrop.texture == null and not intro.get_node("Artwork/Cast").visible
			next.pressed.emit()
			if next.is_visible_in_tree() and body.visible_characters == -1:
				next.pressed.emit()
		await get_tree().process_frame

	var cursor := 0
	for beat in EXPECTED_BEATS:
		var found := story.find(beat, cursor)
		_check(found != -1, "Opening includes the story beat in order: " + beat)
		if found != -1:
			cursor = found + beat.length()
	_check(saw_blackout, "The outage clears the backdrop and cast")

	await RoomTransition.transition_finished
	var hall := get_tree().current_scene
	_check(GameAudio.get_node("NewDayChime").playing, "The real Day 1 title starts the day cue")
	var player: CharacterBody2D = get_tree().get_first_node_in_group("player")
	var spawn: Marker2D = hall.get_node_or_null("SpawnPoints/start")
	_check(hall.scene_file_path == HALL and spawn != null and player != null
		and player.global_position == spawn.global_position, "Day 1 begins at the Main Hall start spawn")
	if player != null:
		Input.action_press("up")
		await get_tree().physics_frame
		await get_tree().physics_frame
		_check(player.get_move_direction() == Vector2.UP, "Keyboard movement is restored")
		Input.action_release("up")
	_check(hall.get_node("TouchControls").visible, "Touch controls are visible after the handoff")
	_check(DayProgression.visible, "The day HUD returns with the investigation")

	var notices = DayProgression.get_node("StoryEvents")
	notices.set_process(false)
	notices._process(0.0)
	_check(notices.active_event == "story_day_1", "Day 1 banner plays after the cutscene")
	notices._process(notices.DELAY_SECONDS + notices.FADE_IN_SECONDS + notices.NOTICE_SECONDS + notices.FADE_SECONDS + 0.01)
	notices._process(0.0)
	_check(notices.active_event.is_empty() and not notices.panel.visible, "Day 1 banner stays hidden after fading out")
	notices.set_process(true)

	RoomTransition.go_to("res://maps/upstairs_hallway/upstairs_hallway.tscn", "start")
	await RoomTransition.transition_finished
	RoomTransition.go_to(HALL, "start")
	await RoomTransition.transition_finished
	_check(get_tree().current_scene.scene_file_path == HALL, "Returning to Main Hall does not replay the opening")
	GameAudio.end_investigation()
	await get_tree().create_timer(0.15).timeout
	print("Story intro tests: %d failures" % _failures)
	get_tree().quit(1 if _failures else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
