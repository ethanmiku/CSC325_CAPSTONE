extends Room
## Entry point for the first investigation after the murder reveal.

const WATCH = preload("res://entities/evidence/blackwood_manor/broken_pocket_watch.tres")
const GOLD := Color("f3d17c")
const HIGHLIGHT_GOLD := Color("ffdf55")

enum Step { FIND, OPEN_JOURNAL, REVIEW, COMPLETE }

@onready var _watch: EvidenceObject = $PracticeWatch
@onready var _prompt_panel: PanelContainer = $Tutorial/Prompt
@onready var _prompt: Label = $Tutorial/Prompt/Margin/Label

var _display: EvidenceDisplay
var _journal: EvidenceJournal
var _journal_hints: Array[PanelContainer]
var _detail_hint: PanelContainer
var _continue: Button
var _clues_highlight: Panel
var _clues_pulse: Tween
var _step := Step.FIND
var _can_inspect_watch := false
var _marker_time := 0.0


func _ready() -> void:
	super._ready()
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

	_watch.draw.connect(_draw_watch)
	EvidenceState.evidence_discovered.connect(_on_evidence_discovered)
	_journal.clue_reviewed.connect(_on_clue_reviewed)
	_display.modal.visibility_changed.connect(_update_prompt)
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
	if _step != Step.FIND or evidence.evidence_id != WATCH.evidence_id:
		return
	_step = Step.OPEN_JOURNAL
	_watch.queue_redraw()
	_update_prompt()


func _on_journal_visibility_changed() -> void:
	if _step == Step.OPEN_JOURNAL and _journal.panel.visible:
		_step = Step.REVIEW
		_fade_clues_highlight()
	_update_prompt()


func _on_clue_reviewed(clue: EvidenceData) -> void:
	var show_review := _step == Step.REVIEW and clue.evidence_id == WATCH.evidence_id
	_detail_hint.visible = show_review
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
	_journal.visible = _step != Step.FIND
	for callout in _journal_hints:
		callout.visible = _step == Step.OPEN_JOURNAL or _step == Step.REVIEW
	_prompt_panel.visible = (
		_step != Step.COMPLETE and not _display.modal.visible and not _journal.panel.visible
	)
	if _step == Step.OPEN_JOURNAL or _step == Step.REVIEW:
		_prompt.text = "Watch collected. Open Clues to review it."
	if _step == Step.OPEN_JOURNAL and _prompt_panel.visible and _clues_highlight == null:
		_highlight_clues_button()


func _highlight_clues_button() -> void:
	_clues_highlight = Panel.new()
	_clues_highlight.name = "CluesHighlight"
	_clues_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	style.border_color = HIGHLIGHT_GOLD
	style.set_border_width_all(4)
	style.shadow_color = Color(1.0, 0.77, 0.14, 0.55)
	style.shadow_size = 7
	style.set_corner_radius_all(6)
	_clues_highlight.add_theme_stylebox_override("panel", style)
	_clues_highlight.draw.connect(_draw_clues_arrow)
	_journal.tab_button.add_child(_clues_highlight)
	_clues_highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, -3)

	_clues_pulse = _clues_highlight.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_clues_pulse.tween_property(_clues_highlight, "modulate:a", 0.7, 0.8)
	_clues_pulse.tween_property(_clues_highlight, "modulate:a", 1.0, 0.8)


func _draw_clues_arrow() -> void:
	var tip := Vector2(_clues_highlight.size.x / 2.0, _clues_highlight.size.y + 5.0)
	var tail := tip + Vector2(0, 36)
	var base := tip + Vector2(0, 16)
	var head := PackedVector2Array([tip, base + Vector2(-12, 0), base + Vector2(12, 0)])
	var outline := Color("302631")
	_clues_highlight.draw_line(tail, base, outline, 12.0, true)
	_clues_highlight.draw_line(tail, base, HIGHLIGHT_GOLD, 7.0, true)
	_clues_highlight.draw_colored_polygon(head, HIGHLIGHT_GOLD)
	head.append(tip)
	_clues_highlight.draw_polyline(head, outline, 3.0, true)


func _fade_clues_highlight() -> void:
	if not is_instance_valid(_clues_highlight):
		return
	_clues_pulse.kill()
	var fade := _clues_highlight.create_tween()
	fade.tween_property(_clues_highlight, "modulate:a", 0.0, 0.35)
	fade.tween_callback(_clues_highlight.queue_free)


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


func _draw_watch() -> void:
	_watch.draw_circle(Vector2.ZERO, 4.0, Color("302631"))
	_watch.draw_arc(Vector2.ZERO, 3.0, 0.0, TAU, 16, GOLD, 1.0, true)
	_watch.draw_line(Vector2.ZERO, Vector2(1, -2), GOLD, 1.0, true)
	if _step == Step.FIND:
		var radius := 9.0 + 1.5 * sin(_marker_time * 4.0)
		_watch.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, GOLD, 1.0, true)
		if not _can_inspect_watch:
			_draw_direction_arrow()


func _draw_direction_arrow() -> void:
	var player_center := _watch.to_local(_player.global_position) + Vector2(0, -10)
	var direction := -player_center.normalized()
	if direction.is_zero_approx():
		return
	var center := player_center + direction * 18.0
	var side := direction.orthogonal()
	var tip := center + direction * 8.0
	var base := center + direction * 2.0
	var tail := center - direction * 7.0
	var outline := Color("302631")
	var head := PackedVector2Array([tip, base + side * 4.0, base - side * 4.0])
	_watch.draw_line(tail, base, outline, 4.0, true)
	_watch.draw_line(tail, base, GOLD, 2.0, true)
	_watch.draw_colored_polygon(head, GOLD)
	head.append(tip)
	_watch.draw_polyline(head, outline, 1.0, true)
