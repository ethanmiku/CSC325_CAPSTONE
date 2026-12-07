extends Control

const MAIN_HALL := "res://maps/main_hall/main_hall.tscn"
const DAY_ONE_TITLE := "Day 1 — The Murder"
const STORM := preload("res://maps/snowy_backyard/snowy_backyard_preview.png")
const HALL := preload("res://maps/story_intro/main_hall_cutscene.png")
const STUDY := preload("res://maps/story_intro/grand_study_cutscene.png")
const BEATS := [
	[STORM, [
		["Blackwood Manor — The Last Guest?", "Snow swallowed the road. Arlen Elseworth called for his family until his voice gave out. The wind was all he could hear."],
		["Arlen Elseworth", "A light, through the trees. Someone must be there."],
		["", "Beyond the forest stood Blackwood Manor."],
	]],
	[HALL, [
		["Edmund Blackwood", "Come inside, young man. I am Edmund Blackwood. You look half frozen."],
		["Arlen Elseworth", "Arlen Elseworth, sir. I lost sight of my family in the storm."],
		["Edmund Blackwood", "You shall have supper and a bed. When the storm lets up, we can look for them."],
		["", "As Arlen drew nearer, he heard Edmund speaking to his butler."],
		["Edmund Blackwood", "When I give an order, Graves, I expect it done. Must I tell you twice?"],
		["Arthur Graves", "No, sir."],
		["", "Edmund caught sight of Arlen. His voice softened at once."],
		["Edmund Blackwood", "Forgive me, Mr. Elseworth. Come and warm yourself."],
	]],
	[null, [
		["", "Without warning, every light in the manor went out."],
	]],
	[STUDY, [
		["", "By candlelight they found Edmund Blackwood murdered inside his study. The door had been locked."],
		["Arthur Graves", "The roads are buried, Mr. Elseworth. We have no way to send for the police."],
		["Arlen Elseworth", "Then we had better find out what happened before anyone else comes to harm."],
		[DAY_ONE_TITLE, "Search the manor for evidence and question the five suspects about Edmund's death."],
	]],
]

@onready var _artwork: Control = $Artwork
@onready var _backdrop: TextureRect = $Artwork/Backdrop
@onready var _cast: Control = $Artwork/Cast
@onready var _dialogue: DialogueBox = $DialogueBox

var _beat := 0
var _line := 0
var _day_hud_was_visible := false


func _enter_tree() -> void:
	_day_hud_was_visible = DayProgression.visible
	DayProgression.hide()


func _exit_tree() -> void:
	DayProgression.visible = _day_hud_was_visible


func _ready() -> void:
	_dialogue.scripted_line_finished.connect(_advance_line)
	_set_artwork()
	_show_line()


func _show_line() -> void:
	var line: Array = BEATS[_beat][1][_line]
	_dialogue.show_scripted_line(line[0], line[1])
	if line[0] == DAY_ONE_TITLE:
		GameAudio.play_new_day(1)


func _advance_line() -> void:
	_line += 1
	if _line < BEATS[_beat][1].size():
		_show_line()
		return

	_beat += 1
	_line = 0
	if _beat == BEATS.size():
		GameAudio.begin_investigation()
		SaveGame.begin_investigation()
		RoomTransition.go_to(MAIN_HALL, "start")
		return

	if BEATS[_beat][0] == null:
		_set_artwork()
		_show_line()
		return

	_dialogue.hide()
	await _fade_artwork(0.0)
	_set_artwork()
	await _fade_artwork(1.0)
	_show_line()


func _set_artwork() -> void:
	_backdrop.texture = BEATS[_beat][0]
	_cast.visible = _backdrop.texture == HALL
	_backdrop.self_modulate = Color(0.55, 0.48, 0.44) if _backdrop.texture == STUDY else Color.WHITE


func _fade_artwork(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_artwork, "modulate:a", alpha, 0.25)
	await tween.finished
