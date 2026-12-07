class_name EvidenceJournal
extends Control
## Figma Clue Log (76:242). Presentation only; EvidenceState owns collected clues.

signal clue_reviewed(clue: EvidenceData)

# The prototype shows eight slots. Set this to the authored case's clue count.
# This is a display target, never a collection limit or a source of clue identities.
@export_range(0, 1000) var expected_clue_count := 8

@onready var tab_button: Button = $JournalButton
@onready var panel: Panel = $Panel
@onready var scroll: ScrollContainer = $Panel/Scroll
@onready var found_label: Label = $Panel/Scroll/Content/Found
@onready var found_entries: VBoxContainer = $Panel/Scroll/Content/FoundEntries
@onready var missing_label: Label = $Panel/Scroll/Content/Missing
@onready var missing_entries: VBoxContainer = $Panel/Scroll/Content/MissingEntries
@onready var section_gap: Control = $Panel/Scroll/Content/SectionGap
@onready var detail: VBoxContainer = %Detail
@onready var back_button: Button = %BackButton
@onready var detail_scroll: ScrollContainer = %DetailScroll
@onready var detail_title: Label = %DetailTitle
@onready var detail_description: Label = %DetailDescription
@onready var detail_location: Label = %DetailLocation

const GOLD = Color("d5af69")
const ATTENTION = Color("fff1bd")
const MUTED_IVORY = Color("d7c3a4")
const BODY_FONT_SIZE := 17
const BADGE_SIZE := 26.0
const COMPACT_BADGE_SIZE := 22.0


var _new_evidence_highlight: Panel
var _attention_tween: Tween
var _reviewed_entry: Button
var _highlighted_clue_id: StringName


func _ready() -> void:
	back_button.pressed.connect(_back_to_entries)
	EvidenceState.evidence_discovered.connect(_on_evidence_collected)
	EvidenceState.discoveries_reset.connect(_on_discoveries_reset)
	EvidenceState.review_state_changed.connect(_refresh_attention)
	refresh()


func set_open(value: bool) -> void:
	panel.visible = value
	_show_entries()
	if value:
		scroll.scroll_vertical = 0
		tab_button.grab_focus()


func _on_evidence_collected(_evidence: EvidenceData) -> void:
	refresh()


func _on_discoveries_reset() -> void:
	_show_entries()
	refresh()
	if panel.visible:
		scroll.scroll_vertical = 0
		tab_button.grab_focus()


func refresh() -> void:
	var entries := EvidenceState.get_discovered()
	var total := maxi(expected_clue_count, entries.size())
	tab_button.text = "CLUES  %d / %d" % [entries.size(), total]
	found_label.text = "FOUND  %d" % entries.size()
	missing_label.text = "MISSING  %d" % (total - entries.size())
	var compact := entries.is_empty()
	section_gap.custom_minimum_size.y = 4 if compact else 12
	# Keep all eight placeholders visible on an empty phone-sized journal.
	$Panel/Scroll/Content.add_theme_constant_override("separation", 2 if compact else 4)
	missing_entries.add_theme_constant_override("separation", 2 if compact else 3)
	var missing_style := get_theme_stylebox("missing_row", "PanelContainer")
	var missing_badge_size := BADGE_SIZE
	if compact:
		missing_style = missing_style.duplicate() as StyleBoxFlat
		missing_style.set_content_margin(SIDE_TOP, 0)
		missing_style.set_content_margin(SIDE_BOTTOM, 0)
		missing_badge_size = COMPACT_BADGE_SIZE
	_clear_rows(found_entries)
	_clear_rows(missing_entries)
	if compact:
		var empty_message := _text("No clues discovered yet.", BODY_FONT_SIZE)
		empty_message.add_theme_color_override("font_color", MUTED_IVORY)
		found_entries.add_child(empty_message)
	for index in entries.size():
		found_entries.add_child(_clue_button(entries[index], index + 1))
	for index in range(entries.size(), total):
		missing_entries.add_child(_missing_row(index + 1, missing_style, missing_badge_size))
	_refresh_attention()


func set_highlighted_clue(clue_id: StringName) -> void:
	if _highlighted_clue_id == clue_id:
		return
	_highlighted_clue_id = clue_id
	for entry: Button in found_entries.get_children().filter(func(row: Node): return row is Button):
		_update_entry_highlight(entry)


func _update_entry_highlight(entry: Button) -> void:
	var highlight: Panel = entry.get_node("TutorialHighlight")
	highlight.visible = _highlighted_clue_id != &"" and entry.get_meta(&"evidence_id") == _highlighted_clue_id


