extends Node

const ArthurDayDialogue = preload("res://entities/arthur_graves/arthur_day_dialogue.gd")
const DIALOGUE_ROOM = preload("res://maps/dialogue_test/dialogue_test.tscn")
const MANOR_BACKYARD = preload("res://maps/snowy_backyard/snowy_backyard.tscn")
const MANOR_KITCHEN = preload("res://maps/kitchen/kitchen.tscn")
const GRAND_STUDY = preload("res://maps/grand_study/grand_study.tscn")
const CLARA_BEDROOM = preload("res://maps/clara_bedroom/clara_bedroom.tscn")
const LIBRARY_STUDY = preload("res://maps/library_study/library_study.tscn")
const ClaraDayDialogue = preload("res://entities/clara_blackwood/clara_day_dialogue.gd")
const DIALOGUE_BOX = preload("res://ui/dialogue_box/dialogue_box.tscn")


func _ready() -> void:
	var day_one := ArthurDayDialogue.greeting_for_day(1, false)
	var checks := {
		"Day 1 has an opening greeting": not day_one.is_empty(),
		"Day 1 does not reveal an undiscovered watch": not day_one.contains("pocket watch"),
		"Day 1 acknowledges the watch after discovery": ArthurDayDialogue.greeting_for_day(1, true).contains("broken pocket watch"),
		"Day 2 has a different greeting": ArthurDayDialogue.greeting_for_day(2, false) != day_one,
		"Day 2 does not reveal an undiscovered watch": not ArthurDayDialogue.greeting_for_day(2, false).contains("pocket watch"),
		"Day 2 acknowledges the watch after discovery": ArthurDayDialogue.greeting_for_day(2, true).contains("broken pocket watch"),
		"Arthur has a separate Day 3 greeting": ArthurDayDialogue.greeting_for_day(3, true) != ArthurDayDialogue.greeting_for_day(2, true),
		"Arthur only mentions the ledger after discovery": not ArthurDayDialogue.greeting_for_day(3, true).contains("ledger") and ArthurDayDialogue.greeting_for_day(3, true, true).contains("ledger"),
		"Clara only names Lazarus after the letter": not ClaraDayDialogue.greeting_for_day(2, false, false).contains("Lazarus") and ClaraDayDialogue.greeting_for_day(2, true, false).contains("Lazarus"),
		"Clara only acknowledges her father's actions after the ledger": not ClaraDayDialogue.greeting_for_day(3, true, false).contains("that boy") and ClaraDayDialogue.greeting_for_day(3, true, true).contains("that boy"),
	}
	await get_tree().process_frame
	var fresh_dialogue := DIALOGUE_BOX.instantiate() as DialogueBox
	add_child(fresh_dialogue)
	checks["A dialogue box can wrap the full greeting before its first layout"] = fresh_dialogue._paginate(day_one) == PackedStringArray([day_one])
	var long_reply := (day_one + " ").repeat(20).strip_edges()
	var reply_pages := fresh_dialogue._paginate(long_reply)
	checks["Long replies still paginate without losing text"] = reply_pages.size() > 1 and " ".join(reply_pages) == long_reply
	fresh_dialogue.queue_free()
	await _check_clara(checks, 1, "hurried footsteps")
	await _check_manor_greeting(checks, MANOR_BACKYARD, "Manor Day 1", "first rounds", true)
	await _check_playtest(checks)
	await _check_clara(checks, 2, "came back here")
	await _check_manor_greeting(checks, MANOR_KITCHEN, "Manor Day 2 with the watch", "broken pocket watch", false)
	# Sleep requires the watch, so simulate the missing-evidence state after advancing.
	EvidenceState.reset()
	await _check_manor_greeting(checks, MANOR_KITCHEN, "Manor Day 2 without the watch", "search the study", true)
	for clue in CaseProgression.CLUES:
		if clue.available_from_day <= 2:
			EvidenceState.discover(clue)
	await _check_clara(checks, 2, "Lazarus")
	checks["Completing the Day 2 clues advances the case to Day 3"] = DayProgression.state.end_day(2)
	await _check_clara(checks, 3, "keep thinking about Father")
	await _check_manor_greeting(checks, GRAND_STUDY, "Manor Day 3", "Keeping its secrets", true)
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

	var first_body := ClaudeDialogue._request_body("butler", "What did you hear?")
	var first_request: Dictionary = JSON.parse_string(first_body)
	checks["The playtest request includes the original fields and Day 1 with no clues"] = (
		first_request.game_session_id == ClaudeDialogue.get_playthrough_id()
		and first_request.npc_id == "butler" and first_request.message == "What did you hear?"
		and first_body.contains('"current_day":1,') and first_request.discovered_evidence_ids.is_empty()
	)
	EvidenceState.discover(CaseProgression.CLUES[0])
	var clue_request: Dictionary = JSON.parse_string(ClaudeDialogue._request_body("butler", "What about the watch?"))
	checks["The next question includes a clue collected on the same day"] = (
		clue_request.current_day == 1 and clue_request.discovered_evidence_ids == ["blackwood_broken_pocket_watch"]
	)
	await _tap_key(KEY_ENTER)
	await get_tree().process_frame
	checks["Reopening Arthur's Day 1 greeting acknowledges the newly discovered watch"] = (
		dialogue.is_open() and _reply_text(dialogue).contains("broken pocket watch")
	)
	dialogue.close()
	await _tap_key(KEY_N)
	checks["The test shortcut advances the investigation to Day 2"] = CaseProgression.current_day() == 2
	checks["The watch is recorded in the current investigation"] = EvidenceState.is_discovered(ArthurDayDialogue.POCKET_WATCH_ID)
	var next_day_body := ClaudeDialogue._request_body("butler", "Anything else?")
	var next_day_request: Dictionary = JSON.parse_string(next_day_body)
	checks["The next question sends Day 2 as an integer and keeps all Day 1 clues"] = (
		next_day_body.contains('"current_day":2,') and next_day_request.discovered_evidence_ids == [
			"blackwood_broken_pocket_watch", "blackwood_bloodstained_letter_opener", "blackwood_medicine_vial",
		]
	)
	await _check_signed_in_greeting(room, dialogue, checks)
	GameAuth._token = ""
	room.queue_free()
	await room.tree_exited


