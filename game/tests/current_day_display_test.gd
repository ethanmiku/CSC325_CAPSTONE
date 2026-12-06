extends Node

func _ready() -> void:
    call_deferred("_run")


func _run() -> void:
    if DayProgression.day_label.text != "Day 1":
        push_error("Expected Day 1 on startup")
        get_tree().quit(1)
        return
    DayProgression.set_displayed_day(2)
    if DayProgression.day_label.text != "Day 2":
        push_error("Expected the new day immediately after the update")
        get_tree().quit(1)
        return
    get_tree().current_scene = null
    if get_tree().change_scene_to_file("res://maps/library_study/library_study.tscn") != OK:
        get_tree().quit(1)
        return
    await get_tree().scene_changed
    if DayProgression.day_label.text != "Day 2" or not DayProgression.day_label.is_visible_in_tree():
        push_error("Expected Day 2 to stay visible across the room change")
        get_tree().quit(1)
        return
    if get_tree().change_scene_to_file("res://ui/main_screen/main_screen_preview.tscn") != OK:
        get_tree().quit(1)
        return
    await get_tree().scene_changed
    if DayProgression.day_label.is_visible_in_tree() or DayProgression.day_label.text != "Day 2":
        push_error("Expected the login screen to hide the readout without changing the day")
        get_tree().quit(1)
        return
    print("Current day display checks passed")
    get_tree().quit(0)
