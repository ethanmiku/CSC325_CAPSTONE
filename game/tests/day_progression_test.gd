extends Node
const State = preload("res://progression/day_progression_state.gd")
var failures := 0
var passes := 0
var condition_met := false
var condition_calls := 0
var notifications: Array[String] = []
var days: Array[int] = []


func check(value: bool, message: String) -> void:
    if value:
        passes += 1
    else:
        failures += 1
        push_error(message)


func _condition() -> bool:
    condition_calls += 1
    return condition_met


func _ready() -> void:
    call_deferred("_run")


func _run() -> void:
    var state := State.new()
    state.event_triggered.connect(func(id: String, _day: int): notifications.append(id))
    state.day_changed.connect(func(_old: int, day: int): days.append(day))
    check(state.current_day == 1, "Starts on day one")
    check(not state.end_day(1), "Unknown activities block")
    check(not state.report_activities_complete(0, true), "Invalid activity day rejected")
    check(not state.report_activities_complete(2, true), "Future activity day rejected")
    check(state.schedule_event("start", 1), "Current day schedule accepted")
    check(state.schedule_event("arrival", 2), "Future event schedule accepted")
    check(state.schedule_event("conditional", 2, _condition), "Conditional event accepted")
    check(not state.schedule_event("arrival", 3), "Duplicate event IDs rejected")
    check(not state.schedule_event("", 2), "Empty event IDs rejected")
    check(not state.schedule_event("past", 0), "Invalid schedule rejected")
    state.evaluate_events()
    state.evaluate_events()
    check(notifications == ["start"], "Start event fires once")
    check(condition_calls == 0, "Future conditions not evaluated")
    check(state.report_activities_complete(1, false), "Incomplete report accepted")
    check(not state.end_day(1), "Incomplete activities block")
    check(state.report_activities_complete(1, true), "Completion report accepted")
    check(state.report_activities_complete(1, true), "Duplicate report harmless")
    check(not state.end_day(2), "Stale or invalid action rejected")
    # Signal handlers must not recursively advance or mark the new day complete.
    var reentrant: Array[bool] = []
    state.day_changed.connect(func(_old: int, day: int):
        reentrant.append(state.report_activities_complete(day, true))
        reentrant.append(state.end_day(day))
    )
    check(state.end_day(1), "Completed day advances")
    check(state.current_day == 2 and days == [2], "Exactly one day notification")
    check(reentrant == [false, false], "Reentrant transition blocked")
    check(notifications == ["start", "arrival"], "Only due unconditional event fires")
    check(not state.can_end_day(), "New day completion starts unknown")
    check(not state.end_day(1) and not state.end_day(2), "Repeated actions do not skip days")
    check(not state.report_activities_complete(1, true), "Late completion ignored")
    check(not state.has_reached_day(3) and state.has_reached_day(2), "Day availability query")
    check(not state.has_reached_day(0), "Invalid availability query rejected")
    condition_met = true
    state.evaluate_events()
    state.evaluate_events()
    check(notifications == ["start", "arrival", "conditional"], "Conditional event fires once")
    var history := state.event_history()
    history.clear()
    check(state.event_history().size() == 3, "History cannot be mutated by consumers")
    check(state.report_activities_complete(2, true), "Next day accepts its own completion")
    check(state.end_day(2), "Day three reached")
    check(state.event_history().size() == 3, "Previous event history retained")
    check(state.report_activities_complete(3, true) and state.end_day(3), "No invented three-day limit")
    for connection in state.day_changed.get_connections():
        state.day_changed.disconnect(connection["callable"])
    # Integration: use real autoload/UI and real room transitions, without any backend calls.
    var shared = DayProgression.state
    check(DayProgression.end_day_button.disabled and not DayProgression.end_day_button.is_visible_in_tree(), "Normal gameplay hides and disables End Day")
    # Enable the legacy control only in this isolated test to exercise the existing action.
    DayProgression.end_day_button.disabled = false
    DayProgression.end_day_button.show()
    check(shared.current_day == 1 and DayProgression.day_label.text == "Day 1", "Gameplay starting display")
    DayProgression.end_day_button.pressed.emit()
    check(shared.current_day == 1 and DayProgression.status_label.text.contains("still"), "Gameplay block feedback")
    shared.schedule_event("integration_day_2", 2)
    var session_id = ClaudeDialogue.get("_game_session_id")
    shared.report_activities_complete(1, true)
    DayProgression.end_day_button.pressed.emit()
    DayProgression.end_day_button.pressed.emit()
    check(shared.current_day == 2 and DayProgression.day_label.text == "Day 2", "Gameplay action advances once and updates label")
    # This test node survives while actual game rooms replace current_scene.
    get_tree().current_scene = null
    check(get_tree().change_scene_to_file("res://maps/main_hall/main_hall.tscn") == OK, "Main hall loads")
    await get_tree().scene_changed
    RoomTransition.go_to("res://maps/library_study/library_study.tscn", "start")
    DayProgression.end_day_button.pressed.emit()
    await RoomTransition.transition_finished
    check(get_tree().current_scene.scene_file_path.ends_with("library_study.tscn"), "Actual room transition completes")
    check(DayProgression.state == shared and shared.current_day == 2, "Shared day survives room change")
    check(DayProgression.day_label.text == "Day 2", "Day display survives room change")
    check(shared.event_history().get("integration_day_2") == 2, "Event history survives room change alongside authored story events")
    check(ClaudeDialogue.get("_game_session_id") == session_id, "Dialogue session unchanged")
    print("DAY PROGRESSION RESULT passes=%d failures=%d" % [passes, failures])
    get_tree().quit(1 if failures else 0)
