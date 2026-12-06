extends Node
## Explicit development harness. Not referenced by normal gameplay.
var _events_label: Label
var _condition_met := false
var _in_library := false


func _ready() -> void:
    # Keep this test harness through room changes; the production state is the autoload.
    get_tree().current_scene = null
    DayProgression.end_day_button.disabled = false
    DayProgression.end_day_button.show()
    var layer := CanvasLayer.new()
    layer.layer = 20
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(16, 16)
    layer.add_child(panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 8)
    panel.add_child(column)
    var title := Label.new()
    title.text = "DEVELOPMENT TEST\nSimulated activity results; no real clue integration"
    column.add_child(title)
    _add_button(column, "Simulate activities complete", _complete)
    _add_button(column, "Simulate event condition", _meet_condition)
    _add_button(column, "Change room", _change_room)
    _events_label = Label.new()
    column.add_child(_events_label)
    DayProgression.state.schedule_event("demo_day_2", 2)
    DayProgression.state.schedule_event("demo_day_3_conditional", 3, _condition)
    DayProgression.state.event_triggered.connect(_on_event)
    _update_events()
    get_tree().change_scene_to_file.call_deferred("res://maps/main_hall/main_hall.tscn")


func _add_button(parent: Node, text: String, action: Callable) -> void:
    var button := Button.new()
    button.text = text
    button.custom_minimum_size.y = 44
    parent.add_child(button)
    button.pressed.connect(action)


func _complete() -> void:
    DayProgression.state.report_activities_complete(DayProgression.state.current_day, true)


func _condition() -> bool:
    return _condition_met


func _meet_condition() -> void:
    _condition_met = true
    DayProgression.state.evaluate_events()


func _on_event(_event_id: String, _day: int) -> void:
    _update_events()


func _update_events() -> void:
    _events_label.text = "Test event history: %s" % str(DayProgression.state.event_history())


func _change_room() -> void:
    if RoomTransition.is_busy():
        return
    _in_library = not _in_library
    var room := "library_study" if _in_library else "main_hall"
    RoomTransition.go_to("res://maps/%s/%s.tscn" % [room, room], "start")