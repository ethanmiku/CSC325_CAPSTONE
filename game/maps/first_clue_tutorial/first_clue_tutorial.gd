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
var _opened_with_hints := false
var _display: EvidenceDisplay
var _journal: EvidenceJournal
var _journal_hints: Array[PanelContainer]
var _detail_hint: PanelContainer
var _continue: Button
var _step := Step.FIND
var _can_inspect_watch := false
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
	_journal_hints = [
		_add_callout_after(_journal.found_label, "Clues you collect appear here. Select the Broken Pocket Watch to review it."),
		_add_callout_after(_journal.missing_label, "These clues are still undiscovered. Keep exploring to find them."),
	]

	_detail_hint = _add_callout_after(_journal.detail_description, "Clue details record what you observed. The damage suggests a possible struggle before Edmund died. Use Back to clues to review another entry.")
	_continue = Button.new()
	_continue.text = "Continue investigating"
	_continue.pressed.connect(_complete_review)
	_journal.detail.add_child(_continue)
	_detail_hint.hide()
	_continue.hide()

	EvidenceState.evidence_discovered.connect(_on_evidence_discovered)
	_journal.clue_reviewed.connect(_on_clue_reviewed)
	_journal.panel.visibility_changed.connect(_on_journal_visibility_changed)

	if EvidenceState.is_discovered(WATCH.evidence_id):
		_step = Step.OPEN_JOURNAL
	_update_prompt()


func _physics_process(delta: float) -> void:
	if _step != Step.FIND:
		return
	var player := _player as CharacterBody2D
	_can_inspect_watch = player.get_interact_target() == _watch
	_prompt.text = "Select ! (Interact) to inspect the watch." if _can_inspect_watch else "Follow the gold arrow to the broken watch on the study floor."
	_marker_time += delta
	_watch.queue_redraw()


func _on_evidence_discovered(evidence: EvidenceData) -> void:
	_journal.show()
	if _step != Step.FIND or evidence.evidence_id != WATCH.evidence_id:
		return
	_step = Step.OPEN_JOURNAL
	_watch.queue_redraw()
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
	var show_review := _step == Step.REVIEW and clue.evidence_id == WATCH.evidence_id
	_detail_hint.visible = show_review and _hints_available()
	_continue.visible = show_review


func _complete_review() -> void:
	if _step != Step.REVIEW or not _continue.is_visible_in_tree():
		return
	_step = Step.COMPLETE
	_detail_hint.hide()
	_continue.hide()
	_update_prompt()
	_display.interactor.dismiss()


func _update_prompt() -> void:
	_journal.visible = EvidenceState.discovered_count() > 0
	for callout in _journal_hints:
		callout.visible = (_step == Step.OPEN_JOURNAL or _step == Step.REVIEW) and _hints_available()
	_prompt_panel.hide()
	if _step == Step.OPEN_JOURNAL or _step == Step.REVIEW:
		_prompt.text = "Watch collected. Open Clues to review it."





func _add_callout_after(anchor: Control, message: String) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("392b22")
	style.border_color = GOLD
	style.border_width_left = 2
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", style)

	var label := Label.new()
	label.text = message
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_font_size_override("font_size", 14)
	panel.add_child(label)
	var container := anchor.get_parent()
	container.add_child(panel)
	container.move_child(panel, anchor.get_index() + 1)
	return panel


func _hints_available() -> bool:
	return EvidenceState.journal_hint_close_count < 2
