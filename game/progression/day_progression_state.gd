extends RefCounted
## Day state only. Activity completion, clues and NPC data belong to their owners.
## Adapted from Jeffery Jean's saved progression prototype by OpenAI Codex.

signal changed
signal playthrough_reset
signal day_changed(previous_day: int, new_day: int)
signal event_triggered(event_id: String, day: int)

var current_day: int:
    get:
        return _current_day

var _current_day := 1
var _activities_complete := false
var _transitioning := false
var _evaluating_events := false
var _schedule: Dictionary = {}
var _event_history: Dictionary = {}


# The caller aggregates ALL required activities. Unknown completion stays blocked.
# Include the day captured when the request began, so late responses are rejected.
func report_activities_complete(day: int, complete: bool) -> bool:
    if day != _current_day or _transitioning:
        return false
    if _activities_complete != complete:
        _activities_complete = complete
        changed.emit()
    return true


func can_end_day() -> bool:
    return _activities_complete and not _transitioning and not _evaluating_events


func end_day(expected_day: int) -> bool:
    if expected_day != _current_day or not can_end_day():
        return false
    _transitioning = true
    var previous_day := _current_day
    _current_day += 1
    _activities_complete = false
    day_changed.emit(previous_day, _current_day)
    evaluate_events()
    changed.emit()
    _transitioning = false
    return true


# Register stable, unique IDs before their scheduled day (or during that day).
# An optional predicate lets the owning mechanic determine its own conditions.
func schedule_event(event_id: String, day: int, condition: Callable = Callable()) -> bool:
    if event_id.strip_edges().is_empty() or day < _current_day or _schedule.has(event_id):
        return false
    _schedule[event_id] = {"day": day, "condition": condition}
    return true


# Call after schedule registration and whenever external event conditions change.
# Conditions are evaluated only ON their scheduled day, never before it.
func evaluate_events() -> void:
    if _evaluating_events:
        return
    _evaluating_events = true
    for event_id in _schedule.keys():
        var entry: Dictionary = _schedule[event_id]
        if entry["day"] != _current_day or _event_history.has(event_id):
            continue
        var condition: Callable = entry["condition"]
        if not condition.is_null() and (not condition.is_valid() or not condition.call()):
            continue
        # Record before notifying listeners to make repeated callbacks idempotent.
        _event_history[event_id] = _current_day
        event_triggered.emit(event_id, _current_day)
    _evaluating_events = false


# Continue: jumps straight to a saved day. Events for earlier days stay unfired because
# evaluate_events() only fires the current day's; the caller evaluates once clues are restored.
func restore_day(day: int) -> void:
    var previous_day := _current_day
    _current_day = day
    _activities_complete = false
    _transitioning = false
    _event_history.clear()
    if previous_day != _current_day:
        day_changed.emit(previous_day, _current_day)
    changed.emit()


func event_history() -> Dictionary:
    return _event_history.duplicate()


# Starts a new playthrough on Day 1. Listeners see day_changed as if a day had passed.
# Event registrations stay (StoryEvents registers them once at startup); their history is
# cleared and re-evaluated so Day 1 events trigger again, as on a fresh launch.
func reset() -> void:
    var previous_day := _current_day
    _current_day = 1
    _activities_complete = false
    _transitioning = false
    _event_history.clear()
    playthrough_reset.emit()
    if previous_day != _current_day:
        day_changed.emit(previous_day, _current_day)
    evaluate_events()
    changed.emit()
