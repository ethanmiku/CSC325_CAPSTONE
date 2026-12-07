extends Node
## One local playthrough. Survives scene changes; does not write to disk or Django.

signal evidence_discovered(evidence: EvidenceData)
signal discoveries_reset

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
	_discovered.clear()
	discoveries_reset.emit()
