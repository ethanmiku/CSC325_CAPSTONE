class_name EvidenceJournal
extends Control
## Figma Clue Log (76:242). Presentation only; EvidenceState owns collected clues.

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

const GOLD = Color("f0c75e")
const BODY_FONT_SIZE := 16


func _ready() -> void:
	# Keep the journal text sharp as the HUD scales to the viewport.
	var journal_theme := theme.duplicate() as Theme
	var journal_font := theme.default_font.duplicate() as FontFile
	journal_font.oversampling = 2.0
	journal_theme.default_font = journal_font
	theme = journal_theme
	EvidenceState.evidence_discovered.connect(_on_evidence_collected)
	EvidenceState.discoveries_reset.connect(refresh)
	refresh()


func set_open(value: bool) -> void:
	panel.visible = value
	if value:
		scroll.scroll_vertical = 0
		tab_button.grab_focus()


func _on_evidence_collected(_evidence: EvidenceData) -> void:
	refresh()


func refresh() -> void:
	var entries := EvidenceState.get_discovered()
	var total := maxi(expected_clue_count, entries.size())
	tab_button.text = "CLUES  %d / %d" % [entries.size(), total]
	found_label.text = "FOUND  %d" % entries.size()
	missing_label.text = "MISSING  %d" % (total - entries.size())
	# Compact spacing keeps the eight empty slots in view.
	section_gap.custom_minimum_size.y = 8 if entries.is_empty() else 18
	missing_entries.add_theme_constant_override("separation", 3 if entries.is_empty() else 4)
	_clear_rows(found_entries)
	_clear_rows(missing_entries)
	if entries.is_empty():
		found_entries.add_child(_text("No clues discovered yet.", BODY_FONT_SIZE))
	for index in entries.size():
		var clue := entries[index]
		var entry := VBoxContainer.new()
		entry.add_theme_constant_override("separation", 7)
		entry.add_child(_row("%02d" % (index + 1), clue.evidence_name, true))
		var detail := clue.description
		if not clue.location.is_empty():
			detail += "\nLocation: %s" % clue.location
		entry.add_child(_text(detail, BODY_FONT_SIZE))
		found_entries.add_child(entry)
	for index in range(entries.size(), total):
		missing_entries.add_child(_row("?", "Unknown clue %02d" % (index + 1), false))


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


func _row(badge_text: String, title: String, found: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	var badge := Panel.new()
	badge.custom_minimum_size = Vector2(24, 24)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", get_theme_stylebox("clue_badge", "Panel"))
	var number := Label.new()
	number.text = badge_text
	number.add_theme_font_size_override("font_size", 14 if found else BODY_FONT_SIZE)
	number.add_theme_color_override("font_color", GOLD)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(number)
	number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_child(badge)
	var title_label := _text(title, 17 if found else BODY_FONT_SIZE)
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title_label)
	return row
