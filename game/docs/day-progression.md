# Day progression

Authors: Jeffrey Jean and OpenAI Codex.

The existing current-day HUD (User Story 2, merged in PR #81) displays an ivory
serif day caption and brass divider in the bottom-left corner. Its presentation
API `DayProgression.set_displayed_day(day)` remains available.

User Story 1 connects that display to the sleep-owned investigation state.
Collecting all three assigned clues on Day 1 or Day 2 unlocks the Guest Room bed;
it does not automatically change days. Confirming sleep advances once and updates
the HUD. `CaseProgression.current_day()` delegates to `DayProgression.state` and
its existing `day_changed(day)` signal forwards actual advancement, so the group's
placed clues continue to use their existing availability/prerequisite rules.

See [sleep-progression.md](sleep-progression.md) for requirements, safeguards,
UI behavior, validation, and integration boundaries. Story 3's additional clue
schedule and Story 4's event scheduler/banners are excluded from this branch.
