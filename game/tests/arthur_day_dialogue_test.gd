extends Node

const ArthurDayDialogue = preload("res://entities/arthur_graves/arthur_day_dialogue.gd")
const DIALOGUE_ROOM = preload("res://maps/dialogue_test/dialogue_test.tscn")
const MANOR_BACKYARD = preload("res://maps/snowy_backyard/snowy_backyard.tscn")
const DIALOGUE_BOX = preload("res://ui/dialogue_box/dialogue_box.tscn")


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
	var fresh_dialogue := DIALOGUE_BOX.instantiate() as DialogueBox
	add_child(fresh_dialogue)
	checks["A dialogue box can wrap the full greeting before its first layout"] = fresh_dialogue._paginate(day_one) == PackedStringArray([day_one])
	var long_reply := (day_one + " ").repeat(20).strip_edges()
	var reply_pages := fresh_dialogue._paginate(long_reply)
	checks["Long replies still paginate without losing text"] = reply_pages.size() > 1 and " ".join(reply_pages) == long_reply
	fresh_dialogue.queue_free()
	await _check_manor_greeting(checks, "Manor Day 1", "first rounds", true)
	await _check_playtest(checks)
	await _check_manor_greeting(checks, "Manor Day 2 with the watch", "broken pocket watch", false)
	# Sleep requires the watch, so simulate the missing-evidence state after advancing.
	EvidenceState.reset()
	await _check_manor_greeting(checks, "Manor Day 2 without the watch", "search the study", true)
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
	GameAuth._token = ""
	room.queue_free()
	await room.tree_exited


func _check_manor_greeting(checks: Dictionary, scenario: String, expected: String, use_keyboard: bool) -> void:
	var room := MANOR_BACKYARD.instantiate()
	add_child(room)
	var arthur := room.get_node_or_null("Entities/Arthur") as StaticBody2D
	checks[scenario + " has Arthur at his backyard slot"] = arthur != null
	if arthur == null:
		room.queue_free()
		await room.tree_exited
		return
	var player = room.get_node("Entities/Player")
	player.position = arthur.position + Vector2(0, -15)
	player.face("down")
	for _frame in range(3):
		await get_tree().physics_frame
	var button := room.get_node("InteractionButton/Button") as Button
	checks[scenario + " offers the manor interaction button"] = button.is_visible_in_tree() and not button.disabled
	if use_keyboard:
		await _tap_key(KEY_ENTER)
	else:
		button.pressed.emit()
	await get_tree().process_frame
	var interactor := room.get_node("Interactor") as EvidenceInteractor
	var dialogue := interactor.get_node_or_null("DialogueBox") as DialogueBox
	checks[scenario + " displays the correct greeting"] = dialogue != null and dialogue.is_open() and _reply_text(dialogue).contains(expected)
	checks[scenario + " fits the greeting on one page on first interaction"] = dialogue != null and dialogue._pages.size() == 1
	checks[scenario + " locks the player and journal"] = not player._controls_enabled and not interactor.try_open_display()
	if dialogue != null:
		var pages := _reply_text(dialogue)
		if expected == "search the study":
			checks["Arthur keeps the undiscovered watch secret in the manor"] = not pages.contains("pocket watch")
		for _page in range(8):
			if not dialogue.is_open():
				break
			dialogue.advance()
	checks[scenario + " returns control after the greeting"] = player._controls_enabled and not interactor.is_display_open
	room.queue_free()
	await room.tree_exited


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
