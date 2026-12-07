extends Node
## One local playthrough. Survives scene changes; does not write to disk or Django.

signal evidence_discovered(evidence: EvidenceData)
signal review_state_changed
signal discoveries_reset

var journal_hint_close_count := 0
var _reviewed: Dictionary[StringName, bool] = {}
var _discovered: Dictionary[StringName, EvidenceData] = {}


func discover(evidence: EvidenceData) -> bool:
	if evidence == null or not evidence.is_valid() or not is_available(evidence) or is_discovered(evidence.evidence_id):
		return false
	_discovered[evidence.evidence_id] = evidence
	evidence_discovered.emit(evidence)
	return true


func is_available(evidence: EvidenceData) -> bool:
	if evidence.available_from_day > CaseProgression.current_day():
		return false
	for prerequisite_id in evidence.prerequisite_evidence_ids:
		if not is_discovered(prerequisite_id):
			return false
	return true


func is_discovered(evidence_id: StringName) -> bool:
	return _discovered.has(evidence_id)


func discovered_count() -> int:
	return _discovered.size()


## The array contains the authored clue resources in discovery order.
func get_discovered() -> Array[EvidenceData]:
	return _discovered.values()


func reset() -> void:
	journal_hint_close_count = 0
	_discovered.clear()
	_reviewed.clear()
	discoveries_reset.emit()


## Review state belongs to the playthrough so unread reminders survive room changes.
func is_unread(evidence_id: StringName) -> bool:
	return is_discovered(evidence_id) and not _reviewed.has(evidence_id)


func unread_count() -> int:
	return _discovered.size() - _reviewed.size()


func mark_reviewed(evidence_id: StringName) -> bool:
	if not is_unread(evidence_id):
		return false
	_reviewed[evidence_id] = true
	review_state_changed.emit()
	return true


func note_journal_closed() -> void:
	journal_hint_close_count = mini(journal_hint_close_count + 1, 2)
