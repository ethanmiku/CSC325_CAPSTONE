extends Node
## Story 3 regression coverage; authored EvidenceData owns unlock rules.
const OBJECT = preload("res://entities/evidence/evidence_object.tscn")
var passes := 0
var failures := 0


func check(value: bool, message: String) -> void:
    if value:
        passes += 1
    else:
        failures += 1
        push_error(message)


func _ready() -> void:
    call_deferred("_run")


func _run() -> void:
    for day in DayProgression.requirements.REQUIRED_CLUES:
        for id in DayProgression.requirements.REQUIRED_CLUES[day]:
            var matches := 0
            for record in CaseProgression.CLUES:
                if record.evidence_id == id:
                    matches += 1
                    check(record.available_from_day == day, "Sleep requirement agrees with authored clue unlock day")
            check(matches == 1, "Required clue resolves to exactly one authored resource")
    for record in CaseProgression.CLUES:
        if record.available_from_day > CaseProgression.current_day():
            check(not EvidenceState.discover(record), "Direct awards cannot bypass future-day rules")
    DayProgression.set_displayed_day(3)
    check(CaseProgression.current_day() == 1, "Changing HUD text does not advance gameplay")
    for record in CaseProgression.CLUES:
        if record.available_from_day > CaseProgression.current_day():
            check(not EvidenceState.is_available(record), "HUD text cannot unlock future clues")
    DayProgression.set_displayed_day(1)
    var world := Node2D.new()
    add_child(world)
    var player = preload("res://entities/player/player.tscn").instantiate()
    world.add_child(player)
    player.face("right")
    var button = preload("res://ui/interaction_button/interaction_button.tscn").instantiate()
    world.add_child(button)
    var interactor = preload("res://entities/player/interactor.tscn").instantiate()
    world.add_child(interactor)
    var clue = OBJECT.instantiate()
    clue.evidence = load("res://entities/evidence/blackwood_manor/torn_letter.tres")
    clue.position = Vector2(12, -3)
    world.add_child(clue)
    interactor.bind_controls(player, button)
    for frame in range(3):
        await get_tree().physics_frame
    check(not clue.can_investigate(), "Day 2 object blocked on Day 1")
    check(button.get_node("Button").disabled, "Existing interaction button cannot offer early clue")
    check(not interactor.investigate() and EvidenceState.discovered_count() == 0, "Real player interaction cannot collect early clue")
    check(clue.visible, "Generic evidence object leaves visibility to its owner; placed clues have their own visibility controller")
    for filename in ["broken_pocket_watch", "bloodstained_letter_opener", "medicine_vial"]:
        EvidenceState.discover(load("res://entities/evidence/blackwood_manor/%s.tres" % filename))
    check(DayProgression.state.end_day(1), "Reach Day 2 through actual requirements")
    for frame in range(3):
        await get_tree().physics_frame
    check(not button.get_node("Button").disabled, "Existing interaction button updates after advancement")
    check(interactor.investigate(), "Real interaction discovers newly available clue")
    check(EvidenceState.is_discovered(&"blackwood_torn_letter"), "Existing collection store records unlocked clue")
    interactor.dismiss()
    var late_clue = OBJECT.instantiate()
    late_clue.evidence = clue.evidence
    late_clue.position = Vector2(200, 200)
    world.add_child(late_clue)
    check(late_clue.can_investigate(), "Object loaded after day transition reads current day immediately")
    late_clue.enabled = false
    check(not late_clue.can_investigate(), "Unlock does not override owner's disabled flag")
    late_clue.enabled = true
    late_clue.hide()
    check(not late_clue.can_investigate(), "Unlock does not override owner's visibility")
    late_clue.show()
    late_clue.evidence = load("res://entities/evidence/blackwood_manor/brass_key.tres")
    check(not late_clue.can_investigate(), "Day 3 clue remains blocked on Day 2")
    for filename in ["torn_fabric", "mysterious_footprints"]:
        EvidenceState.discover(load("res://entities/evidence/blackwood_manor/%s.tres" % filename))
    check(DayProgression.state.end_day(2), "Reach Day 3 through actual requirements")
    await get_tree().process_frame
    check(late_clue.can_investigate() and clue.can_investigate(), "Day 3 unlocks its clue and retains earlier availability")
    check(EvidenceState.is_discovered(&"blackwood_torn_letter"), "Advancement preserves collected clue")
    var sample := EvidenceData.new()
    sample.evidence_id = &"unrelated_sample"
    sample.evidence_name = "Sample"
    sample.description = "Existing sample behavior"
    late_clue.evidence = sample
    check(late_clue.can_investigate(), "Unknown clue IDs retain existing behavior")
    late_clue.evidence = null
    check(late_clue.can_investigate(), "Empty props retain existing behavior")
    print("CLUE AVAILABILITY RESULT passes=%d failures=%d" % [passes, failures])
    get_tree().quit(1 if failures else 0)
