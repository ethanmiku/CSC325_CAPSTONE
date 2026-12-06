extends CanvasLayer
## Explains CaseProgression; it never advances the day or defines requirements.

signal lesson_finished

var completed := false
var _active := false
var _message: Label


func _ready() -> void:
	layer = 25
	var panel := PanelContainer.new()
	panel.name = "DayProgressionHint"
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -260
	panel.offset_right = 260
	panel.offset_top = 70
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	_message = Label.new()
	_message.custom_minimum_size = Vector2(500, 0)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_color_override("font_color", Color("f3d17c"))
	_message.add_theme_font_size_override("font_size", 16)
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_message)
	CaseProgression.day_changed.connect(_on_day_changed)
	EvidenceState.evidence_discovered.connect(_refresh.unbind(1))
	EvidenceState.discoveries_reset.connect(_reset)
	get_tree().scene_changed.connect(_refresh)
	hide()


func begin() -> void:
	if completed or _active:
		return
	_active = true
	if CaseProgression.current_day() >= 2:
		_on_day_changed(CaseProgression.current_day())
	else:
		_refresh()


func _refresh() -> void:
	visible = _active and get_tree().current_scene is Room
	if not _active or completed:
		return
	var remaining := 0
	var day := CaseProgression.current_day()
	for clue in CaseProgression.CLUES:
		if clue.available_from_day == day and not EvidenceState.is_discovered(clue.evidence_id):
			remaining += 1
	_message.text = "Day %d: %d required clue(s) remain. Explore the manor and review Clues. The next day begins automatically when all of today's clues are found." % [day, remaining]


func _on_day_changed(day: int) -> void:
	if not _active or completed or day < 2:
		return
	completed = true
	_message.text = "Day %d has begun! Finding the required clues advanced the case automatically. Watch the day counter and continue investigating for new evidence." % day
	visible = get_tree().current_scene is Room
	var timer := get_tree().create_timer(5.0)
	# Do not hide a newly started guide if the case was reset during this message.
	timer.timeout.connect(func():
		if completed:
			_active = false
			hide()
			TutorialProgress.complete_step(&"day_progression")
			lesson_finished.emit())


func _reset() -> void:
	_active = false
	completed = false
	hide()
