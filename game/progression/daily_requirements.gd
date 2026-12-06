extends Node
## Read-only bridge from the clue owner's records to day progression.
const REQUIRED_CLUES := {
    1: [&"blackwood_broken_pocket_watch", &"blackwood_bloodstained_letter_opener", &"blackwood_medicine_vial"],
    2: [&"blackwood_torn_fabric", &"blackwood_mysterious_footprints", &"blackwood_torn_letter"],
}


func _ready() -> void:
    # EvidenceState is registered after DayProgression in project.godot.
    call_deferred("_bind")


func _bind() -> void:
    EvidenceState.evidence_discovered.connect(_on_discovery)
    EvidenceState.discoveries_reset.connect(refresh)
    DayProgression.state.day_changed.connect(_on_day_changed)
    refresh()


func _on_discovery(_evidence: EvidenceData) -> void:
    refresh()


func _on_day_changed(_previous: int, _current: int) -> void:
    # State rejects completion reports while dispatching a day transition.
    refresh.call_deferred()


func missing_count() -> int:
    var missing := 0
    for clue_id in REQUIRED_CLUES.get(DayProgression.state.current_day, []):
        if not EvidenceState.is_discovered(clue_id):
            missing += 1
    return missing


func refresh() -> void:
    var day: int = DayProgression.state.current_day
    DayProgression.state.report_activities_complete(day, REQUIRED_CLUES.has(day) and missing_count() == 0)


func blocked_message() -> String:
    if not REQUIRED_CLUES.has(DayProgression.state.current_day):
        return "This is the final investigation day. Sleeping cannot advance the investigation."
    return "You still have required activities: find %d more of today's clues before sleeping." % missing_count()
