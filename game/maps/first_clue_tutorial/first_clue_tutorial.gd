extends Room
## Entry point for the first investigation after the murder reveal.

const WATCH = preload("res://entities/evidence/blackwood_manor/broken_pocket_watch.tres")
const CLUE_MARKERS = preload("res://ui/tutorial/clue_markers.gd")
const GOLD := Color("f3d17c")
const HIGHLIGHT_GOLD := Color("ffdf55")

enum Step { FIND, OPEN_JOURNAL, REVIEW, COMPLETE }

@onready var _watch: EvidenceObject = $Entities/Clue_broken_pocket_watch
@onready var _opener: EvidenceObject = $Entities/Clue_bloodstained_letter_opener
@onready var _prompt_panel: PanelContainer = $Tutorial/Prompt
@onready var _prompt: Label = $Tutorial/Prompt/Margin/Label

var _clue_markers
var _callouts
var _opened_with_hints := false
var _display: EvidenceDisplay
var _journal: EvidenceJournal
var _journal_hints: Array[PanelContainer]
var _detail_hint: PanelContainer
var _continue: Button
var _step := Step.FIND
var _clue_to_review: EvidenceData
var _open_review: EvidenceData
var _reviewed_clues: Array[StringName] = []
var _guided_clue: EvidenceObject
var _can_inspect_clue := false
var _marker_time := 0.0


func _ready() -> void:
	super._ready()
	_clue_markers = CLUE_MARKERS.new()
	_clue_markers.name = "TutorialClueMarkers"
	_clue_markers.clues.assign([_watch, _opener])
	_clue_markers.player = _player
	add_child(_clue_markers)
	_display = $EvidenceDisplay
	_journal = _display.journal
	_callouts = preload("res://ui/tutorial/journal_callouts.gd").new()
	_callouts.journal = _journal
	_journal.add_child(_callouts)
	_journal_hints.assign([_callouts.found_hint, _callouts.missing_hint])
	_journal_hints[1].get_child(0).text = "These clues are still undiscovered. Keep exploring to find them."
	_detail_hint = _callouts.detail_hint
	_continue = Button.new()
	_continue.text = "Continue investigating"
	_continue.pressed.connect(_complete_review)
	_journal.detail.add_child(_continue)
	_detail_hint.hide()
	_continue.hide()

	EvidenceState.evidence_discovered.connect(_on_evidence_discovered)
	_journal.clue_reviewed.connect(_on_clue_reviewed)
	_journal.back_button.pressed.connect(_on_back_to_clues)
	_journal.panel.visibility_changed.connect(_on_journal_visibility_changed)

	for clue in EvidenceState.get_discovered():
		if _is_practice_clue(clue):
			TutorialProgress.record_clue_discovery(clue.evidence_id)
			if TutorialProgress.has_acknowledged_clue(clue.evidence_id):
				_reviewed_clues.append(clue.evidence_id)
	if not _reviewed_clues.is_empty():
		_step = Step.COMPLETE
	for clue in EvidenceState.get_discovered():
		if _is_practice_clue(clue) and not TutorialProgress.has_acknowledged_clue(clue.evidence_id):
			_begin_review(clue)
			break
	_update_resume_state()
	_update_prompt()



func _physics_process(delta: float) -> void:
	_guided_clue = _next_clue()
	if _guided_clue == null:
		return
	var player := _player as CharacterBody2D
	_can_inspect_clue = player.get_interact_target() == _guided_clue
	if _step == Step.FIND or _step == Step.COMPLETE:
		_prompt.text = (
			"Select ! (Interact) to inspect the clue." if _can_inspect_clue
			else "Follow the gold arrow to a clue on the study floor."
		)
	_marker_time += delta
	_watch.queue_redraw()
	_opener.queue_redraw()


func _next_clue() -> EvidenceObject:
	var watch_missing := not EvidenceState.is_discovered(WATCH.evidence_id)
	var opener_missing := not EvidenceState.is_discovered(_opener.evidence.evidence_id)
	if watch_missing and opener_missing:
		var watch_distance := _player.global_position.distance_squared_to(_watch.global_position)
		var opener_distance := _player.global_position.distance_squared_to(_opener.global_position)
		return _watch if watch_distance <= opener_distance else _opener
	if watch_missing:
		return _watch
	return _opener if opener_missing else null


func _is_practice_clue(evidence: EvidenceData) -> bool:
	return evidence.evidence_id == WATCH.evidence_id or evidence.evidence_id == _opener.evidence.evidence_id


