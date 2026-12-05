extends CanvasLayer
## Persistent readout updated by the gameplay system that owns the day.
var day_label: Label
var _displayed_day := 1


func _ready() -> void:
    layer = 15
    hide()
    get_tree().scene_changed.connect(_update_visibility)
    _update_visibility.call_deferred()
    var serif := SystemFont.new()
    serif.font_names = PackedStringArray(["Baskerville Old Face", "Georgia", "Noto Serif", "serif"])
    var column := VBoxContainer.new()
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

    set_displayed_day(_displayed_day)


func _update_visibility() -> void:
    visible = get_tree().current_scene is Room


func set_displayed_day(day: int) -> void:
    if day < 1:
        return
    _displayed_day = day
    if is_instance_valid(day_label):
        day_label.text = "Day %d" % day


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
