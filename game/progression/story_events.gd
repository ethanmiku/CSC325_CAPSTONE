extends CanvasLayer
## Authored progression milestones; clue storage and NPC responses stay external.
const EVENTS := {
    "story_day_1": {"day": 1, "title": "Day 1 — The Murder", "text": "Investigate Edmund's death. Search the manor and question its occupants."},
    "story_day_2": {"day": 2, "title": "Day 2 — The Forgotten Child", "text": "A new day begins. Continue searching the manor for answers."},
    "story_lazarus_name": {"day": 2, "clue": &"blackwood_torn_letter", "title": "A name from the past", "text": "The torn letter mentions Lazarus and raises questions about an old silence."},
    "story_day_3": {"day": 3, "title": "Day 3 — The Truth", "text": "Continue the investigation. The remaining evidence may explain what happened."},
    "story_ledger_revelation": {"day": 3, "clue": &"blackwood_financial_ledger", "title": "The ledger's revelation", "text": "The ledger names Lazarus Appleton and records compensation to Eve, his mother."},
}
const CONCLUSION_SCENE := "res://maps/story_conclusion/story_conclusion.tscn"
const DELAY_SECONDS := 0.25
const FADE_IN_SECONDS := 1.2
const NOTICE_SECONDS := 5.0
const FADE_SECONDS := 0.8
var pending: Array[String] = []
var active_event := ""
var remaining := 0.0
var panel: PanelContainer
var title_label: Label
var message_label: Label
var _conclusion_started := false


func _ready() -> void:
    layer = 16
    process_mode = Node.PROCESS_MODE_ALWAYS
    _build_notice()
    _bind.call_deferred()


func _bind() -> void:
    DayProgression.state.event_triggered.connect(_on_event)
    DayProgression.state.playthrough_reset.connect(_clear_notices)
    for id in EVENTS:
        var definition: Dictionary = EVENTS[id]
        var condition := Callable()
        if definition.has("clue"):
            condition = _has_clue.bind(definition["clue"])
        DayProgression.state.schedule_event(id, definition["day"], condition)
    EvidenceState.evidence_discovered.connect(_on_discovery)
    DayProgression.state.evaluate_events()


# New Game and Continue call this so the previous case's notices don't carry over.
func clear_notices() -> void:
    _conclusion_started = false
    pending.clear()
    active_event = ""
    remaining = 0.0
    panel.hide()


func _has_clue(id: StringName) -> bool:
    return EvidenceState.is_discovered(id)


func _on_discovery(_evidence: EvidenceData) -> void:
    DayProgression.state.evaluate_events()


func _on_event(id: String, _day: int) -> void:
    if EVENTS.has(id):
        pending.append(id)


func _clear_notices() -> void:
    clear_notices()


func _can_present() -> bool:
    if get_tree().paused or RoomTransition.is_busy():
        return false
    if not get_tree().current_scene is Room:
        return false
    var player := get_tree().get_first_node_in_group("player")
    return player != null and bool(player.get("_controls_enabled"))


func _process(delta: float) -> void:
    if not _can_present():
        panel.hide()
        return
    if active_event.is_empty() and not pending.is_empty():
        active_event = pending.pop_front()
        title_label.text = EVENTS[active_event]["title"]
        message_label.text = EVENTS[active_event]["text"]
        remaining = DELAY_SECONDS + FADE_IN_SECONDS + NOTICE_SECONDS
        panel.modulate.a = 0.0
    panel.visible = not active_event.is_empty()
    if not panel.visible:
        # Let queued story notices finish before leaving the playable room.
        if not _conclusion_started and CaseProgression.can_show_conclusion():
            _conclusion_started = true
            RoomTransition.go_to(CONCLUSION_SCENE, "")
        return
    remaining -= delta
    if remaining > NOTICE_SECONDS:
        var fade_in := clampf((NOTICE_SECONDS + FADE_IN_SECONDS - remaining) / FADE_IN_SECONDS, 0.0, 1.0)
        panel.modulate.a = smoothstep(0.0, 1.0, fade_in)
    else:
        var fade_out := clampf(-remaining / FADE_SECONDS, 0.0, 1.0)
        panel.modulate.a = 1.0 - smoothstep(0.0, 1.0, fade_out)
    if remaining <= -FADE_SECONDS:
        active_event = ""
        panel.hide()


func _build_notice() -> void:
    panel = PanelContainer.new()
    add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    panel.offset_top = 105
    panel.offset_bottom = 105
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#302020ee")
    style.border_color = Color("#d5af69")
    style.set_border_width_all(1)
    style.set_corner_radius_all(3)
    style.content_margin_left = 18
    style.content_margin_right = 18
    style.content_margin_top = 12
    style.content_margin_bottom = 12
    panel.add_theme_stylebox_override("panel", style)
    var column := VBoxContainer.new()
    column.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_theme_constant_override("separation", 6)
    panel.add_child(column)
    var serif := SystemFont.new()
    serif.font_names = PackedStringArray(["Baskerville Old Face", "Georgia", "Noto Serif", "serif"])
    title_label = Label.new()
    message_label = Label.new()
    for label in [title_label, message_label]:
        label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        label.add_theme_font_override("font", serif)
        label.add_theme_color_override("font_color", Color("#ffebc6"))
        column.add_child(label)
    title_label.add_theme_font_size_override("font_size", 25)
    message_label.add_theme_font_size_override("font_size", 19)
    get_viewport().size_changed.connect(_fit_notice)
    _fit_notice()
    panel.hide()


func _fit_notice() -> void:
    var viewport_width := get_viewport().get_visible_rect().size.x
    var width := minf(520, maxf(120, viewport_width - 32))
    # The existing settings/clue controls stack vertically on narrow screens.
    panel.offset_top = 120 if viewport_width < 400 else 105
    panel.offset_left = -width / 2
    panel.offset_right = width / 2
    panel.size.y = 0
