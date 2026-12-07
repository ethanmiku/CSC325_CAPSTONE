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
    var dialogue: DialogueBox = preload("res://ui/dialogue_box/dialogue_box.tscn").instantiate()
    get_tree().current_scene.add_child(dialogue)
    DayProgression.show_alert("Collect more clues before sleeping.")
    dialogue.open("Arthur")
    if DayProgression.day_label.is_visible_in_tree() or DayProgression.alert_panel.is_visible_in_tree():
        push_error("Expected dialogue to hide the day readout and its alert")
        get_tree().quit(1)
        return
    DayProgression._process(DayProgression.ALERT_SECONDS + DayProgression.ALERT_FADE_SECONDS + 1.0)
    dialogue.close()
    if not DayProgression.day_label.is_visible_in_tree() or not DayProgression.alert_panel.is_visible_in_tree():
        push_error("Expected the day readout and unexpired alert to return after dialogue closes")
        get_tree().quit(1)
        return
    DayProgression.clear_alert()
    dialogue.open("Arthur")
    dialogue.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame
    if not DayProgression.day_label.is_visible_in_tree() or DayProgression.day_label.text != "Day 2":
        push_error("Expected removing open dialogue to restore the current day readout")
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
