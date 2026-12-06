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

var _day := 1


func _ready() -> void:
	EvidenceState.evidence_discovered.connect(_on_evidence_discovered)
	EvidenceState.discoveries_reset.connect(_set_day.bind(1))


func current_day() -> int:
	return _day


func _on_evidence_discovered(evidence: EvidenceData) -> void:
	if _day == LAST_DAY or evidence.available_from_day != _day:
		return
	for clue in CLUES:
		if clue.available_from_day == _day and not EvidenceState.is_discovered(clue.evidence_id):
			return
	_set_day(_day + 1)


func _set_day(day: int) -> void:
	if _day == day:
		return
	_day = day
	DayProgression.set_displayed_day(day)
	day_changed.emit(day)
