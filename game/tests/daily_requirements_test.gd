extends Node
var failures := 0
var passes := 0


func check(value: bool, message: String) -> void:
    if value:
        passes += 1
    else:
        failures += 1
        push_error(message)


func collect(filename: String) -> bool:
    return EvidenceState.discover(load("res://entities/evidence/blackwood_manor/%s.tres" % filename))


func _ready() -> void:
    call_deferred("_run")


func _run() -> void:
    var state = DayProgression.state
    var requirements = DayProgression.requirements
    check(not state.can_end_day() and requirements.missing_count() == 3, "Empty journal blocks Day 1")
    collect("brass_key")
    collect("financial_ledger")
    collect("torn_fabric")
    check(not state.can_end_day() and requirements.missing_count() == 3, "Three unrelated clues do not satisfy Day 1")
    collect("broken_pocket_watch")
    check(requirements.missing_count() == 2, "One assigned discovery updates remaining count")
    check(not collect("broken_pocket_watch") and requirements.missing_count() == 2, "Duplicate discovery cannot replace another required clue")
    collect("bloodstained_letter_opener")
    check(not state.can_end_day(), "Two of three still blocks sleep")
    collect("medicine_vial")
    check(state.can_end_day(), "All three exact Day 1 clues unlock sleep")
    check(state.end_day(1), "Day 1 advances")
    await get_tree().process_frame
    check(state.current_day == 2 and requirements.missing_count() == 3 and not state.can_end_day(), "Day 2 needs its own clues; early awards were rejected by the shared store")
    check(EvidenceState.is_discovered(&"blackwood_medicine_vial"), "Earlier discoveries remain intact")
    collect("mysterious_footprints")
    check(not state.can_end_day(), "Day 2 needs all three assigned clues")
    collect("torn_letter")
    collect("torn_fabric")
    check(state.can_end_day(), "Day 2 completed by real evidence signals")
    EvidenceState.reset()
    check(not state.can_end_day() and requirements.missing_count() == 3, "Reset revokes completion")
    for filename in ["torn_fabric", "mysterious_footprints", "torn_letter"]:
        collect(filename)
    check(state.end_day(2), "Day 2 advances to Day 3")
    await get_tree().process_frame
    collect("brass_key")
    collect("financial_ledger")
    check(not state.can_end_day() and not state.end_day(3), "Day 3 clues do not invent a Day 4 or ending")
    check(requirements.blocked_message().contains("final investigation day"), "Final day has distinct feedback")
    print("DAILY REQUIREMENTS RESULT passes=%d failures=%d" % [passes, failures])
    get_tree().quit(1 if failures else 0)
