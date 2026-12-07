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
    # A condition that misses its assigned day must not leak into a later day.
    var guarded := State.new()
    condition_met = false
    check(guarded.schedule_event("missed", 1, _condition), "Conditional day-one registration")
    guarded.evaluate_events()
    guarded.report_activities_complete(1, true)
    guarded.end_day(1)
    condition_met = true
    guarded.evaluate_events()
    check(not guarded.event_history().has("missed"), "Unmet earlier-day event never fires late")
    var dispatch_attempts: Array[bool] = []
    guarded.schedule_event("guarded", 2)
    guarded.report_activities_complete(2, true)
    guarded.event_triggered.connect(func(_id: String, day: int):
        guarded.evaluate_events()
        dispatch_attempts.append(guarded.end_day(day))
    )
    guarded.evaluate_events()
    check(dispatch_attempts == [false] and guarded.current_day == 2, "Event callback cannot recursively dispatch or advance")
    check(guarded.event_history() == {"guarded": 2}, "Reentrant callback records exactly one event")
    for connection in guarded.event_triggered.get_connections():
        guarded.event_triggered.disconnect(connection["callable"])
    print("EVENT SCHEDULER RESULT passes=%d failures=%d" % [passes, failures])
    get_tree().quit(1 if failures else 0)
