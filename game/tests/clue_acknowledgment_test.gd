extends Node
const LESSON = preload("res://maps/grand_study/grand_study.tscn")
var failures := 0

func _ready() -> void:
	get_tree().root.size = Vector2i(1152, 648)
	await get_tree().process_frame
	EvidenceState.reset()
	TutorialProgress.resume_study_lesson = true
	var study = LESSON.instantiate()
	get_tree().root.add_child(study)
	var lesson = study.get_node("FirstClueTutorial")
	var clue_id: StringName = lesson._watch.evidence.evidence_id
	EvidenceState.discover(lesson._watch.evidence)
	lesson._journal.tab_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	check(lesson._journal_hints[0].get_global_rect().end.x < lesson._journal.panel.get_global_rect().position.x, "Instructions sit to the left of the journal")
	check(lesson._callouts._arrows.size() == 1, "An arrow targets the discovered clue")
	check(not lesson._journal.scroll.is_ancestor_of(lesson._journal_hints[0]), "Instructions no longer occupy the clue list")
	lesson._journal.found_entries.get_child(0).pressed.emit()
	check(not EvidenceState.is_unread(clue_id), "Reading clears unread status")
	lesson._journal.tab_button.pressed.emit()
	check(not TutorialProgress.has_acknowledged_clue(clue_id), "Closing the panel does not acknowledge the explanation")
	study.free()
	study = LESSON.instantiate()
	get_tree().root.add_child(study)
	lesson = study.get_node("FirstClueTutorial")
	check(lesson._step == lesson.Step.OPEN_JOURNAL, "Returning resumes the unacknowledged explanation")
	lesson._journal.tab_button.pressed.emit()
	lesson._journal.found_entries.get_child(0).pressed.emit()
	lesson._continue.pressed.emit()
	check(TutorialProgress.has_acknowledged_clue(clue_id), "Continue acknowledges the explanation")
	check(not TutorialProgress.acknowledge_clue(clue_id), "Duplicate acknowledgment cannot advance twice")
	study.free()
	study = LESSON.instantiate()
	get_tree().root.add_child(study)
	lesson = study.get_node("FirstClueTutorial")
	check(lesson._step == lesson.Step.COMPLETE, "Returning does not restart the acknowledged explanation")
	check(not lesson._journal_hints[0].visible, "Completed instructions stay dismissed")
	study.free()
	EvidenceState.reset()
	check(not TutorialProgress.has_acknowledged_clue(clue_id), "A new case resets acknowledgment")
	print("Clue acknowledgment and callout tests: %d failures" % failures)
	get_tree().quit(1 if failures else 0)

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
