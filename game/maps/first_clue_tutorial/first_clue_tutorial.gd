extends Room
## Entry point for the first investigation after the murder reveal.

const WATCH = preload("res://entities/evidence/blackwood_manor/broken_pocket_watch.tres")
const CONNECTIONS = preload("res://ui/evidence_journal/evidence_connections.gd")
const GOLD := Color("f3d17c")
const HIGHLIGHT_GOLD := Color("ffdf55")

enum Step { FIND, OPEN_JOURNAL, REVIEW, COMPLETE }

@onready var _watch: EvidenceObject = $PracticeWatch
@onready var _opener: EvidenceObject = $PracticeOpener
@onready var _prompt_panel: PanelContainer = $Tutorial/Prompt
@onready var _prompt: Label = $Tutorial/Prompt/Margin/Label

var _display: EvidenceDisplay
var _journal: EvidenceJournal
var _journal_hints: Array[PanelContainer]
var _detail_hint: PanelContainer
var _continue: Button
var _connect_button: Button
var _connections: CONNECTIONS
var _connection_complete := false
var _clues_highlight: Panel
var _clues_pulse: Tween
var _step := Step.FIND
var _clue_to_review: EvidenceData
var _reviewed_clues: Array[StringName] = []
var _guided_clue: EvidenceObject
var _can_inspect_clue := false
var _marker_time := 0.0


func _ready() -> void:
	super._ready()
	_display = $EvidenceDisplay
	_journal = _display.journal
	_journal_hints = [
		_add_callout_after(_journal.found_label, ""),
		_add_callout_after(_journal.missing_label, "These clues are still undiscovered. Keep exploring to find them."),
	]

	_detail_hint = _add_callout_after(_journal.detail_description, "")
	_continue = Button.new()
	_continue.text = "Continue investigating"
	_continue.pressed.connect(_complete_review)
	_journal.detail.add_child(_continue)
	_detail_hint.hide()
	_continue.hide()

	_setup_connections()
	_watch.draw.connect(_draw_watch)
	_opener.draw.connect(_draw_opener)
	EvidenceState.evidence_discovered.connect(_on_evidence_discovered)
	_journal.clue_reviewed.connect(_on_clue_reviewed)
	_display.modal.visibility_changed.connect(_update_prompt)
	_journal.panel.visibility_changed.connect(_on_journal_visibility_changed)

	for clue in EvidenceState.get_discovered():
		if _is_practice_clue(clue):
			_begin_review(clue)
			break
	_update_prompt()


func _setup_connections() -> void:
	_connect_button = Button.new()
	_connect_button.text = "Connect clues"
	_connect_button.pressed.connect(_open_connections)
	var content := _journal.found_entries.get_parent()
	content.add_child(_connect_button)
	content.move_child(_connect_button, 0)

	_connections = CONNECTIONS.new()
	_journal.panel.add_child(_connections)
	_connections.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	_connections.closed.connect(_close_connections)
	_connections.acknowledged.connect(_complete_connection)


func _open_connections() -> void:
	if not _connection_available() or not _journal.panel.visible:
		return
	_journal.scroll.hide()
	_connections.open(EvidenceState.get_discovered(), [WATCH.evidence_id, _opener.evidence.evidence_id])


func _close_connections() -> void:
	_connections.hide()
	_journal.scroll.show()
	if _connect_button.is_visible_in_tree():
		_connect_button.grab_focus()


func _complete_connection() -> void:
	_connection_complete = true
	_close_connections()
	_update_prompt()
	_display.interactor.dismiss()


func _connection_available() -> bool:
	return (
		_step == Step.COMPLETE and not _connection_complete
		and EvidenceState.is_discovered(WATCH.evidence_id)
		and EvidenceState.is_discovered(_opener.evidence.evidence_id)
	)


func _draw_opener() -> void:
	_opener.draw_line(Vector2(-6, 4), Vector2(6, -4), Color("302631"), 4.0, true)
	_opener.draw_line(Vector2(-6, 4), Vector2(1, 0), GOLD, 2.0, true)
	_opener.draw_line(Vector2(1, 0), Vector2(6, -4), Color("e9e2d4"), 2.0, true)
	_draw_clue_marker(_opener)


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
	_step = Step.OPEN_JOURNAL
	var found_hint := _journal_hints[0].get_child(0) as Label
	found_hint.text = "Clues you collect appear here. Select %s to review it." % evidence.evidence_name
	var detail_hint := _detail_hint.get_child(0) as Label
	var inference := (
		"The damage suggests a possible struggle before Edmund died." if evidence.evidence_id == WATCH.evidence_id
		else "The bloodstain makes the opener worth comparing with other evidence."
	)
	detail_hint.text = "Clue details record what you observed. %s Use Back to clues to review another entry." % inference


