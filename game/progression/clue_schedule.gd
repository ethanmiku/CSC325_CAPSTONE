extends RefCounted
## Story availability only. Does not own clue content, placement, or collection.
const UNLOCK_DAYS := {
    &"blackwood_broken_pocket_watch": 1,
    &"blackwood_bloodstained_letter_opener": 1,
    &"blackwood_medicine_vial": 1,
    &"blackwood_torn_fabric": 2,
    &"blackwood_mysterious_footprints": 2,
    &"blackwood_torn_letter": 2,
    &"blackwood_brass_key": 3,
    &"blackwood_financial_ledger": 3,
}


static func is_available(clue_id: StringName, day: int) -> bool:
    # Existing sample clues and other owners' IDs keep their existing behavior.
    return day >= int(UNLOCK_DAYS.get(clue_id, 1))
