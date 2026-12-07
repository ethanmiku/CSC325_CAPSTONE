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

## New Game reset

Author: mozzyvr with Claude Code (PR #104 review).

`DayProgression.state.reset()` returns the state to Day 1 with no completed activities. When the day actually changes it emits `day_changed(previous, 1)`, so `CaseProgression.day_changed`, clue availability and `DailyRequirements` update the same way they do after sleeping, and it always emits `changed` so the HUD shows Day 1. It also clears the day-event history and evaluates events again, so Day 1 story events such as "Day 1 — The Murder" trigger again as on a fresh launch. Event registrations stay, because `StoryEvents` registers them once at startup and `schedule_event()` refuses days that have already passed. The state is reset in place rather than replaced, because `CaseProgression`, `DailyRequirements` and `StoryEvents` keep connections to its signals.

`CaseProgression.start_new_game()` is the one place that resets a playthrough. It resets the day first, then `EvidenceState`, then the dialogue session (`ClaudeDialogue.start_new_session()`). Resetting the day first means availability and daily requirements recompute against Day 1. The title screen's **New Game** calls it before opening the story intro. Without it, a New Game in an already running app kept the earlier day and NPC conversations and left later-day clues available. `res://tests/main_screen_test.tscn` covers this.
