"""Interview facts drawn from the manor's scripted greetings."""

POCKET_WATCH = 'blackwood_broken_pocket_watch'
TORN_LETTER = 'blackwood_torn_letter'
FINANCIAL_LEDGER = 'blackwood_financial_ledger'

# Evidence IDs used by CaseProgression.CLUES in the Godot client.
EVIDENCE_IDS = frozenset({
    POCKET_WATCH,
    'blackwood_bloodstained_letter_opener',
    'blackwood_medicine_vial',
    'blackwood_torn_fabric',
    'blackwood_mysterious_footprints',
    TORN_LETTER,
    'blackwood_brass_key',
    FINANCIAL_LEDGER,
})

# Each entry specifies the earliest day, required clue (if any), and approved fact.
DISCLOSURES = {
    'butler': (
        (2, POCKET_WATCH, "You heard the player found Edmund's broken pocket watch. Tell them to keep it safe."),
        (3, FINANCIAL_LEDGER, 'You remember what Mr. Blackwood did to the boy and regret staying silent.'),
    ),
    'clara_blackwood': (
        (2, TORN_LETTER, 'You remember Lazarus, a boy who lived at the manor. '
                        'You were too young to understand why he disappeared.'),
        (3, FINANCIAL_LEDGER, 'You loved your father, and reading what he did to that boy is painful.'),
    ),
    'eve_appleton': (
        (2, TORN_LETTER, "Hearing Lazarus's name makes you uneasy. You would rather avoid discussing that winter."),
        (3, FINANCIAL_LEDGER, 'Lazarus was your son. The ledger records a payment. '
                              'It is difficult for you to speak about losing him.'),
    ),
    'benedict_saintclair': (
        (2, None, 'You take seriously the forest legend about something that can borrow a face and voice.'),
        (2, TORN_LETTER, 'Lazarus vanished ten years ago. You heard a growl outside that night '
                        'and do not know what made it.'),
        (3, FINANCIAL_LEDGER, 'Lazarus Appleton was sent out into the storm. You wish you had done more for him.'),
    ),
    'victor_cain': (
        (2, TORN_LETTER, 'Lazarus was your childhood friend. You remember little about how he disappeared.'),
        (3, FINANCIAL_LEDGER, 'Lazarus Appleton never came home. You did not know what he had been sent out to do.'),
    ),
}


def unlocked_facts(npc_id, current_day, discovered_evidence_ids):
    return [
        fact for earliest_day, clue_id, fact in DISCLOSURES.get(npc_id, ())
        if current_day >= earliest_day and (clue_id is None or clue_id in discovered_evidence_ids)
    ]
