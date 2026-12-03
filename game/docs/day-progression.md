# Display the Current Day

User Story 2 gives the player a visible day number throughout the investigation.
The DayProgression autoload draws an ivory serif caption and brass divider in the
bottom-left corner. It starts at Day 1 and survives room changes.

After a day transition completes, its owner calls
`DayProgression.set_displayed_day(new_day)` with the resulting day number.
This updates the caption. Gameplay decides when to advance.

Press F5 to view the counter. Run res://tests/current_day_display_test.tscn
to check its initial value, an update to Day 2, and visibility after a room change.

Authors: Jeffrey Jean and OpenAI Codex.