func _check_manor_greeting(checks: Dictionary, room_scene: PackedScene, scenario: String, expected: String, use_keyboard: bool) -> void:
	for other_scene: PackedScene in [MANOR_BACKYARD, MANOR_KITCHEN, GRAND_STUDY]:
		if other_scene == room_scene:
			continue
		var other_room := other_scene.instantiate()
		add_child(other_room)
		checks[scenario + " keeps Arthur out of " + str(other_room.name)] = not other_room.has_node("Entities/Arthur")
		other_room.queue_free()
		await other_room.tree_exited
	var room := room_scene.instantiate()
	add_child(room)
	var arthur := room.get_node_or_null("Entities/Arthur") as StaticBody2D
	checks[scenario + " has Arthur in his scheduled room"] = arthur != null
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


func _check_clara(checks: Dictionary, day: int, expected: String) -> void:
	var room_scene := LIBRARY_STUDY if day == 2 else CLARA_BEDROOM
	var other_scene := CLARA_BEDROOM if day == 2 else LIBRARY_STUDY
	var other_room := other_scene.instantiate()
	add_child(other_room)
	checks["Day %d keeps Clara out of the other room" % day] = not other_room.has_node("Entities/Clara")
	other_room.queue_free()
	await other_room.tree_exited
	var room := room_scene.instantiate()
	add_child(room)
	var clara := room.get_node_or_null("Entities/Clara") as StaticBody2D
	checks["Day %d has Clara in the scheduled room" % day] = CaseProgression.current_day() == day and clara != null
	if clara != null:
		var player = room.get_node("Entities/Player")
		player.position = clara.position + Vector2(0, -15)
		player.face("down")
		GameAuth._token = "dialogue-test-token"
		GameAuth._token_expires_ms = Time.get_ticks_msec() + 60_000
		for _frame in range(3):
			await get_tree().physics_frame
		await _tap_key(KEY_ENTER)
		var interactor := room.get_node("Interactor") as EvidenceInteractor
		var dialogue := interactor.get_node_or_null("DialogueBox") as DialogueBox
		checks["Day %d gives Clara the greeting containing %s" % [day, expected]] = dialogue != null and dialogue.is_open() and dialogue._speaker.text == "Clara Blackwood" and _reply_text(dialogue).contains(expected)
		if dialogue != null:
			for _page in range(8):
				if dialogue._question_row.visible:
					break
				dialogue.advance()
			checks["Day %d opens Clara's interview after the greeting" % day] = dialogue._question_row.visible and interactor._active_npc_id == "clara_blackwood"
			dialogue.close()
		GameAuth._token = ""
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
