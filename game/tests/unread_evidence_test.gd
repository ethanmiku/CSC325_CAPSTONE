extends Node

const JOURNAL = preload("res://ui/evidence_journal/evidence_journal.tscn")
var _failures := 0

func _ready() -> void:
	await get_tree().process_frame
	EvidenceState.reset()
	var journal: EvidenceJournal = JOURNAL.instantiate()
	add_child(journal)
	_check(not is_instance_valid(journal._new_evidence_highlight), "An empty journal has no new-evidence reminder")
	var first := _clue(&"unread_first")
	var second := _clue(&"unread_second")
	var third := _clue(&"unread_third")
	EvidenceState.discover(first)
	_check(journal._new_evidence_highlight.visible and EvidenceState.unread_count() == 1, "The first discovery highlights Clues")
	var cue_style := journal._new_evidence_highlight.get_theme_stylebox("panel") as StyleBoxFlat
	var tab_style := journal.tab_button.get_theme_stylebox("normal") as StyleBoxFlat
	_check(cue_style.border_width_top >= 4 and cue_style.border_color != tab_style.border_color,
		"The unread cue is wider and brighter than the normal tab frame")
	journal.set_open(true)
	_check(journal._new_evidence_highlight.visible, "Opening the list alone does not mark evidence reviewed")
	journal.found_entries.get_child(0).pressed.emit()
	_check(not journal._new_evidence_highlight.visible and EvidenceState.unread_count() == 0, "Viewing the only new clue clears the reminder")
	journal.set_open(false)
	EvidenceState.discover(second)
	_check(journal._new_evidence_highlight.visible and journal._attention_tween.is_running(), "The second discovery restarts the Clues highlight")
	_check(not journal.found_entries.get_child(0).get_node("UnreadHighlight").visible and journal.found_entries.get_child(1).get_node("UnreadHighlight").visible, "Only unread entries have new-evidence outlines")
	_check(not EvidenceState.discover(second) and EvidenceState.unread_count() == 1, "Duplicate inspection does not add unread records")
	EvidenceState.discover(third)
	journal.set_open(true)
	journal.found_entries.get_child(1).pressed.emit()
	_check(journal._new_evidence_highlight.visible and EvidenceState.is_unread(third.evidence_id), "Reading one clue preserves the reminder for other new clues")
	journal.free()
	journal = JOURNAL.instantiate()
	add_child(journal)
	_check(journal._new_evidence_highlight.visible and EvidenceState.unread_count() == 1, "A recreated journal retains unread evidence across room changes")
	journal.set_open(true)
	journal.found_entries.get_child(2).pressed.emit()
	_check(not journal._new_evidence_highlight.visible, "Reading all new evidence clears the reminder")
	_check(not EvidenceState.mark_reviewed(&"missing"), "Unknown evidence cannot be marked reviewed")
	EvidenceState.reset()
	_check(EvidenceState.unread_count() == 0 and not journal._new_evidence_highlight.visible, "New-game reset clears review state")
	EvidenceState.discover(first)
	_check(EvidenceState.unread_count() == 1 and journal._new_evidence_highlight.visible, "A new case can highlight the same clue again")
	print("Unread evidence tests: %d failures" % _failures)
	get_tree().quit(1 if _failures else 0)

func _clue(id: StringName) -> EvidenceData:
	var clue := EvidenceData.new()
	clue.evidence_id = id
	clue.evidence_name = String(id)
	clue.description = "A discovered clue to review."
	return clue

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
