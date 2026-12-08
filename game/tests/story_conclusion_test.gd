extends Node

const ENDING := preload("res://maps/story_conclusion/story_conclusion.tscn")
const EXPECTED_BEATS := [
	"The ledger names Lazarus Appleton",
	"Lazarus was my son",
	"Nearly ten years ago",
	"sent him out to shovel snow",
	"Lazarus never came home",
	"protect the Blackwood name",
	"He paid me",
	"I wanted him to answer for it",
	"I killed Edmund",
	"still had the study key",
	"locked the door behind me",
	"go on without him",
	"I should have thought of you",
	"the storm had passed",
	"She stood quite still",
	"What are you looking at?",
	"The voice came from behind him",
	"The other Eve had not moved",
	"A low, animal growl",
]

var _failures := 0
var _finished := 0


func _ready() -> void:
	get_tree().create_timer(15.0).timeout.connect(func() -> void:
		push_error("Story conclusion test timed out")
		get_tree().quit(1)
	)
	var ending := ENDING.instantiate()
	ending.ending_finished.connect(func() -> void: _finished += 1)
	add_child(ending)
	var dialogue: DialogueBox = ending.get_node("DialogueBox")
	var panel: PanelContainer = dialogue.get_node("Panel")
	var body: Label = panel.get_node("Margin/VBox/Body")
	var next: Button = panel.get_node("Margin/VBox/Actions/Continue")
	var far_eve: Control = ending.get_node("Artwork/Morning/FarEve")
	var near_eve: Control = ending.get_node("Artwork/Morning/NearEve")
	var end_card: Control = ending.get_node("EndCard")
	var return_button: Button = end_card.get_node("Text/ReturnToMainMenu")
	_check(not return_button.visible, "Return appears after the ending only")

	while not next.is_visible_in_tree():
		await get_tree().process_frame
	_check(not far_eve.is_visible_in_tree() and not end_card.visible,
		"The confession starts indoors before the morning or title card")
	_check(not panel.get_node("Margin/VBox/QuestionRow").is_visible_in_tree(),
		"The confession plays as scripted dialogue")
	_check(next.has_focus(), "Continue receives keyboard focus")

	var story := body.text
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	panel.gui_input.emit(click)
	_check(body.visible_characters == -1 and body.text == story, "Panel tap reveals the current page")
	var accept := InputEventAction.new()
	accept.action = &"ui_accept"
	accept.pressed = true
	get_viewport().push_input(accept)
	accept = accept.duplicate()
	accept.pressed = false
	get_viewport().push_input(accept)
	_check(body.text != story or not next.visible, "Keyboard accept advances the focused dialogue")

	var distant_appearance := false
	var voice_before_near_eve := false
	var simultaneous_appearance := false
	while _finished == 0:
		if next.is_visible_in_tree():
			story += " " + body.text
			if body.text.contains("following morning"):
				distant_appearance = far_eve.is_visible_in_tree() and not near_eve.is_visible_in_tree()
			if body.text.contains("What are you looking at?"):
				voice_before_near_eve = far_eve.is_visible_in_tree() and not near_eve.is_visible_in_tree()
			if body.text.contains("other Eve"):
				simultaneous_appearance = far_eve.is_visible_in_tree() and near_eve.is_visible_in_tree()
			next.pressed.emit()
			if next.is_visible_in_tree() and body.visible_characters == -1:
				next.pressed.emit()
		await get_tree().process_frame

	var cursor := 0
	for beat in EXPECTED_BEATS:
		var found := story.find(beat, cursor)
		_check(found >= cursor, "Story beat appears in order: " + beat)
		if found >= cursor:
			cursor = found + beat.length()
	_check(distant_appearance and voice_before_near_eve and simultaneous_appearance,
		"The distant Eve remains visible as the second Eve speaks and appears")
	_check(not dialogue.visible and not ending.get_node("Artwork").visible
		and is_equal_approx(ending.get_node("Black").modulate.a, 1.0),
		"The last dialogue fades out to black")
	_check(end_card.visible and is_equal_approx(end_card.modulate.a, 1.0)
		and end_card.get_node("Text/Title").text == "Blackwood Manor\nThe Last Guest?"
		and end_card.get_node("Text/Question").text == "Which Eve was the real Eve?",
		"The final card shows the title and leaves both identities unresolved")
	dialogue.advance()
	_check(_finished == 1, "The ending completes once and stays on the title card")
	_check(return_button.is_visible_in_tree() and return_button.has_focus(),
		"The final card offers a focused Return to Main Menu button")
	get_tree().current_scene = null
	var return_key := InputEventAction.new()
	return_key.action = &"ui_accept"
	return_key.pressed = true
	get_viewport().push_input(return_key)
	return_key = return_key.duplicate()
	return_key.pressed = false
	get_viewport().push_input(return_key)
	_check(RoomTransition.is_busy(), "Keyboard accept starts the return to the title")
	if RoomTransition.is_busy():
		await RoomTransition.transition_finished
		_check(get_tree().current_scene.scene_file_path == ending.MAIN_MENU, "Return loads the main menu")
	print("Story conclusion tests: %d failures" % _failures)
	get_tree().quit(1 if _failures else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
