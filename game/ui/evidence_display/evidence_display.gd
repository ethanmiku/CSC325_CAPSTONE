class_name EvidenceDisplay
extends CanvasLayer

const HUD_GAP := 8.0
const PLAYER_HEAD_OFFSET := Vector2(0, -31)
const NOTICE_GAP := 4.0
const NOTICE_HOLD_TIME := 1.35
const NOTICE_FADE_TIME := 0.35

@export var interactor: EvidenceInteractor
@export var journal_header: Control

@onready var clue_notice: Label = $ClueNoticeLayer/ClueNotice
@onready var journal: EvidenceJournal = $Root/EvidenceJournal
@onready var _notice_layer: CanvasLayer = $ClueNoticeLayer
@onready var _journal_panel_size := journal.panel.size

var _journal_open := false
var _notice_player: CharacterBody2D
var _notice_tween: Tween


func _ready() -> void:
	set_process(false)
	get_viewport().size_changed.connect(_resize_ui)
	if is_instance_valid(journal_header):
		journal_header.item_rect_changed.connect(_resize_ui)
		journal.tab_button.add_theme_font_size_override("font_size", journal_header.get_theme_font_size("font_size"))
		journal.tab_button.minimum_size_changed.connect(_resize_ui)
	_resize_ui()
	EvidenceState.discoveries_reset.connect(_hide_clue_notice)
	journal.tab_button.pressed.connect(_on_journal_pressed)
	if interactor == null:
		journal.tab_button.disabled = true
		push_warning("EvidenceDisplay needs an Interactor assigned in the Inspector.")
		return
	interactor.clue_found.connect(_show_clue_notice)
	interactor.display_open_changed.connect(_on_display_open_changed)
	interactor.tree_exiting.connect(_on_interactor_exiting)


func _exit_tree() -> void:
	if not is_instance_valid(interactor):
		return
	# Disconnect before dismissing: the child controls are already leaving the
	# tree and must not receive the resulting display updates.
	if interactor.clue_found.is_connected(_show_clue_notice):
		interactor.clue_found.disconnect(_show_clue_notice)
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
	_notice_layer.scale = scale
	$Root.size = viewport_size / ui_scale
	if is_instance_valid(journal_header):
		_layout_room_journal(viewport_size, ui_scale)
	else:
		# The evidence demo has its own tab placement and no Settings button.
		var available_height: float = $Root.size.y - journal.position.y - journal.panel.position.y - HUD_GAP
		journal.panel.size.y = minf(_journal_panel_size.y, available_height)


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


func _show_clue_notice(player: CharacterBody2D) -> void:
	if not player.is_inside_tree():
		return
	_hide_clue_notice()
	_notice_player = player
	clue_notice.modulate.a = 1.0
	clue_notice.show()
	_position_clue_notice()
	set_process(true)
	_notice_tween = create_tween()
	_notice_tween.tween_property(clue_notice, "modulate:a", 0.0, NOTICE_FADE_TIME).set_delay(NOTICE_HOLD_TIME)
	_notice_tween.tween_callback(_hide_clue_notice)


func _process(_delta: float) -> void:
	if not is_instance_valid(_notice_player) or not _notice_player.is_inside_tree():
		_hide_clue_notice()
		return
	_position_clue_notice()


func _position_clue_notice() -> void:
	# Project the player's head through the room camera into the scaled HUD.
	var head := _notice_player.get_global_transform_with_canvas() * PLAYER_HEAD_OFFSET
	var anchor := _notice_layer.get_final_transform().affine_inverse() * head
	var right_edge: float = $Root.size.x - clue_notice.size.x - NOTICE_GAP
	clue_notice.position = Vector2(
		clampf(anchor.x - clue_notice.size.x / 2.0, NOTICE_GAP, maxf(NOTICE_GAP, right_edge)),
		maxf(NOTICE_GAP, anchor.y - clue_notice.size.y - NOTICE_GAP)
	)


func _hide_clue_notice() -> void:
	if _notice_tween != null:
		_notice_tween.kill()
		_notice_tween = null
	_notice_player = null
	clue_notice.hide()
	set_process(false)


func _on_journal_pressed() -> void:
	if not is_instance_valid(interactor):
		return
	if _journal_open:
		interactor.dismiss()
		return
	# The display-lock signal is synchronous. Leave the tab enabled so it can close the journal.
	_journal_open = true
	if interactor.try_open_display():
		_hide_clue_notice()
		journal.set_open(true)
	else:
		_journal_open = false


func _on_display_open_changed(is_open: bool) -> void:
	journal.tab_button.disabled = is_open and not _journal_open
	if not is_open:
		_journal_open = false
		journal.set_open(false)


func _on_interactor_exiting() -> void:
	_journal_open = false
	journal.set_open(false)
	journal.tab_button.disabled = true
	_hide_clue_notice()
