extends CanvasLayer
## Persistent gameplay UI and the single shared progression state.
const ProgressionState = preload("res://progression/day_progression_state.gd")
var state := ProgressionState.new()
var day_label: Label
var status_label: Label
var _displayed_day := 1
var requirements: Node
const ALERT_SECONDS := 4.0
const ALERT_FADE_SECONDS := 0.4
var alert_panel: PanelContainer
var _alert_remaining := 0.0
var _day_caption: VBoxContainer


func _ready() -> void:
    layer = 15
    hide()
    get_tree().scene_changed.connect(_update_visibility)
    _update_visibility.call_deferred()
    var serif: Font = preload("res://ui/story_serif.tres")
    var column := VBoxContainer.new()
    _day_caption = column
    column.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    add_child(column)
    column.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    column.grow_vertical = Control.GROW_DIRECTION_BEGIN
    column.offset_left = 26
    column.offset_right = 222
    column.offset_top = -18
    column.offset_bottom = -18
    column.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_theme_constant_override("separation", 0)

    day_label = Label.new()
    day_label.name = "DayLabel"
    day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    style_caption(day_label, serif, 36)
    column.add_child(day_label)

    var rule := Control.new()
    rule.custom_minimum_size = Vector2(88, 8)
    rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_child(rule)
    rule.draw.connect(_draw_rule.bind(rule))

    status_label = Label.new()
    status_label.name = "StatusLabel"
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    style_caption(status_label, serif, 18)
    alert_panel = PanelContainer.new()
    alert_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var alert_style := StyleBoxFlat.new()
    alert_style.bg_color = Color("#302020ee")
    alert_style.border_color = Color("#d5af69")
    alert_style.set_border_width_all(1)
    alert_style.set_corner_radius_all(3)
    alert_style.content_margin_left = 10
    alert_style.content_margin_right = 10
    alert_style.content_margin_top = 8
    alert_style.content_margin_bottom = 8
    alert_panel.add_theme_stylebox_override("panel", alert_style)
    column.add_child(alert_panel)
    alert_panel.add_child(status_label)
    alert_panel.hide()
    state.changed.connect(_refresh)
    _refresh()
    requirements = preload("res://progression/daily_requirements.gd").new()
    requirements.name = "DailyRequirements"
    add_child(requirements)
    var bed_sleep := preload("res://progression/bed_sleep.gd").new()
    bed_sleep.name = "BedSleep"
    add_child(bed_sleep)
    var story_events := preload("res://progression/story_events.gd").new()
    story_events.name = "StoryEvents"
    add_child(story_events)
    
func _update_visibility() -> void:
    visible = get_tree().current_scene is Room
    refresh_dialogue_visibility()


func refresh_dialogue_visibility() -> void:
    for dialogue in get_tree().get_nodes_in_group("save_blocking_dialogue"):
        if dialogue.is_open():
            _day_caption.hide()
            return
    _day_caption.show()


func style_caption(label: Label, font: Font, point_size: int) -> void:
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_override("font", font)
    label.add_theme_font_size_override("font_size", point_size)
    label.add_theme_color_override("font_color", Color("#ffebc6"))
    label.add_theme_color_override("font_outline_color", Color("#302020"))
    label.add_theme_constant_override("outline_size", 4)


func _draw_rule(rule: Control) -> void:
    var brass := Color("#d5af69")
    rule.draw_line(Vector2(0, 4), Vector2(81, 4), Color("#4a3225"), 3)
    rule.draw_line(Vector2(0, 4), Vector2(81, 4), brass, 1)
    rule.draw_colored_polygon(PackedVector2Array([
        Vector2(80, 4), Vector2(84, 0), Vector2(88, 4), Vector2(84, 8)
    ]), brass)


func set_displayed_day(day: int) -> void:
    # Preserve the shared HUD API; this changes presentation, not progression state.
    if day < 1:
        return
    _displayed_day = day
    if is_instance_valid(day_label):
        day_label.text = "Day %d" % day


func _refresh() -> void:
    set_displayed_day(state.current_day)


func show_alert(message: String) -> void:
    status_label.text = message
    status_label.show()
    alert_panel.modulate.a = 1.0
    alert_panel.show()
    _alert_remaining = ALERT_SECONDS + ALERT_FADE_SECONDS


func clear_alert() -> void:
    _alert_remaining = 0.0
    alert_panel.hide()
    status_label.hide()
    status_label.text = ""


func _process(delta: float) -> void:
    if not alert_panel.is_visible_in_tree():
        return
    _alert_remaining = maxf(0.0, _alert_remaining - delta)
    alert_panel.modulate.a = smoothstep(0.0, 1.0, minf(1.0, _alert_remaining / ALERT_FADE_SECONDS))
    if is_zero_approx(_alert_remaining):
        alert_panel.hide()
        status_label.hide()
        status_label.text = ""
