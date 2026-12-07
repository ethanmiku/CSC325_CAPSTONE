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
	await get_tree().physics_frame
	var dialogue := room.get_node("DialogueBox") as DialogueBox
	room._interact()
	await get_tree().process_frame
	checks["Arthur speaks without an account on Day 1"] = dialogue.is_open() and _reply_text(dialogue).contains("first rounds")
	for _page in range(8):
		if not dialogue.is_open():
			break
		dialogue.advance()
	checks["Finishing the greeting restores player control"] = not dialogue.is_open() and player._controls_enabled
	dialogue.close()

	var advance := InputEventKey.new()
	advance.physical_keycode = KEY_N
	advance.pressed = true
	room._unhandled_input(advance)
	checks["The test shortcut advances the investigation to Day 2"] = CaseProgression.current_day() == 2
	checks["The watch is recorded in the current investigation"] = EvidenceState.is_discovered(ArthurDayDialogue.POCKET_WATCH_ID)
	room._interact()
	await get_tree().process_frame
	checks["Arthur mentions the recorded watch on Day 2"] = dialogue.is_open() and _reply_text(dialogue).contains("broken pocket watch")


func _reply_text(dialogue: DialogueBox) -> String:
	return " ".join(dialogue._pages)
