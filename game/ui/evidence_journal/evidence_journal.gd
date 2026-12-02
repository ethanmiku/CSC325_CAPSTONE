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

const HEADING_FONT = preload("res://shared_assets/fonts/journal/Silkscreen-Bold.ttf")
const GOLD = Color("f0c75e")

var _panel_heading_font: FontFile


func _ready() -> void:
	# The panel scales independently of the viewport. Rasterize its pixel fonts
	# at full size even when a narrow viewport shrinks the rest of the HUD.
	var panel_theme := theme.duplicate() as Theme
	var body_font := theme.default_font.duplicate() as FontFile
	body_font.oversampling = 1.0
	panel_theme.default_font = body_font
	panel.theme = panel_theme
	_panel_heading_font = HEADING_FONT.duplicate() as FontFile
	_panel_heading_font.oversampling = 1.0
	found_label.add_theme_font_override("font", _panel_heading_font)
	missing_label.add_theme_font_override("font", _panel_heading_font)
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
	tab_button.text = "CLUES  %d / %d   ?" % [entries.size(), total]
	found_label.text = "FOUND  %d" % entries.size()
	missing_label.text = "MISSING  %d" % (total - entries.size())
	# The empty and populated Figma variants use slightly different row spacing.
	found_label.custom_minimum_size.y = 24 if entries.is_empty() else 26
	section_gap.custom_minimum_size.y = 11 if entries.is_empty() else 18
	missing_label.custom_minimum_size.y = 28 if entries.is_empty() else 25
	missing_entries.add_theme_constant_override("separation", 5 if entries.is_empty() else 4)
	_clear_rows(found_entries)
	_clear_rows(missing_entries)
	if entries.is_empty():
		var empty := _text("No clues discovered yet.", 13)
		empty.custom_minimum_size.y = 24
		found_entries.add_child(empty)
	for index in entries.size():
		var clue := entries[index]
		var entry := VBoxContainer.new()
		entry.add_theme_constant_override("separation", 7)
		entry.add_child(_row("%02d" % (index + 1), clue.evidence_name, true))
		var detail := clue.description
		if not clue.location.is_empty():
			detail += "\nLocation: %s" % clue.location
		var description := _text(detail, 12)
		description.custom_minimum_size.y = 25
		entry.add_child(description)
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
	row.custom_minimum_size.y = 22 if found else 18
	row.add_theme_constant_override("separation", 9)
	var badge := Panel.new()
	badge.custom_minimum_size = Vector2(18, 18)
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	badge.add_theme_stylebox_override("panel", get_theme_stylebox("clue_badge", "Panel"))
	var number := Label.new()
	number.text = badge_text
	number.add_theme_font_override("font", _panel_heading_font)
	number.add_theme_font_size_override("font_size", 10 if found else 15)
	number.add_theme_color_override("font_color", GOLD)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(number)
	number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_child(badge)
	row.add_child(_text(title, 13 if found else 12))
	return row
