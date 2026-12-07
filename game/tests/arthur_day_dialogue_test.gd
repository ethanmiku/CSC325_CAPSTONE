extends Node

const ArthurDayDialogue = preload("res://entities/arthur_graves/arthur_day_dialogue.gd")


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
	var failures := 0
	for description in checks:
		if not checks[description]:
			failures += 1
			push_error(description)
	print("Arthur day dialogue: %d checks, %d failures" % [checks.size(), failures])
	get_tree().quit(0 if failures == 0 else 1)