func _on_evidence_discovered(evidence: EvidenceData) -> void:
	if not _is_practice_clue(evidence):
		return
	if _step == Step.FIND or _step == Step.COMPLETE:
		_begin_review(evidence)
	_watch.queue_redraw()
	_opener.queue_redraw()
	_update_prompt()


func _on_journal_visibility_changed() -> void:
	if not _journal.panel.visible and _connections.visible:
		_close_connections()
	if _step == Step.OPEN_JOURNAL and _journal.panel.visible:
		_step = Step.REVIEW
	if _journal.panel.visible:
		_fade_clues_highlight()
	elif _step == Step.REVIEW and _journal.detail.visible and _continue.visible:
		# The panel closes before the journal clears its selected detail.
		_acknowledge_review()
	_update_prompt()


func _on_clue_reviewed(clue: EvidenceData) -> void:
	var show_review := _step == Step.REVIEW and clue.evidence_id == _clue_to_review.evidence_id
	_detail_hint.visible = show_review
	_continue.visible = show_review


func _complete_review() -> void:
	if _step != Step.REVIEW or not _continue.is_visible_in_tree():
		return
	_acknowledge_review()
	_display.interactor.dismiss()


func _acknowledge_review() -> void:
	_reviewed_clues.append(_clue_to_review.evidence_id)
	_step = Step.COMPLETE
	for clue in EvidenceState.get_discovered():
		if _is_practice_clue(clue) and not _reviewed_clues.has(clue.evidence_id):
			_begin_review(clue)
			break
	_watch.queue_redraw()
	_opener.queue_redraw()
	_detail_hint.hide()
	_continue.hide()


func _update_prompt() -> void:
	_journal.visible = _step != Step.FIND
	var review_pending := _step == Step.OPEN_JOURNAL or _step == Step.REVIEW
	_journal.set_highlighted_clue(_clue_to_review.evidence_id if review_pending else &"")
	for callout in _journal_hints:
		callout.visible = review_pending
	_prompt_panel.visible = (
		not _connection_complete and not _display.modal.visible and not _journal.panel.visible
	)
	_connect_button.visible = _connection_available()
	if _step == Step.COMPLETE:
		_prompt.text = "Open Clues and select Connect clues." if _connection_available() else "Follow the gold arrow to the other clue."
	if _step == Step.OPEN_JOURNAL or _step == Step.REVIEW:
		_prompt.text = "%s collected. Open Clues to review it." % _clue_to_review.evidence_name
	if (_step == Step.OPEN_JOURNAL or _step == Step.REVIEW) and _prompt_panel.visible and _clues_highlight == null:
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
	_clues_highlight.draw.connect(_draw_clues_arrow.bind(_clues_highlight))
	_journal.tab_button.add_child(_clues_highlight)
	_clues_highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, -3)

	_clues_pulse = _clues_highlight.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_clues_pulse.tween_property(_clues_highlight, "modulate:a", 0.7, 0.8)
	_clues_pulse.tween_property(_clues_highlight, "modulate:a", 1.0, 0.8)


func _draw_clues_arrow(highlight: Panel) -> void:
	var tip := Vector2(highlight.size.x / 2.0, highlight.size.y + 5.0)
	var tail := tip + Vector2(0, 36)
	var base := tip + Vector2(0, 16)
	var head := PackedVector2Array([tip, base + Vector2(-12, 0), base + Vector2(12, 0)])
	var outline := Color("302631")
	highlight.draw_line(tail, base, outline, 12.0, true)
	highlight.draw_line(tail, base, HIGHLIGHT_GOLD, 7.0, true)
	highlight.draw_colored_polygon(head, HIGHLIGHT_GOLD)
	head.append(tip)
	highlight.draw_polyline(head, outline, 3.0, true)


func _fade_clues_highlight() -> void:
	if not is_instance_valid(_clues_highlight):
		return
	_clues_pulse.kill()
	var fade := _clues_highlight.create_tween()
	fade.tween_property(_clues_highlight, "modulate:a", 0.0, 0.35)
	fade.tween_callback(_clues_highlight.queue_free)
	_clues_highlight = null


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
	_draw_clue_marker(_watch)


func _draw_clue_marker(clue: EvidenceObject) -> void:
	if EvidenceState.is_discovered(clue.evidence.evidence_id):
		return
	var radius := 9.0 + 1.5 * sin(_marker_time * 4.0)
	clue.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, GOLD, 1.0, true)
	if clue == _guided_clue and not _can_inspect_clue:
		_draw_direction_arrow(clue)


func _draw_direction_arrow(clue: EvidenceObject) -> void:
	var player_center := clue.to_local(_player.global_position) + Vector2(0, -10)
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
	clue.draw_line(tail, base, outline, 4.0, true)
	clue.draw_line(tail, base, GOLD, 2.0, true)
	clue.draw_colored_polygon(head, GOLD)
	head.append(tip)
	clue.draw_polyline(head, outline, 1.0, true)