func _begin_review(evidence: EvidenceData) -> void:
	_clue_to_review = evidence
	_callouts.clue_id = evidence.evidence_id
	_step = Step.OPEN_JOURNAL
	var found_hint := _journal_hints[0].get_child(0) as Label
	found_hint.text = "Select %s to review it." % evidence.evidence_name
	if _reviewed_clues.is_empty():
		found_hint.text = "Clues you collect appear here. " + found_hint.text


func _on_evidence_discovered(evidence: EvidenceData) -> void:
	_journal.show()
	if not _is_practice_clue(evidence):
		return
	TutorialProgress.record_clue_discovery(evidence.evidence_id)
	if _step == Step.FIND or _step == Step.COMPLETE:
		_begin_review(evidence)
	_watch.queue_redraw()
	_opener.queue_redraw()
	_update_prompt()


func _on_journal_visibility_changed() -> void:
	if _journal.panel.visible:
		_opened_with_hints = _journal_hints.any(func(hint): return hint.visible)
	elif _opened_with_hints:
		EvidenceState.note_journal_closed()
		_opened_with_hints = false
	if _step == Step.OPEN_JOURNAL and _journal.panel.visible:
		_step = Step.REVIEW
	_update_prompt()


func _on_clue_reviewed(clue: EvidenceData) -> void:
	var show_review := _step == Step.REVIEW and _is_practice_clue(clue) and not TutorialProgress.has_acknowledged_clue(clue.evidence_id)
	_open_review = clue if show_review else null
	_detail_hint.visible = show_review and _reviewed_clues.is_empty() and _hints_available()
	_continue.visible = show_review
	if _detail_hint.visible:
		var inference := (
			"The damage suggests a possible struggle before Edmund died." if clue.evidence_id == WATCH.evidence_id
			else "The bloodstain makes the opener worth comparing with other evidence."
		)
		(_detail_hint.get_child(0) as Label).text = "Clue details record what you observed. %s Use Back to clues to review another entry." % inference


func _complete_review() -> void:
	if _step != Step.REVIEW or not _continue.is_visible_in_tree():
		return
	_acknowledge_review()
	_display.interactor.dismiss()


func _on_back_to_clues() -> void:
	# Back already switched to the list. The local visibility flag still identifies the tutorial detail.
	if _step != Step.REVIEW or not _continue.visible:
		return
	_acknowledge_review()
	if _step == Step.OPEN_JOURNAL:
		_step = Step.REVIEW
	_update_prompt()


func _acknowledge_review() -> void:
	if _open_review == null or not TutorialProgress.acknowledge_clue(_open_review.evidence_id):
		return
	_reviewed_clues.append(_open_review.evidence_id)
	_open_review = null
	if _reviewed_clues.size() == 2:
		DayProgressionGuide.begin()
	_step = Step.COMPLETE
	for clue in EvidenceState.get_discovered():
		if _is_practice_clue(clue) and not _reviewed_clues.has(clue.evidence_id):
			_begin_review(clue)
			break
	_watch.queue_redraw()
	_opener.queue_redraw()
	_detail_hint.hide()
	_continue.hide()
	_update_resume_state()


func _update_resume_state() -> void:
	TutorialProgress.resume_study_lesson = not (
		TutorialProgress.has_acknowledged_clue(WATCH.evidence_id)
		and TutorialProgress.has_acknowledged_clue(_opener.evidence.evidence_id)
	)


func _update_prompt() -> void:
	_journal.visible = EvidenceState.discovered_count() > 0
	var review_pending := _step == Step.OPEN_JOURNAL or _step == Step.REVIEW
	_journal.set_highlighted_clue(_clue_to_review.evidence_id if review_pending else &"")
	_journal_hints[0].visible = review_pending and _hints_available()
	_journal_hints[1].visible = review_pending and _reviewed_clues.is_empty() and _hints_available()
	var guidance_pending := review_pending or _next_clue() != null
	_prompt_panel.hide()
	if _step == Step.COMPLETE and guidance_pending:
		_prompt.text = "Follow the gold arrow to the other clue."
	if _step == Step.OPEN_JOURNAL or _step == Step.REVIEW:
		_prompt.text = "%s collected. Open Clues to review it." % _clue_to_review.evidence_name





func _hints_available() -> bool:
	return EvidenceState.journal_hint_close_count < 2
