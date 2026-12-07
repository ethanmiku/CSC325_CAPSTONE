extends RefCounted
## Day state only. Activity completion, clues and NPC data belong to their owners.
## Adapted from Jeffery Jean's saved progression prototype by OpenAI Codex.

signal changed
signal day_changed(previous_day: int, new_day: int)

var current_day: int:
    get:
        return _current_day

var _current_day := 1
var _activities_complete := false
var _transitioning := false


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
    return _activities_complete and not _transitioning


func end_day(expected_day: int) -> bool:
    if expected_day != _current_day or not can_end_day():
        return false
    _transitioning = true
    var previous_day := _current_day
    _current_day += 1
    _activities_complete = false
    day_changed.emit(previous_day, _current_day)
    changed.emit()
    _transitioning = false
    return true


# Starts a new playthrough on Day 1. Listeners see day_changed as if a day had passed.
func reset() -> void:
    var previous_day := _current_day
    _current_day = 1
    _activities_complete = false
    _transitioning = false
    if previous_day != _current_day:
        day_changed.emit(previous_day, _current_day)
    changed.emit()
