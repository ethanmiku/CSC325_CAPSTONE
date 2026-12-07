extends CanvasLayer
## Instruction only: never changes evidence, day, or the actual case outcome.

signal tutorial_completed

const EXPLANATION := "To solve the case, investigate the manor, collect and review its evidence, and uncover what happened to Edmund. Collect each day's required clues, then confirm Sleep at the Guest Room bed to advance through the investigation's three days. Advancing a day is not the same as solving the case. On Day 3, find the Brass Key and Financial Ledger to reach the final evidence and case resolution.\n\nThis lesson only explains your goal. Acknowledging it completes the tutorial, not the actual case."
var _panel: PanelContainer
var _message: Label
var _acknowledge: Button

func _ready() -> void:
	layer = 26
	_panel = PanelContainer.new()
	_panel.name = "WinConditionLesson"
	var style := StyleBoxFlat.new()
	style.bg_color = Color("21191cf5")
	style.border_color = Color("f3d17c")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	_panel.add_theme_stylebox_override("panel", style)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.offset_left = -280
	_panel.offset_right = 280
	_panel.offset_top = 85
	add_child(_panel)
	var contents := VBoxContainer.new()
	_panel.add_child(contents)
	_message = Label.new()
	_message.custom_minimum_size = Vector2(540, 0)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_font_size_override("font_size", 18)
	_message.add_theme_color_override("font_color", Color("f3d17c"))
	contents.add_child(_message)
	_acknowledge = Button.new()
	_acknowledge.text = "I understand - finish tutorial"
	_acknowledge.pressed.connect(_complete)
	contents.add_child(_acknowledge)
	DayProgressionGuide.lesson_finished.connect(begin)
	TutorialProgress.progress_reset.connect(hide)
	get_tree().scene_changed.connect(_refresh_visibility)
	hide()

func _process(_delta: float) -> void:
	if not visible or not _panel.visible:
		return
	var story_panel: PanelContainer = DayProgression.get_node("StoryEvents").panel
	_panel.offset_top = story_panel.get_rect().end.y + 8.0 if story_panel.visible else 85.0

func begin() -> void:
	if TutorialProgress.is_completed(&"win_condition"):
		return
	_message.text = EXPLANATION
	_acknowledge.show()
	show()
	_refresh_visibility()

func _complete() -> void:
	if not visible or not _acknowledge.visible or TutorialProgress.is_completed(&"win_condition"):
		return
	TutorialProgress.complete_step(&"win_condition")
	TutorialProgress.complete_step(&"tutorial")
	_message.text = "Tutorial complete! Continue investigating to solve the actual case."
	_acknowledge.hide()
	tutorial_completed.emit()
	get_tree().create_timer(5.0).timeout.connect(func():
		if TutorialProgress.is_completed(&"win_condition"):
			hide())

func _refresh_visibility() -> void:
	_panel.visible = get_tree().current_scene is Room
