extends Node

const LESSON = preload("res://maps/grand_study/grand_study.tscn")
var _failures := 0

func _ready() -> void:
	await get_tree().process_frame
	EvidenceState.reset()
	var ordinary = preload("res://ui/evidence_journal/evidence_journal.tscn").instantiate()
	get_tree().root.add_child(ordinary)
	for attempt in range(2):
		ordinary.set_open(true)
		ordinary.set_open(false)
	_check(EvidenceState.journal_hint_close_count == 0, "Ordinary journal closes preserve unseen tutorial hints")
	ordinary.free()
	TutorialProgress.resume_study_lesson = true
	var study = LESSON.instantiate()
	get_tree().root.add_child(study)
	var lesson = study.get_node("FirstClueTutorial")
	var journal: EvidenceJournal = lesson._journal
	EvidenceState.discover(lesson._watch.evidence)
	_check(journal.tab_button.get_node_or_null("CluesHighlight") == null,
		"The watch uses only the shared border highlight")
	for close_count in range(2):
		journal.tab_button.pressed.emit()
		_check(lesson._journal_hints[0].visible, "Guidance is available before the second close")
		journal.tab_button.pressed.emit()
		_check(EvidenceState.journal_hint_close_count == close_count + 1, "Count only actual open-to-closed transitions")
	journal.tab_button.pressed.emit()
	_check(not lesson._journal_hints[0].visible and not lesson._journal_hints[1].visible,
		"The third opening no longer shows instructional boxes")
	_check(EvidenceState.is_unread(lesson._watch.evidence.evidence_id),
		"Dismissing instructions does not mark unread evidence as reviewed")
	journal.found_entries.get_child(0).pressed.emit()
	_check(not lesson._detail_hint.visible, "Detail guidance also stays dismissed")
	study.free()
	study = LESSON.instantiate()
	get_tree().root.add_child(study)
	lesson = study.get_node("FirstClueTutorial")
	lesson._journal.tab_button.pressed.emit()
	_check(not lesson._journal_hints[0].visible, "Returning to the study does not restore dismissed boxes")
	EvidenceState.reset()
	_check(EvidenceState.journal_hint_close_count == 0, "A new case resets instructional dismissal")
	print("Tutorial hint limit tests: %d failures" % _failures)
	get_tree().quit(1 if _failures else 0)

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
