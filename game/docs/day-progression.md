# Display the Current Day

User Story 2 gives the player a visible day number throughout the investigation.
The DayProgression autoload draws an ivory serif caption and brass divider in the
bottom-left corner. It starts at Day 1 and survives room changes.

The `CaseProgression` AutoLoad advances the active investigation when the
player has collected all three clues on Day 1 or Day 2. It updates the caption
through `DayProgression.set_displayed_day(new_day)`. The Financial Ledger
requires all seven other case clues, including the Day 3 Brass Key. The caption
stays at Day 3 after the ledger is collected.

Press F5 to view the counter. Run res://tests/current_day_display_test.tscn
to check its initial value, an update to Day 2, and visibility after a room change.
Run `res://tests/case_evidence_test.tscn` to check the actual clue gates, day
transitions, and full journal.

Authors: Jeffrey Jean and OpenAI Codex.
