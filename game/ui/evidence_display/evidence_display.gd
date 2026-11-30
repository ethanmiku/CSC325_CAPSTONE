class_name EvidenceDisplay
extends CanvasLayer

@export var interactor: EvidenceInteractor
@export var journal_header: Control

@onready var modal: Control = %Modal
@onready var title_label: Label = %TitleLabel
@onready var description_label: Label = %DescriptionLabel
@onready var status_label: Label = %StatusLabel
@onready var close_button: Button = %CloseButton
@onready var description_scroll: ScrollContainer = %DescriptionScroll
@onready var journal: EvidenceJournal = $Root/EvidenceJournal
@onready var _journal_panel_bottom := journal.panel.offset_bottom

var _journal_open := false


func _ready() -> void:
	get_viewport().size_changed.connect(_resize_ui)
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
	var ui_size := viewport_size / ui_scale
	$Root.size = ui_size
	if is_instance_valid(journal_header):
		# Leave room for the Settings button above the journal in gameplay rooms.
		journal.position.y = journal_header.get_rect().end.y / ui_scale + 8.0
		journal.panel.offset_bottom = minf(_journal_panel_bottom, ui_size.y - journal.position.y - 8.0)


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
