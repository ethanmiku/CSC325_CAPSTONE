extends Node
var passes := 0
var failures := 0


func check(value: bool, message: String) -> void:
    if value:
        passes += 1
    else:
        failures += 1
        push_error(message)


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    call_deferred("_run")


func _collect_day(day: int) -> void:
    for id in DayProgression.requirements.REQUIRED_CLUES.get(day, []):
        var filename: String = String(id).trim_prefix("blackwood_")
        EvidenceState.discover(load("res://entities/evidence/blackwood_manor/%s.tres" % filename))


func _run() -> void:
    get_tree().current_scene = null
    get_tree().change_scene_to_file("res://maps/guest_room/guest_room.tscn")
    await get_tree().scene_changed
    var bed = DayProgression.get_node("BedSleep")
    var state = DayProgression.state
    var player = get_tree().get_first_node_in_group("player")
    player.position = Vector2(48, 91)
    await get_tree().process_frame
    check(bed.can_offer_sleep(), "Sleep offered beside Guest Room bed")
    check(get_viewport().get_visible_rect().encloses(bed.sleep_button.get_global_rect()), "Sleep button stays within the viewport")
    bed.request_sleep()
    check(state.current_day == 1 and not get_tree().paused, "Unknown activities block without pausing")
    check(DayProgression.status_label.text.contains("required activities"), "Blocked sleep explains remaining activities")
    DayProgression.set_process(false)
    DayProgression._process(4.0)
    check(DayProgression.alert_panel.visible and is_equal_approx(DayProgression.alert_panel.modulate.a, 1.0), "Blocked alert stays fully visible for four seconds")
    DayProgression._process(0.2)
    check(is_equal_approx(DayProgression.alert_panel.modulate.a, 0.5), "Blocked alert fades out smoothly")
    bed.request_sleep()
    check(is_equal_approx(DayProgression.alert_panel.modulate.a, 1.0), "Another blocked attempt restarts the alert")
    DayProgression._process(4.41)
    check(not DayProgression.alert_panel.visible and DayProgression.status_label.text.is_empty(), "Expired alert clears its text and layout space")
    DayProgression.set_process(true)
    _collect_day(1)
    player.set_controls_enabled(false)
    check(not bed.can_offer_sleep(), "Dialogue/evidence control lock prevents sleep")
    player.set_controls_enabled(true)
    var interactor = get_tree().current_scene.get_node("Interactor")
    check(interactor.try_open_display(), "Existing evidence review can acquire its display lock")
    check(not bed.can_offer_sleep(), "Actual evidence review prevents sleep")
    interactor.dismiss()
    check(bed.can_offer_sleep(), "Sleep returns after evidence review closes")
    var settings = get_tree().current_scene.get_node("SettingsOverlay")
    settings._toggle_settings()
    check(not bed.can_offer_sleep(), "Actual Settings menu prevents sleep")
    settings._toggle_settings()
    player.position = Vector2(160, 160)
    bed.request_sleep()
    check(not bed.prompt.visible and state.current_day == 1, "Cannot sleep remotely")
    player.position = Vector2(48, 91)
    bed.request_sleep()
    check(bed.prompt.visible and get_tree().paused, "Confirmation freezes the world")
    bed.request_sleep()
    check(bed._pending_day == 1 and bed.prompt.visible, "Repeated Sleep requests preserve one confirmation")
    var touch = get_tree().get_first_node_in_group("touch_controls")
    check(not touch.visible, "Confirmation hides touch controls")
    check(not settings._toggle_settings(), "Settings cannot steal the sleep confirmation pause")
    bed.cancel_sleep()
    check(not get_tree().paused and state.current_day == 1 and state.can_end_day(), "Cancel preserves day and completion")
    bed.request_sleep()
    bed.prompt.cancel_button.pressed.emit()
    check(not get_tree().paused and not bed.prompt.visible and touch.visible, "Dialog cancellation signal restores touch controls and closes confirmation")
    bed.request_sleep()
    var escape := InputEventAction.new()
    escape.action = "ui_cancel"
    escape.pressed = true
    bed.prompt._input(escape)
    check(not get_tree().paused and not bed.prompt.visible and state.current_day == 1, "Escape cancels the styled confirmation without advancing")
    bed.request_sleep()
    EvidenceState.reset()
    bed._confirm_sleep()
    check(state.current_day == 1 and not get_tree().paused, "Revoked completion blocks confirmation")
    _collect_day(1)
    bed.request_sleep()
    bed.prompt.confirm_button.pressed.emit()
    bed._confirm_sleep()
    check(not settings._toggle_settings(), "Settings cannot interrupt the sleep fade")
    await get_tree().create_timer(0.15).timeout
    check(bed.fade.color.a > 0.0 and bed.fade.color.a < 1.0 and state.current_day == 1, "Iris closes before the day changes")
    if "--capture-iris" in OS.get_cmdline_user_args():
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_png("user://sleep_iris_closing.png")
    await get_tree().create_timer(0.25).timeout
    check(is_equal_approx(bed.fade.color.a, 1.0) and get_tree().paused and state.current_day == 1, "Iris reaches full black while keeping controls locked")
    await get_tree().create_timer(0.25).timeout
    check(is_equal_approx(bed.fade.color.a, 1.0) and state.current_day == 1, "Black hold persists before advancement")
    await get_tree().create_timer(0.25).timeout
    check(is_equal_approx(bed.fade.color.a, 1.0) and state.current_day == 1, "Extended blackout stays fully black past the old half-second hold")
    await get_tree().create_timer(0.25).timeout
    check(bed.fade.color.a > 0.0 and bed.fade.color.a < 1.0 and state.current_day == 2, "Iris opens onto the new day")
    await get_tree().create_timer(0.4).timeout
    check(is_zero_approx(bed.fade.color.a) and bed.fade.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Completed iris leaves no black mask or input blocker")
    check(state.current_day == 2, "Repeated confirmation advances exactly once")
    check(DayProgression.day_label.text == "Day 2", "Successful sleep updates HUD")
    check(not get_tree().paused and not bed._sleeping, "Sleep releases pause and animation lock")
    check(not state.can_end_day(), "New day requires fresh activity completion")
    bed.request_sleep()
    check(state.current_day == 2 and not bed.prompt.visible, "Cannot immediately skip next day")
    _collect_day(2)
    bed.request_sleep()
    bed._confirm_sleep()
    EvidenceState.reset()
    await get_tree().create_timer(1.7).timeout
    check(state.current_day == 2 and not get_tree().paused, "Revocation during fade prevents advancement and releases controls")
    _collect_day(2)
    bed.request_sleep()
    bed._confirm_sleep()
    await get_tree().create_timer(1.7).timeout
    check(state.current_day == 3 and DayProgression.day_label.text == "Day 3", "Second successful sleep reaches Day 3")
    bed.request_sleep()
    check(state.current_day == 3 and not get_tree().paused and not bed.prompt.visible, "Final day blocks sleep without locking controls")
    check(DayProgression.alert_panel.visible and not DayProgression.status_label.text.is_empty(), "Final day gives temporary explanatory feedback")
    RoomTransition.go_to("res://maps/main_hall/main_hall.tscn", "start")
    check(not bed.can_offer_sleep(), "Room transition prevents sleep")
    await RoomTransition.transition_finished
    check(not bed.can_offer_sleep() and state.current_day == 3, "Other rooms cannot use Guest Room bed")
    print("BED SLEEP RESULT passes=%d failures=%d" % [passes, failures])
    get_tree().quit(1 if failures else 0)
