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
	_clear_notices()
	# Day first, so clue availability and daily requirements recompute against Day 1.
	DayProgression.state.reset()
	EvidenceState.reset()
	ClaudeDialogue.start_new_session()


## Replaces the running case with a saved one. Returns false if a clue can't be restored;
## the caller then starts a new game so no partial case is left behind.
func restore_case(day: int, evidence: Array[EvidenceData]) -> bool:
	_clear_notices()
	# Day first, so later days' clues are available when they are rediscovered.
	DayProgression.state.restore_day(day)
	EvidenceState.reset()
	for clue in evidence:
		if not EvidenceState.discover(clue):
			return false
	if EvidenceState.get_discovered() != evidence:
		return false
	# The saved snapshot can predate interviews in its old dialogue session.
	ClaudeDialogue.start_new_session()
	# Fires today's events, so the current day's notices show once as a recap.
	DayProgression.state.evaluate_events()
	return true


func _clear_notices() -> void:
	DayProgression.clear_alert()
	var story_events := DayProgression.get_node_or_null("StoryEvents")
	if story_events != null:
		story_events.clear_notices()


func current_day() -> int:
	return DayProgression.state.current_day


func can_show_conclusion() -> bool:
	return current_day() == LAST_DAY and (
		EvidenceState.is_discovered(&"blackwood_brass_key")
		and EvidenceState.is_discovered(&"blackwood_financial_ledger")
	)


func _on_day_changed(_previous: int, day: int) -> void:
	day_changed.emit(day)
