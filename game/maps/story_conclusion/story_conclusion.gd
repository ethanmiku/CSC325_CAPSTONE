extends Control

signal ending_finished

enum Chapter { TRUTH, MORNING, EPILOGUE, END_CARD }

const MAIN_MENU := "res://ui/main_screen/main_screen_preview.tscn"
const FADE_TIME := 0.4
const CHAPTERS := [
	[
		["Arlen Elseworth", "The ledger names Lazarus Appleton. It says Edmund paid you after the boy disappeared."],
		["Eve Appleton", "Lazarus was my son. Nearly ten years ago, Edmund sent him out to shovel snow. He called it a lesson in manners."],
		["Eve Appleton", "The storm was getting worse. Lazarus never came home."],
		["Clara Blackwood", "I remember a boy. I never knew what had happened to him."],
		["Eve Appleton", "He kept his part quiet to protect the Blackwood name. He paid me, and I left the house."],
		["Eve Appleton", "All these years he let people think the storm took my boy and that was the end of it. When the snow came again, I wanted him to answer for it."],
		["Eve Appleton", "I killed Edmund. I still had the study key from my years in service. I let myself in and locked the door behind me when I left."],
		["Clara Blackwood", "You wanted him to know what he'd done. Now I'm the one who has to go on without him."],
		["Eve Appleton", "I know what it is to wait for someone who won't be coming home, Clara. I should have thought of you."],
	],
	[
		["", "By the following morning, the storm had passed. The trees beyond the manor stood heavy with snow."],
		["", "Arlen saw Eve among the trees. She stood quite still, staring towards the house."],
	],
	[
		["Eve Appleton", "Mr. Elseworth? What are you looking at?"],
		["", "The voice came from behind him. Arlen turned. Eve was standing beside him."],
		["", "He looked back towards the trees. The other Eve had not moved."],
		["", "A low, animal growl broke the silence."],
	],
]

@onready var _artwork: Control = $Artwork
@onready var _interior: Control = $Artwork/Interior
@onready var _morning: Control = $Artwork/Morning
@onready var _near_eve: Control = $Artwork/Morning/NearEve
@onready var _end_card: Control = $EndCard
@onready var _return_button: Button = $EndCard/Text/ReturnToMainMenu
@onready var _black: ColorRect = $Black
@onready var _growl: AudioStreamPlayer = $Growl
@onready var _dialogue: DialogueBox = $DialogueBox

var _chapter := 0
var _line := 0


func _ready() -> void:
	_dialogue.scripted_line_finished.connect(_advance_line)
	_return_button.pressed.connect(_return_to_main_menu)
	_show_line()


func _show_line() -> void:
	var line: Array = CHAPTERS[_chapter][_line]
	_dialogue.show_scripted_line(line[0], line[1])


func _advance_line() -> void:
	_line += 1
	if _line == CHAPTERS[_chapter].size():
		_chapter += 1
		_line = 0
		match _chapter:
			Chapter.MORNING:
				_dialogue.hide()
				await _fade(_black, 1.0)
				_interior.hide()
				_morning.show()
				await _fade(_black, 0.0)
			Chapter.END_CARD:
				_dialogue.hide()
				await _fade(_black, 1.0)
				_artwork.hide()
				_end_card.show()
				await _fade(_end_card, 1.0)
				_return_button.show()
				_return_button.grab_focus()
				ending_finished.emit()
				return

	if _chapter == Chapter.EPILOGUE:
		if _line == 1:
			_near_eve.show()
		elif _line == CHAPTERS[Chapter.EPILOGUE].size() - 1 and _growl.stream != null:
			_growl.play()
	_show_line()


func _return_to_main_menu() -> void:
	RoomTransition.go_to(MAIN_MENU, "")


func _fade(target: CanvasItem, alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(target, "modulate:a", alpha, FADE_TIME)
	await tween.finished
