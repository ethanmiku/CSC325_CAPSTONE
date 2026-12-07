extends Control
## Tutorial-only callouts outside the evidence list; arrows follow live clue rows.
var journal: EvidenceJournal
var clue_id: StringName
var found_hint: PanelContainer
var missing_hint: PanelContainer
var detail_hint: PanelContainer
var _home := Rect2()
var _last_rect := Rect2()
var _adjusted := false
var _arrows: Array[PackedVector2Array] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 60
	found_hint = _make_box()
	missing_hint = _make_box()
	detail_hint = _make_box()

func _make_box() -> PanelContainer:
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var style := StyleBoxFlat.new()
	style.bg_color = Color("302020ee")
	style.border_color = Color("d5af69")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	box.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("ffebc6"))
	box.add_child(label)
	add_child(box)
	return box

func _process(_delta: float) -> void:
	var current := journal.panel.get_rect()
	if not _adjusted or current != _last_rect:
		_home = current
	visible = journal.panel.is_visible_in_tree()
	_arrows.clear()
	if not visible:
		journal.panel.position = _home.position
		journal.panel.size = _home.size
		_adjusted = false
		_last_rect = journal.panel.get_rect()
		return
	var inverse := get_global_transform().affine_inverse()
	var screen_left := (inverse * Vector2.ZERO).x + 8
	var home_top_left := inverse * (journal.get_global_transform() * _home.position)
	var panel_left := home_top_left.x
	var available := panel_left - screen_left - 24
	var narrow := available < 130
	var list_visible := journal.scroll.visible
	var active_box: PanelContainer = found_hint if list_visible else detail_hint
	var width := minf(220, maxf(130, available))
	var reserved := 0.0
	if narrow and active_box.visible:
		width = maxf(130, _home.size.x)
		active_box.size = Vector2(width, 0)
		reserved = minf(maxf(85, active_box.get_combined_minimum_size().y + 12), _home.size.y * 0.55)
	journal.panel.position = _home.position + Vector2(0, reserved)
	journal.panel.size = _home.size - Vector2(0, reserved)
	_adjusted = narrow
	_last_rect = journal.panel.get_rect()
	var panel_rect := journal.panel.get_global_rect()
	var panel_top := (inverse * panel_rect.position).y
	var target := journal.found_label.get_global_rect().get_center()
	for row in journal.found_entries.get_children():
		if row is Button and row.get_meta(&"evidence_id", &"") == clue_id:
			target = Vector2(row.get_global_rect().position.x, row.get_global_rect().get_center().y)
			break
	var local_target := inverse * target
	for box: PanelContainer in [found_hint, missing_hint, detail_hint]:
		box.modulate.a = 1.0 if (list_visible != (box == detail_hint)) else 0.0
		box.size = Vector2(width, 0)
		box.position = Vector2(panel_left - width - 24, maxf(panel_top, local_target.y - 40))
		if not box.visible or box.modulate.a == 0:
			continue
		if box == missing_hint:
			box.position.y = found_hint.position.y + found_hint.size.y + 14
		elif box == detail_hint:
			box.position.y = panel_top + 30
		if narrow:
			# Reserve space above the list instead of covering rows on portrait screens.
			box.position = home_top_left
			if box == missing_hint:
				box.modulate.a = 0
				continue
		if box == found_hint:
			var start := box.position + Vector2(box.size.x + 4, box.size.y * 0.5)
			if narrow:
				start = box.position + Vector2(box.size.x * 0.5, box.size.y + 2)
			var tip := Vector2(panel_left + 8, local_target.y)
			_arrows.append(PackedVector2Array([start, tip]))
	queue_redraw()

func _draw() -> void:
	for arrow in _arrows:
		var start := arrow[0]
		var tip := arrow[1]
		var direction := (tip - start).normalized()
		var side := direction.orthogonal()
		draw_line(start, tip, Color("302631"), 5, true)
		draw_line(start, tip, Color("d5af69"), 2, true)
		draw_colored_polygon(PackedVector2Array([tip, tip - direction * 9 + side * 5, tip - direction * 9 - side * 5]), Color("d5af69"))
