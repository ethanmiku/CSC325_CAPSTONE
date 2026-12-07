extends Node
## The active Blackwood Manor investigation, shared by every room.

signal day_changed(day: int)

const CLUES: Array[EvidenceData] = [
	preload("res://entities/evidence/blackwood_manor/broken_pocket_watch.tres"),
	preload("res://entities/evidence/blackwood_manor/bloodstained_letter_opener.tres"),
	preload("res://entities/evidence/blackwood_manor/medicine_vial.tres"),
	preload("res://entities/evidence/blackwood_manor/torn_fabric.tres"),
	preload("res://entities/evidence/blackwood_manor/mysterious_footprints.tres"),
	preload("res://entities/evidence/blackwood_manor/torn_letter.tres"),
	preload("res://entities/evidence/blackwood_manor/brass_key.tres"),
	preload("res://entities/evidence/blackwood_manor/financial_ledger.tres"),
]
const LAST_DAY := 3

func _ready() -> void:
	# Sleep owns advancement; preserve the clue system's public query and signal.
	DayProgression.state.day_changed.connect(_on_day_changed)


## Resets everything a playthrough owns so New Game starts clean in an already running game.
## GameAudio needs nothing here: it ends the investigation whenever a non-room scene loads.
func start_new_game() -> void:
	# Day first, so clue availability and daily requirements recompute against Day 1.
	DayProgression.state.reset()
	EvidenceState.reset()
	ClaudeDialogue.start_new_session()


func current_day() -> int:
	return DayProgression.state.current_day


func _on_day_changed(_previous: int, day: int) -> void:
	day_changed.emit(day)
