extends Node

const ArthurDayDialogue = preload("res://entities/arthur_graves/arthur_day_dialogue.gd")
const DIALOGUE_ROOM = preload("res://maps/dialogue_test/dialogue_test.tscn")


func _ready() -> void:
	var day_one := ArthurDayDialogue.greeting_for_day(1, false)
	var checks := {
		"Day 1 has an opening greeting": not day_one.is_empty(),
		"Day 1 keeps its greeting after discovery": ArthurDayDialogue.greeting_for_day(1, true) == day_one,
		"Day 2 has a different greeting": ArthurDayDialogue.greeting_for_day(2, false) != day_one,
		"Day 2 does not reveal an undiscovered watch": not ArthurDayDialogue.greeting_for_day(2, false).contains("pocket watch"),
		"Day 2 acknowledges the watch after discovery": ArthurDayDialogue.greeting_for_day(2, true).contains("broken pocket watch"),
		"Day 3 retains the earlier discovery": ArthurDayDialogue.greeting_for_day(3, true).contains("broken pocket watch"),
	}
	await get_tree().process_frame
	await _check_playtest(checks)
	var failures := 0
	for description in checks:
		if not checks[description]:
			failures += 1
			push_error(description)
	print("Arthur day dialogue: %d checks, %d failures" % [checks.size(), failures])
	get_tree().quit(0 if failures == 0 else 1)


func _check_playtest(checks: Dictionary) -> void:
	var room = DIALOGUE_ROOM.instantiate()
	add_child(room)
	var arthur := room.get_node("Arthur") as StaticBody2D
	var player = room.get_node("Player")
	player.position = arthur.position + Vector2(0, -48)
	player.face("down")
	for _frame in range(3):
		await get_tree().physics_frame
	var dialogue := room.get_node("DialogueBox") as DialogueBox
	await _tap_key(KEY_ENTER)
	await get_tree().process_frame
	checks["Enter opens Arthur's Day 1 greeting without an account"] = dialogue.is_open() and _reply_text(dialogue).contains("first rounds")
	for _page in range(8):
		if not dialogue.is_open():
			break
		dialogue.advance()
	checks["Finishing the greeting restores player control"] = not dialogue.is_open() and player._controls_enabled
	dialogue.close()

	await _tap_key(KEY_N)
	checks["The test shortcut advances the investigation to Day 2"] = CaseProgression.current_day() == 2
	checks["The watch is recorded in the current investigation"] = EvidenceState.is_discovered(ArthurDayDialogue.POCKET_WATCH_ID)
	await _check_signed_in_greeting(room, dialogue, checks)


func _check_signed_in_greeting(room: Node, dialogue: DialogueBox, checks: Dictionary) -> void:
	var submitted: Array[String] = []
	dialogue.question_submitted.disconnect(Callable(room, "_ask_question"))
	dialogue.question_submitted.connect(func(question: String) -> void: submitted.append(question))
	GameAuth._token = "dialogue-test-token"
	GameAuth._token_expires_ms = Time.get_ticks_msec() + 60_000
	await get_tree().physics_frame
	await get_tree().process_frame
	var interaction := room.get_node("InteractionButton/Button") as Button
	var click_position := interaction.get_global_transform_with_canvas() * (interaction.size / 2.0)
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = click_position
		click.global_position = click_position
		click.pressed = pressed
		get_viewport().push_input(click, true)
		await get_tree().process_frame
	await get_tree().process_frame
	checks["The on-screen button opens Arthur's Day 2 greeting"] = dialogue.is_open() and _reply_text(dialogue).contains("broken pocket watch")

	var question := dialogue.get_node("Panel/Margin/VBox/QuestionRow/Question") as LineEdit
	checks["Question input stays hidden during the signed-in greeting"] = dialogue.is_open() and not question.is_visible_in_tree()
	question.text_submitted.emit("Sent too early")
	checks["The greeting does not accept an early question"] = submitted.is_empty()
	for _page in range(8):
		if question.is_visible_in_tree():
			break
		await _tap_key(KEY_ENTER)
	checks["Finishing the greeting focuses question input"] = question.is_visible_in_tree() and question.has_focus()
	question.text = "What did you find?"
	await _tap_key(KEY_ENTER)
	checks["Enter submits a question after the greeting"] = submitted == ["What did you find?"]


func _tap_key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await get_tree().process_frame


func _reply_text(dialogue: DialogueBox) -> String:
	return " ".join(dialogue._pages)
