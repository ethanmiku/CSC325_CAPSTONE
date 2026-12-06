extends CanvasLayer
## Explains the production Guest Room sleep flow; never advances gameplay itself.

signal lesson_finished

var completed := false
var _active := false
var _message: Label
var _reset_version := 0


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
	EvidenceState.discoveries_reset.connect(_refresh)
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
	var remaining: int = DayProgression.requirements.missing_count()
	var day := CaseProgression.current_day()
	if remaining > 0:
		_message.text = "Day %d: %d required clue(s) remain. Find today's clues before sleeping. Trying Sleep early shows what remains. When ready, go to the ground-floor Guest Room bed." % [day, remaining]
	else:
		_message.text = "Today's required clues are collected. Go to the ground-floor Guest Room bed and select Sleep. Confirm to begin the next day, or choose Keep investigating to stay here. Collecting clues alone does not advance the day."



func _on_day_changed(day: int) -> void:
	if not _active or completed or day < 2:
		return
	completed = true
	_message.text = "Day %d has begun! Confirming Sleep at the Guest Room bed advanced the investigation. Watch the day counter and continue investigating for new evidence." % day
	visible = get_tree().current_scene is Room
	var version := _reset_version
	var timer := get_tree().create_timer(5.0)
	# Do not hide a newly started guide if the case was reset during this message.
	timer.timeout.connect(func():
		if completed and version == _reset_version:
			_active = false
			hide()
			TutorialProgress.complete_step(&"day_progression")
			lesson_finished.emit())


## Explicit lesson reset for a coordinated new-game flow; clearing evidence alone does not rewind the day.
func _reset() -> void:
	_reset_version += 1
	_active = false
	completed = false
	hide()