func _review_clue(clue: EvidenceData, entry: Button) -> void:
	_reviewed_entry = entry
	EvidenceState.mark_reviewed(clue.evidence_id)
	detail_title.text = clue.evidence_name
	detail_description.text = clue.description
	detail_location.text = "Location: %s" % clue.location
	detail_location.visible = not clue.location.is_empty()
	scroll.hide()
	detail.show()
	detail_scroll.scroll_vertical = 0
	back_button.grab_focus()
	clue_reviewed.emit(clue)


func _back_to_entries() -> void:
	var entry := _reviewed_entry
	_show_entries()
	if is_instance_valid(entry) and entry.is_visible_in_tree():
		entry.grab_focus()
	else:
		tab_button.grab_focus()


func _show_entries() -> void:
	detail.hide()
	scroll.show()
	_reviewed_entry = null


func _clear_rows(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _text(value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _clue_button(clue: EvidenceData, slot: int) -> Button:
	var entry := Button.new()
	entry.theme_type_variation = &"ClueEntry"
	entry.text = clue.evidence_name
	entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
	entry.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	entry.custom_minimum_size.y = 42
	var badge := _badge("%02d" % slot, 14)
	entry.add_child(badge)
	badge.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	badge.offset_left = 8
	badge.offset_right = badge.offset_left + BADGE_SIZE
	badge.offset_top = -BADGE_SIZE / 2
	badge.offset_bottom = BADGE_SIZE / 2
	var unread_highlight := _make_unread_outline(2)
	unread_highlight.name = "UnreadHighlight"
	entry.add_child(unread_highlight)
	unread_highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	unread_highlight.visible = EvidenceState.is_unread(clue.evidence_id)
	entry.pressed.connect(_review_clue.bind(clue, entry))
	entry.set_meta(&"evidence_id", clue.evidence_id)
	var highlight := Panel.new()
	highlight.name = "TutorialHighlight"
	highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.835, 0.686, 0.412, 0.1)
	style.border_color = ATTENTION
	style.set_border_width_all(3)
	style.set_corner_radius_all(3)
	style.shadow_color = Color(0.835, 0.686, 0.412, 0.3)
	style.shadow_size = 5
	highlight.add_theme_stylebox_override("panel", style)
	entry.add_child(highlight)
	highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_update_entry_highlight(entry)
	return entry


func _missing_row(slot: int, style: StyleBox, badge_size: float) -> PanelContainer:
	var surface := PanelContainer.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	surface.add_child(row)
	row.add_child(_badge("?", BODY_FONT_SIZE, badge_size))
	var title_label := _text("Unknown clue %02d" % slot, BODY_FONT_SIZE)
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.add_theme_color_override("font_color", MUTED_IVORY)
	row.add_child(title_label)
	return surface


func _badge(value: String, font_size: int, badge_size := BADGE_SIZE) -> Panel:
	var badge := Panel.new()
	badge.custom_minimum_size = Vector2(badge_size, badge_size)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", get_theme_stylebox("clue_badge", "Panel"))
	var number := Label.new()
	number.text = value
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.add_theme_font_size_override("font_size", font_size)
	number.add_theme_color_override("font_color", GOLD)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(number)
	number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return badge


func _make_unread_outline(width: int) -> Panel:
	var outline := Panel.new()
	outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outline.z_index = 5
	var style := StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	style.border_color = ATTENTION
	style.set_border_width_all(width)
	style.set_corner_radius_all(5)
	outline.add_theme_stylebox_override("panel", style)
	return outline


func _refresh_attention() -> void:
	var has_unread := EvidenceState.unread_count() > 0
	if has_unread and not is_instance_valid(_new_evidence_highlight):
		_new_evidence_highlight = _make_unread_outline(4)
		_new_evidence_highlight.name = "NewEvidenceHighlight"
		tab_button.add_child(_new_evidence_highlight)
		_new_evidence_highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, -3)
	if is_instance_valid(_new_evidence_highlight):
		_new_evidence_highlight.visible = has_unread
		if has_unread and (_attention_tween == null or not _attention_tween.is_running()):
			_attention_tween = _new_evidence_highlight.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			_attention_tween.tween_property(_new_evidence_highlight, "modulate:a", 0.65, 0.65)
			_attention_tween.tween_property(_new_evidence_highlight, "modulate:a", 1.0, 0.65)
		elif not has_unread and _attention_tween != null:
			_attention_tween.kill()
	for entry in found_entries.get_children():
		var outline := entry.get_node_or_null("UnreadHighlight") as Panel
		if outline != null:
			outline.visible = EvidenceState.is_unread(entry.get_meta("evidence_id", &""))
