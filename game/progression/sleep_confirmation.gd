extends Control
## In-game sleep confirmation, using the progression palette and typography.
signal confirmed
signal canceled
var dialog_text := "":
    set(value):
        dialog_text = value
        if is_instance_valid(message):
            message.text = value
var panel: PanelContainer
var message: Label
var confirm_button: Button
var cancel_button: Button


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    var backdrop := ColorRect.new()
    backdrop.color = Color(0.035, 0.018, 0.025, 0.78)
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(backdrop)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(center)
    panel = PanelContainer.new()
    panel.add_theme_stylebox_override("panel", _style("#24191b", "#d5af69", 22))
    center.add_child(panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    panel.add_child(column)
    var serif := SystemFont.new()
    serif.font_names = PackedStringArray(["Baskerville Old Face", "Georgia", "Noto Serif", "serif"])
    var heading := Label.new()
    heading.text = "End the day?"
    heading.add_theme_font_size_override("font_size", 32)
    column.add_child(heading)
    var rule := HSeparator.new()
    var line := StyleBoxLine.new()
    line.color = Color("#a98247")
    line.thickness = 1
    rule.add_theme_stylebox_override("separator", line)
    column.add_child(rule)
    message = Label.new()
    message.text = dialog_text
    message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    message.add_theme_font_size_override("font_size", 20)
    column.add_child(message)
    for label in [heading, message]:
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        label.add_theme_font_override("font", serif)
        label.add_theme_color_override("font_color", Color("#ffebc6"))
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    confirm_button = _button("Sleep until tomorrow", serif, true)
    cancel_button = _button("Keep investigating", serif, false)
    column.add_child(confirm_button)
    column.add_child(cancel_button)
    confirm_button.pressed.connect(func(): confirmed.emit())
    cancel_button.pressed.connect(func(): canceled.emit())
    confirm_button.focus_neighbor_top = cancel_button.get_path()
    confirm_button.focus_neighbor_bottom = cancel_button.get_path()
    confirm_button.focus_next = cancel_button.get_path()
    confirm_button.focus_previous = cancel_button.get_path()
    cancel_button.focus_neighbor_top = confirm_button.get_path()
    cancel_button.focus_neighbor_bottom = confirm_button.get_path()
    cancel_button.focus_next = confirm_button.get_path()
    cancel_button.focus_previous = confirm_button.get_path()
    get_viewport().size_changed.connect(_fit)
    _fit()
    hide()


func _button(text: String, serif: Font, primary: bool) -> Button:
    var button := Button.new()
    button.text = text
    button.custom_minimum_size.y = 44
    button.add_theme_font_override("font", serif)
    button.add_theme_font_size_override("font_size", 20)
    for color in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        button.add_theme_color_override(color, Color("#ffebc6"))
    button.add_theme_stylebox_override("normal", _style("#49302b" if primary else "#24191b", "#d5af69" if primary else "#785b3d", 8))
    button.add_theme_stylebox_override("hover", _style("#604033", "#ffe1a0", 8))
    button.add_theme_stylebox_override("pressed", _style("#201615", "#d5af69", 8))
    button.add_theme_stylebox_override("focus", _style("#00000000", "#ffebc6", 8))
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    return button


func _style(background: String, border: String, padding: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(background)
    style.border_color = Color(border)
    style.set_border_width_all(1)
    style.set_corner_radius_all(3)
    style.content_margin_left = padding
    style.content_margin_right = padding
    style.content_margin_top = padding
    style.content_margin_bottom = padding
    return style


func _fit() -> void:
    panel.custom_minimum_size.x = minf(460, get_viewport().get_visible_rect().size.x - 32)
    panel.size = Vector2.ZERO


func popup_centered() -> void:
    _fit()
    show()
    cancel_button.grab_focus()


func _input(event: InputEvent) -> void:
    if visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
        get_viewport().set_input_as_handled()
        canceled.emit()
