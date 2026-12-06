extends CanvasLayer
## Progression-only interaction with the existing Guest Room bed.
const ROOM := "res://maps/guest_room/guest_room.tscn"
const BED_SHAPE := "Entities/BD/Body/Shape"
const REACH := 18.0
const IRIS_SECONDS := 0.3
const BLACK_HOLD_SECONDS := 0.75
var sleep_button: Button
var prompt: Control
var fade: ColorRect
var _pending_day := 0
var _owns_pause := false
var _sleeping := false


func _ready() -> void:
    layer = 90
    process_mode = Node.PROCESS_MODE_ALWAYS
    sleep_button = Button.new()
    sleep_button.text = "Sleep"
    _style_sleep_button()
    sleep_button.custom_minimum_size = Vector2(140, 48)
    add_child(sleep_button)
    sleep_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    sleep_button.offset_left = -70
    sleep_button.offset_right = 70
    sleep_button.offset_top = -76
    sleep_button.offset_bottom = -28
    sleep_button.hide()
    sleep_button.pressed.connect(request_sleep)
    prompt = preload("res://progression/sleep_confirmation.gd").new()
    add_child(prompt)
    prompt.confirmed.connect(_confirm_sleep)
    prompt.canceled.connect(cancel_sleep)
    fade = ColorRect.new()
    fade.color = Color(0.025, 0.02, 0.035, 0)
    var iris := ShaderMaterial.new()
    iris.shader = preload("res://progression/sleep_iris.gdshader")
    fade.material = iris
    fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(fade)


func _style_sleep_button() -> void:
    var serif := SystemFont.new()
    serif.font_names = PackedStringArray(["Baskerville Old Face", "Georgia", "Noto Serif", "serif"])
    sleep_button.add_theme_font_override("font", serif)
    sleep_button.add_theme_font_size_override("font_size", 25)
    sleep_button.add_theme_color_override("font_color", Color("#ffebc6"))
    sleep_button.add_theme_color_override("font_hover_color", Color("#fff4dc"))
    sleep_button.add_theme_color_override("font_pressed_color", Color("#eed6a0"))
    sleep_button.add_theme_color_override("font_focus_color", Color("#fff4dc"))
    sleep_button.add_theme_color_override("font_outline_color", Color("#201312"))
    sleep_button.add_theme_constant_override("outline_size", 2)
    sleep_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    sleep_button.add_theme_stylebox_override("normal", _sleep_style("#302020", "#a98247"))
    sleep_button.add_theme_stylebox_override("hover", _sleep_style("#49302b", "#e2c184"))
    sleep_button.add_theme_stylebox_override("pressed", _sleep_style("#201615", "#d5af69"))
    var focus := _sleep_style("#00000000", "#ffebc6")
    focus.border_width_left = 2
    focus.border_width_top = 2
    focus.border_width_right = 2
    focus.border_width_bottom = 2
    focus.shadow_size = 0
    sleep_button.add_theme_stylebox_override("focus", focus)


func _sleep_style(background: String, border: String) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(background)
    style.border_color = Color(border)
    style.set_border_width_all(1)
    style.set_corner_radius_all(3)
    style.content_margin_left = 22
    style.content_margin_right = 22
    style.content_margin_top = 8
    style.content_margin_bottom = 8
    style.shadow_color = Color(0.05, 0.025, 0.02, 0.45)
    style.shadow_size = 4
    style.shadow_offset = Vector2(0, 2)
    return style


func _process(_delta: float) -> void:
    sleep_button.visible = can_offer_sleep()
    var width := get_viewport().get_visible_rect().size.x
    if width < 640:
        sleep_button.anchor_left = 1.0
        sleep_button.anchor_right = 1.0
        sleep_button.offset_left = -156
        sleep_button.offset_right = -16
        var bottom := 28.0
        if DayProgression.alert_panel.visible:
            bottom = DayProgression.day_label.get_parent().size.y + 34.0
        sleep_button.offset_top = -bottom - 48
        sleep_button.offset_bottom = -bottom
    else:
        sleep_button.anchor_left = 0.5
        sleep_button.anchor_right = 0.5
        sleep_button.offset_left = -70
        sleep_button.offset_right = 70
        sleep_button.offset_top = -76
        sleep_button.offset_bottom = -28


func _near_bed() -> bool:
    var room := get_tree().current_scene
    if room == null or room.scene_file_path != ROOM:
        return false
    var player := get_tree().get_first_node_in_group("player") as Node2D
    var shape := room.get_node_or_null(BED_SHAPE) as CollisionShape2D
    if player == null or shape == null or not shape.shape is RectangleShape2D:
        return false
    var half: Vector2 = shape.shape.size / 2.0
    var local := shape.to_local(player.global_position)
    var closest := local.clamp(-half, half)
    return local.distance_to(closest) <= REACH


func can_offer_sleep() -> bool:
    if _owns_pause or _sleeping or get_tree().paused or RoomTransition.is_busy():
        return false
    var player := get_tree().get_first_node_in_group("player")
    # Existing dialogue and evidence overlays disable player controls.
    if player == null or not player.get("_controls_enabled"):
        return false
    return _near_bed()


func request_sleep() -> void:
    if not can_offer_sleep():
        return
    DayProgression.requirements.refresh()
    if not DayProgression.state.can_end_day():
        _feedback(DayProgression.requirements.blocked_message())
        return
    _pending_day = DayProgression.state.current_day
    prompt.dialog_text = "Finish Day %d and sleep until Day %d?" % [_pending_day, _pending_day + 1]
    _pause_world()
    prompt.popup_centered()


func cancel_sleep() -> void:
    if _sleeping:
        return
    prompt.hide()
    _pending_day = 0
    _resume_world()


func _confirm_sleep() -> void:
    if _sleeping or not _owns_pause or _pending_day == 0:
        return
    prompt.hide()
    DayProgression.requirements.refresh()
    if not _near_bed() or RoomTransition.is_busy() or _pending_day != DayProgression.state.current_day or not DayProgression.state.can_end_day():
        cancel_sleep()
        _feedback("The day cannot end yet. Check your remaining activities.")
        return
    _sleeping = true
    fade.mouse_filter = Control.MOUSE_FILTER_STOP
    await _fade_to(1.0)
    await get_tree().create_timer(BLACK_HOLD_SECONDS, true).timeout
    DayProgression.requirements.refresh()
    # Recheck state after the animation: external completion may have changed.
    var advanced: bool = _near_bed() and not RoomTransition.is_busy() and DayProgression.state.end_day(_pending_day)
    if advanced:
        _feedback("Day %d — a new day begins." % DayProgression.state.current_day)
    else:
        _feedback("The day cannot end yet. Check your remaining activities.")
    await _fade_to(0.0)
    fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _pending_day = 0
    _sleeping = false
    _resume_world()


func _fade_to(alpha: float) -> void:
    var tween := create_tween()
    tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
    tween.tween_property(fade, "color:a", alpha, IRIS_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    await tween.finished


func _pause_world() -> void:
    _owns_pause = true
    for action in ["left", "right", "up", "down"]:
        Input.action_release(action)
    get_tree().call_group("touch_controls", "set_enabled", false, &"bed_sleep")
    get_tree().paused = true
    sleep_button.hide()


func _resume_world() -> void:
    if not _owns_pause:
        return
    for action in ["left", "right", "up", "down"]:
        Input.action_release(action)
    get_tree().call_group("touch_controls", "set_enabled", true, &"bed_sleep")
    get_tree().paused = false
    _owns_pause = false


func _feedback(message: String) -> void:
    DayProgression.show_alert(message)


func _exit_tree() -> void:
    _resume_world()
