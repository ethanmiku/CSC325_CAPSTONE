extends CanvasLayer
## Room-owned, one-shot entry notice. Reading time pauses behind gameplay overlays.
const STORY_THEME = preload("res://ui/story_controls.tres")
const FADE_IN_SECONDS := 0.25
const HOLD_SECONDS := 4.0
const FADE_OUT_SECONDS := 0.6
const SPECIAL_NAMES := {
	"clara_bedroom": "Clara's Bedroom",
	"edmund_bedroom": "Edmund's Bedroom",
}
var room: Room
var panel: Panel
var room_label: Label
var _elapsed := 0.0
var _finished := false

func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = Panel.new()
	panel.theme = STORY_THEME
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#302020ee")
	style.border_color = Color("#d5af69")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	panel.add_theme_stylebox_override("panel", style)
	panel.name = "RoomEntryNotice"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	room_label = Label.new()
	room_label.name = "RoomName"
	room_label.add_theme_font_size_override("font_size", 28)
	room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	room_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	room_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(room_label)
	var key := String(room.get_meta("room_key", String(room.name).to_snake_case()))
	room_label.text = SPECIAL_NAMES.get(key, key.replace("_", " ").capitalize())
	panel.modulate.a = 0
	_layout()

func _process(delta: float) -> void:
	_layout()
	if _finished or not visible:
		return
	_elapsed += delta
	if _elapsed < FADE_IN_SECONDS:
		panel.modulate.a = _elapsed / FADE_IN_SECONDS
	elif _elapsed < FADE_IN_SECONDS + HOLD_SECONDS:
		panel.modulate.a = 1
	else:
		panel.modulate.a = 1 - clampf((_elapsed - FADE_IN_SECONDS - HOLD_SECONDS) / FADE_OUT_SECONDS, 0, 1)
		if _elapsed >= FADE_IN_SECONDS + HOLD_SECONDS + FADE_OUT_SECONDS:
			_finished = true
			hide()

func _layout() -> void:
	if not is_instance_valid(room):
		hide()
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var y := 72.0
	var display := room.get_node_or_null("EvidenceDisplay") as EvidenceDisplay
	var settings := room.get_node_or_null("SettingsOverlay/SettingsButton") as Control
	for control in [settings, display.journal.tab_button if display != null else null]:
		if control != null:
			var bounds: Rect2 = control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
			y = maxf(y, bounds.end.y + 12)
	visible = not _finished and not get_tree().paused and not RoomTransition.is_busy()
	if display != null and (display.journal.panel.visible or display.interactor.is_display_open):
		hide()
	var font := room_label.get_theme_font("font")
	var font_size := room_label.get_theme_font_size("font_size")
	var text_width := font.get_string_size(room_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var width := minf(text_width + 36, maxf(1, viewport_size.x - 32))
	room_label.position = Vector2(18, 8)
	room_label.size = Vector2(maxf(1, width - 36), 0)
	panel.size = Vector2(width, room_label.size.y + 16)
	panel.position = Vector2((viewport_size.x - width) * 0.5, y)

	var story_panel: Control = DayProgression.get_node("StoryEvents").panel
	if story_panel != null and story_panel.is_visible_in_tree():
		var story_bounds := story_panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, story_panel.size)
		if panel.get_global_rect().intersects(story_bounds):
			hide()
