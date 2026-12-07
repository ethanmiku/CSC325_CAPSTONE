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


func current_day() -> int:
	return DayProgression.state.current_day


func _on_day_changed(_previous: int, day: int) -> void:
	day_changed.emit(day)
