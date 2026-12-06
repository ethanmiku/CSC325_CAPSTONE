extends Node
## Exercise production banner layout at desktop and mobile viewport sizes.
var failures := 0
var passes := 0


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
    var notices = DayProgression.get_node("StoryEvents")
    notices.set_process(false)
    var sizes := [Vector2i(1920, 1080), Vector2i(1100, 700), Vector2i(800, 600), Vector2i(568, 320), Vector2i(640, 360), Vector2i(320, 568), Vector2i(390, 844), Vector2i(1100, 700)]
    for dimensions in sizes:
        get_window().size = dimensions
        # Headless display has no resizable native window; set its logical canvas too.
        get_window().content_scale_size = dimensions
        await get_tree().process_frame
        check(Vector2i(get_viewport().get_visible_rect().size) == dimensions, "Viewport resized to %s" % dimensions)
        DayProgression.show_alert(DayProgression.requirements.blocked_message())
        for frame in range(5):
            await get_tree().process_frame
        var sleep_button = DayProgression.get_node("BedSleep").sleep_button
        check(get_viewport().get_visible_rect().encloses(DayProgression.alert_panel.get_global_rect()), "Sleep alert fits %s" % dimensions)
        check(not sleep_button.get_global_rect().intersects(DayProgression.alert_panel.get_global_rect()), "Sleep button clears alert at %s" % dimensions)
        check(not sleep_button.get_global_rect().intersects(DayProgression.day_label.get_global_rect()), "Sleep button clears day at %s" % dimensions)
        if "--capture-banners" in OS.get_cmdline_user_args() and dimensions in [Vector2i(320, 568), Vector2i(1100, 700)]:
            await RenderingServer.frame_post_draw
            get_viewport().get_texture().get_image().save_png("user://sleep_alert_%dx%d.png" % [dimensions.x, dimensions.y])
        DayProgression._process(5.0)
        var prompt = DayProgression.get_node("BedSleep").prompt
        prompt.dialog_text = "Finish Day 1 and sleep until Day 2?"
        prompt.popup_centered()
        for frame in range(5):
            await get_tree().process_frame
        check(get_viewport().get_visible_rect().encloses(prompt.panel.get_global_rect()), "Sleep confirmation fits %s" % dimensions)
        check(prompt.panel.get_global_rect().encloses(prompt.confirm_button.get_global_rect()) and prompt.panel.get_global_rect().encloses(prompt.cancel_button.get_global_rect()), "Confirmation actions fit %s" % dimensions)
        check(prompt.message.get_visible_line_count() == prompt.message.get_line_count(), "Confirmation text is fully visible at %s" % dimensions)
        check(prompt.cancel_button.has_focus(), "Keep investigating receives initial focus at %s" % dimensions)
        if "--capture-banners" in OS.get_cmdline_user_args() and dimensions in [Vector2i(320, 568), Vector2i(568, 320), Vector2i(1100, 700)]:
            await RenderingServer.frame_post_draw
            get_viewport().get_texture().get_image().save_png("user://sleep_confirmation_%dx%d.png" % [dimensions.x, dimensions.y])
        prompt.hide()
        for id in notices.EVENTS:
            notices.title_label.text = notices.EVENTS[id]["title"]
            notices.message_label.text = notices.EVENTS[id]["text"]
            notices.panel.show()
            notices.panel.modulate.a = 1.0
            # Containers and wrapped labels settle over several deferred layout passes.
            for frame in range(5):
                await get_tree().process_frame
            var context := "%s at %s" % [id, dimensions]
            var rect: Rect2 = notices.panel.get_global_rect()
            check(get_viewport().get_visible_rect().encloses(rect), "Banner inside viewport: " + context)
            for label in [notices.title_label, notices.message_label]:
                check(rect.encloses(label.get_global_rect()) and label.get_visible_line_count() == label.get_line_count(), "All text fits: " + context)
            check(not rect.intersects(DayProgression.day_label.get_global_rect()), "Day HUD stays clear: " + context)
            var sleep = DayProgression.get_node("BedSleep").sleep_button
            check(sleep.visible and not rect.intersects(sleep.get_global_rect()), "Sleep button stays clear: " + context)
            for button in get_tree().root.find_children("*", "BaseButton", true, false):
                if button.is_visible_in_tree():
                    var button_rect := Rect2(button.get_global_transform_with_canvas().origin, button.size * button.get_global_transform_with_canvas().get_scale())
                    check(not rect.intersects(button_rect), "Visible control stays clear (%s %s): %s" % [button.get_path(), button_rect, context])
            check(notices.panel.mouse_filter == Control.MOUSE_FILTER_IGNORE and notices.title_label.mouse_filter == Control.MOUSE_FILTER_IGNORE and notices.message_label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Banner does not intercept gameplay input: " + context)
            if "--capture-banners" in OS.get_cmdline_user_args() and id == "story_ledger_revelation" and dimensions in [Vector2i(568, 320), Vector2i(320, 568), Vector2i(1100, 700)]:
                await RenderingServer.frame_post_draw
                get_viewport().get_texture().get_image().save_png("user://banner_%dx%d.png" % [dimensions.x, dimensions.y])
    print("STORY BANNER LAYOUT RESULT passes=%d failures=%d" % [passes, failures])
    get_tree().quit(1 if failures else 0)
