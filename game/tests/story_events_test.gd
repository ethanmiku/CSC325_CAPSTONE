extends Node
var passes := 0
var failures := 0
var dispatched: Array[String] = []


func check(value: bool, message: String) -> void:
    if value:
        passes += 1
    else:
        failures += 1
        push_error(message)


func collect(filename: String) -> void:
    EvidenceState.discover(load("res://entities/evidence/blackwood_manor/%s.tres" % filename))


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    call_deferred("_run")


func _run() -> void:
    var state = DayProgression.state
    var notices = DayProgression.get_node("StoryEvents")
    state.event_triggered.connect(func(id: String, _day: int): dispatched.append(id))
    check(state.event_history() == {"story_day_1": 1}, "Only Day 1 is dispatched at startup")
    check(not notices.panel.visible, "No banner over a non-gameplay test scene")
    collect("financial_ledger")
    collect("torn_letter")
    check(state.event_history().size() == 1, "Early evidence cannot trigger future-day events")
    EvidenceState.reset()
    get_tree().current_scene = null
    get_tree().change_scene_to_file("res://maps/guest_room/guest_room.tscn")
    await get_tree().scene_changed
    await get_tree().process_frame
    await get_tree().process_frame
    check(notices.panel.visible and notices.active_event == "story_day_1", "Day notice appears in gameplay")
    check(get_viewport().get_visible_rect().encloses(notices.panel.get_global_rect()), "Banner fits viewport")
    var left: float = notices.remaining
    get_tree().paused = true
    await get_tree().process_frame
    await get_tree().process_frame
    check(not notices.panel.visible and is_equal_approx(notices.remaining, left), "Pause hides notice without consuming reading time")
    get_tree().paused = false
    var player = get_tree().get_first_node_in_group("player")
    player.set_controls_enabled(false)
    await get_tree().process_frame
    check(not notices.panel.visible, "Dialogue/evidence locks hide notices")
    player.set_controls_enabled(true)
    notices.set_process(false)
    notices.remaining = 0
    notices._process(notices.FADE_SECONDS / 2.0)
    check(notices.panel.visible and is_equal_approx(notices.panel.modulate.a, 0.5), "Notice fades smoothly after its full reading time")
    get_tree().paused = true
    notices._process(1.0)
    check(is_equal_approx(notices.panel.modulate.a, 0.5), "Overlay interruption preserves fade progress")
    get_tree().paused = false
    notices._process(notices.FADE_SECONDS / 2.0)
    check(not notices.panel.visible and notices.active_event.is_empty(), "Notice retires only after fade completes")
    # Drive banner time explicitly so queue assertions cannot depend on frame rate.
    for file in ["broken_pocket_watch", "bloodstained_letter_opener", "medicine_vial"]:
        collect(file)
    check(state.end_day(1), "Actual daily requirements reach Day 2")
    check(dispatched == ["story_day_2"], "Day 2 opening dispatches without revealing undiscovered evidence")
    notices._process(0.0)
    check(is_zero_approx(notices.panel.modulate.a), "Next queued notice starts transparent")
    notices._process(notices.DELAY_SECONDS / 2.0)
    check(is_zero_approx(notices.panel.modulate.a), "Banner stays transparent during initial delay")
    notices._process(notices.DELAY_SECONDS / 2.0)
    check(is_zero_approx(notices.panel.modulate.a), "Fade starts only after the quarter-second delay")
    notices._process(notices.FADE_IN_SECONDS / 2.0)
    check(is_equal_approx(notices.panel.modulate.a, 0.5), "Notice fades in smoothly")
    get_tree().paused = true
    notices._process(1.0)
    check(is_equal_approx(notices.panel.modulate.a, 0.5), "Pause preserves fade-in progress")
    get_tree().paused = false
    notices._process(notices.FADE_IN_SECONDS / 2.0)
    check(is_equal_approx(notices.panel.modulate.a, 1.0) and is_equal_approx(notices.remaining, notices.NOTICE_SECONDS), "Fade-in leaves the full reading time")
    notices._process(5.0)
    check(is_equal_approx(notices.panel.modulate.a, 1.0), "Banner holds full opacity for five seconds before fading out")
    check(not state.event_history().has("story_lazarus_name"), "Lazarus milestone waits for letter")
    collect("torn_letter")
    state.evaluate_events()
    collect("torn_letter")
    check(dispatched.count("story_lazarus_name") == 1, "Letter event fires exactly once")
    check(not state.event_history().has("story_ledger_revelation"), "Ledger revelation remains locked")
    check(not notices.EVENTS["story_day_2"]["text"].contains("Lazarus"), "Day opening does not reveal clue contents")
    for file in ["torn_fabric", "mysterious_footprints"]:
        collect(file)
    check(state.end_day(2), "Actual requirements reach Day 3")
    check(dispatched.count("story_day_3") == 1, "Day 3 opening dispatches once")
    check(not state.event_history().has("story_ledger_revelation"), "Day 3 alone does not reveal ledger")
    collect("brass_key")
    collect("financial_ledger")
    state.evaluate_events()
    check(dispatched.count("story_ledger_revelation") == 1, "Ledger discovery triggers one revelation")
    var expected_queue: Array[String] = ["story_lazarus_name", "story_day_3", "story_ledger_revelation"]
    check(notices.active_event == "story_day_2", "New events never replace the active Day 2 banner")
    check(notices.pending == expected_queue, "Rapid discoveries and advancement queue every event in trigger order")
    check(state.event_history().size() == 5, "All five milestones retained")
    EvidenceState.reset()
    collect("financial_ledger")
    check(dispatched.count("story_ledger_revelation") == 1, "Reset/recollection does not replay historical events")
    check(notices.pending == expected_queue, "Repeated evaluation and recollection do not duplicate queued banners")
    var history: Dictionary = state.event_history()
    var time_before_travel: float = notices.remaining
    RoomTransition.go_to("res://maps/library_study/library_study.tscn", "start")
    await get_tree().process_frame
    notices._process(1.0)
    check(not notices.panel.visible, "Travel hides notices")
    await RoomTransition.transition_finished
    check(state.event_history() == history, "Room change preserves all event history")
    check(notices.pending == expected_queue, "Room change preserves the exact pending order")
    check(notices.active_event == "story_day_2" and is_equal_approx(notices.remaining, time_before_travel), "Travel preserves the active banner and its remaining time")
    notices._process(notices.FADE_SECONDS / 2.0)
    check(notices.active_event == "story_day_2" and notices.pending == expected_queue, "Queued banners wait while the active banner fades out")
    # Step just past the boundary to avoid floating-point rounding at exactly 0.8s.
    notices._process(notices.FADE_SECONDS / 2.0 + 0.001)
    check(notices.active_event.is_empty() and not notices.panel.visible and notices.pending == expected_queue, "Previous banner finishes before another starts")
    var presented: Array[String] = []
    for id in expected_queue:
        notices._process(0.0)
        presented.append(notices.active_event)
        check(notices.active_event == id and notices.panel.visible and is_zero_approx(notices.panel.modulate.a), "Queued banner starts alone and transparent: " + id)
        check(notices.title_label.text == notices.EVENTS[id]["title"] and notices.message_label.text == notices.EVENTS[id]["text"], "Queued banner displays the matching story content: " + id)
        notices._process(notices.DELAY_SECONDS + notices.FADE_IN_SECONDS)
        check(is_equal_approx(notices.panel.modulate.a, 1.0) and is_equal_approx(notices.remaining, notices.NOTICE_SECONDS), "Each queued banner receives its full reading time: " + id)
        notices._process(notices.NOTICE_SECONDS)
        notices._process(notices.FADE_SECONDS + 0.001)
        check(notices.active_event.is_empty() and not notices.panel.visible, "Queued banner finishes before its successor: " + id)
    check(presented == expected_queue and notices.pending.is_empty(), "Every queued event is presented once in order without losses")
    state.evaluate_events()
    notices._process(60.0)
    check(notices.active_event.is_empty() and notices.pending.is_empty() and not notices.panel.visible, "Drained queue stays empty after reevaluation and more time")
    check(not history.has("confession") and not history.has("epilogue"), "No invented ending events")
    check(not RoomTransition.is_busy() and not CaseProgression.can_show_conclusion(),
        "A retired ledger notice cannot open the ending after evidence is cleared")
    for clue in CaseProgression.CLUES:
        if clue.evidence_id != &"blackwood_financial_ledger":
            EvidenceState.discover(clue)
    notices._process(0.0)
    check(not RoomTransition.is_busy(), "Day 3 with seven clues cannot open the ending")
    collect("financial_ledger")
    check(CaseProgression.can_show_conclusion(), "Day 3 with the key and ledger unlocks the ending")
    get_tree().paused = true
    notices._process(0.0)
    check(not RoomTransition.is_busy(), "An open menu postpones the ending")
    get_tree().paused = false
    var interactor: EvidenceInteractor = get_tree().current_scene.get_node("EvidenceDisplay").interactor
    check(interactor.try_open_display(), "Dialogue or Clues can acquire the interaction lock")
    notices._process(0.0)
    check(not RoomTransition.is_busy(), "An open interaction postpones the ending")
    interactor.dismiss()
    var transitions: Array[String] = []
    RoomTransition.transition_started.connect(func(path: String, _spawn: String): transitions.append(path))
    notices._process(0.0)
    if RoomTransition.is_busy():
        notices._process(0.0)
        await RoomTransition.transition_finished
        notices._process(0.0)
    check(transitions == [notices.CONCLUSION_SCENE], "The game starts the ending once")
    check(get_tree().current_scene.scene_file_path == notices.CONCLUSION_SCENE,
        "The production transition loads the ending scene")
    print("STORY EVENTS RESULT passes=%d failures=%d" % [passes, failures])
    get_tree().quit(1 if failures else 0)
