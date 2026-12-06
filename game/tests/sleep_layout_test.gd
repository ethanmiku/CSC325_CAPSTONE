extends Node
var passes := 0
var failures := 0

func check(ok: bool, message: String) -> void:
    if ok:
        passes += 1
    else:
        failures += 1
        push_error(message)

func _ready() -> void:
    call_deferred("_run")

func _run() -> void:
    get_tree().current_scene = null
    get_tree().change_scene_to_file("res://maps/guest_room/guest_room.tscn")
    await get_tree().scene_changed
    get_tree().get_first_node_in_group("player").position = Vector2(48, 91)
    var bed = DayProgression.get_node("BedSleep")
    for dimensions in [Vector2i(1920, 1080), Vector2i(1100, 700), Vector2i(800, 600), Vector2i(568, 320), Vector2i(640, 360), Vector2i(320, 568), Vector2i(390, 844), Vector2i(1100, 700)]:
        get_window().size = dimensions
        get_window().content_scale_size = dimensions
        DayProgression.show_alert(DayProgression.requirements.blocked_message())
        for frame in range(5):
            await get_tree().process_frame
        var viewport := get_viewport().get_visible_rect()
        check(Vector2i(viewport.size) == dimensions, "Expected viewport size")
        check(viewport.encloses(DayProgression.alert_panel.get_global_rect()), "Alert fits viewport")
        check(viewport.encloses(bed.sleep_button.get_global_rect()), "Sleep fits viewport")
        check(not bed.sleep_button.get_global_rect().intersects(DayProgression.alert_panel.get_global_rect()), "Sleep clears alert")
        check(not bed.sleep_button.get_global_rect().intersects(DayProgression.day_label.get_global_rect()), "Sleep clears day counter")
        DayProgression._process(5.0)
        bed.prompt.dialog_text = "Finish Day 1 and sleep until Day 2?"
        bed.prompt.popup_centered()
        for frame in range(5):
            await get_tree().process_frame
        check(viewport.encloses(bed.prompt.panel.get_global_rect()), "Confirmation fits viewport")
        check(bed.prompt.panel.get_global_rect().encloses(bed.prompt.confirm_button.get_global_rect()) and bed.prompt.panel.get_global_rect().encloses(bed.prompt.cancel_button.get_global_rect()), "Both actions fit confirmation")
        check(bed.prompt.message.get_visible_line_count() == bed.prompt.message.get_line_count(), "Confirmation text is not clipped")
        check(bed.prompt.cancel_button.has_focus(), "Cancellation receives initial focus")
        bed.prompt.hide()
    print("SLEEP LAYOUT RESULT passes=%d failures=%d" % [passes, failures])
    get_tree().quit(1 if failures else 0)
