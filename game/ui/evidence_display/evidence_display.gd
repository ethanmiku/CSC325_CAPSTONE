class_name EvidenceDisplay
extends CanvasLayer

const HUD_GAP := 8.0

@export var interactor: EvidenceInteractor
@export var journal_header: Control

@onready var modal: Control = %Modal
@onready var title_label: Label = %TitleLabel
@onready var description_label: Label = %DescriptionLabel
@onready var status_label: Label = %StatusLabel
@onready var close_button: Button = %CloseButton
@onready var description_scroll: ScrollContainer = %DescriptionScroll
@onready var journal: EvidenceJournal = $Root/EvidenceJournal
@onready var _journal_panel_size := journal.panel.size

var _journal_open := false


func _ready() -> void:
	get_viewport().size_changed.connect(_resize_ui)
	if is_instance_valid(journal_header):
		journal_header.item_rect_changed.connect(_resize_ui)
		journal.tab_button.add_theme_font_size_override("font_size", journal_header.get_theme_font_size("font_size"))
		journal.tab_button.minimum_size_changed.connect(_resize_ui)
	_resize_ui()
	modal.hide()
	close_button.pressed.connect(_on_close_pressed)
	journal.tab_button.pressed.connect(_on_journal_pressed)
	if interactor == null:
		journal.tab_button.disabled = true
		push_warning("EvidenceDisplay needs an Interactor assigned in the Inspector.")
		return
	interactor.investigation_completed.connect(_show_result)
	interactor.display_open_changed.connect(_on_display_open_changed)
	interactor.tree_exiting.connect(_on_interactor_exiting)


func _exit_tree() -> void:
	if not is_instance_valid(interactor):
		return
	# Disconnect before dismissing: the child controls are already leaving the
	# tree and must not receive the resulting display updates.
	if interactor.investigation_completed.is_connected(_show_result):
		interactor.investigation_completed.disconnect(_show_result)
	if interactor.display_open_changed.is_connected(_on_display_open_changed):
		interactor.display_open_changed.disconnect(_on_display_open_changed)
	if interactor.tree_exiting.is_connected(_on_interactor_exiting):
		interactor.tree_exiting.disconnect(_on_interactor_exiting)
	if interactor.is_inside_tree():
		interactor.dismiss()


func _resize_ui() -> void:
	# Keep controls readable in either orientation without changing world scaling.
	# The shorter screen edge represents 390 UI units.
	var viewport_size := get_viewport().get_visible_rect().size
	var ui_scale := minf(viewport_size.x, viewport_size.y) / 390.0
	scale = Vector2.ONE * ui_scale
	$Root.size = viewport_size / ui_scale
	if is_instance_valid(journal_header):
		_layout_room_journal(viewport_size, ui_scale)


func _layout_room_journal(viewport_size: Vector2, ui_scale: float) -> void:
	# Use viewport units for the tab so it lines up with Settings.
	var header := journal_header.get_rect()
	var tab_width := maxf(header.size.x, journal.tab_button.get_minimum_size().x)
	var tab_position := Vector2(header.position.x - HUD_GAP - tab_width, header.position.y)
	if tab_position.x < HUD_GAP:
		tab_position = Vector2(maxf(HUD_GAP, header.end.x - tab_width), header.end.y + HUD_GAP)
	journal.position = tab_position / ui_scale
	journal.tab_button.scale = Vector2.ONE / ui_scale
	journal.tab_button.size = Vector2(tab_width, header.size.y)

	var panel_top := header.size.y + HUD_GAP
	var panel_bounds := Rect2(
		Vector2(HUD_GAP, tab_position.y + panel_top),
		Vector2(viewport_size.x - 2.0 * HUD_GAP, viewport_size.y - tab_position.y - panel_top - HUD_GAP)
	)
	# Keep the list at the responsive UI scale so the clue text stays readable.
	var panel_size := (_journal_panel_size * ui_scale).min(panel_bounds.size)
	var panel_left := clampf(tab_position.x + tab_width - panel_size.x, panel_bounds.position.x, panel_bounds.end.x - panel_size.x)
	journal.panel.position = Vector2(panel_left - tab_position.x, panel_top) / ui_scale
	journal.panel.size = panel_size / ui_scale


func _show_result(title: String, description: String, already_discovered: bool) -> void:
	title_label.text = title
	description_label.text = description
	status_label.text = "Already discovered" if already_discovered else ""
	status_label.visible = already_discovered
	description_scroll.scroll_vertical = 0
	modal.show()
	close_button.grab_focus()


func _on_close_pressed() -> void:
	if is_instance_valid(interactor):
		interactor.dismiss()
	modal.hide()
	close_button.release_focus()


func _on_journal_pressed() -> void:
	if not is_instance_valid(interactor):
		return
	if _journal_open:
		interactor.dismiss()
		return
	# The display-lock signal is synchronous. Leave the tab enabled so it can close the journal.
	_journal_open = true
	if interactor.try_open_display():
		journal.set_open(true)
	else:
		_journal_open = false


func _on_display_open_changed(is_open: bool) -> void:
	journal.tab_button.disabled = is_open and not _journal_open
	if not is_open:
		_journal_open = false
		journal.set_open(false)
		modal.hide()


func _on_interactor_exiting() -> void:
	_journal_open = false
	journal.set_open(false)
	journal.tab_button.disabled = true
	modal.hide()
