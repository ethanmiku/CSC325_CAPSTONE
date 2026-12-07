# User Story 1: advance to the next day

Authors: Jeffrey Jean and OpenAI Codex.

## Behavior and acceptance

The player must collect the three assigned clues before sleeping in the existing
ground-floor Guest Room bed. Day 1 requires the broken pocket watch, bloodstained
letter opener, and medicine vial. Day 2 requires torn fabric, mysterious footprints,
and the torn letter. The group owns the placed clues and discovery records; this
feature reads them. Day 3 cannot advance through sleep.

An incomplete attempt displays the remaining requirement count beneath the day
counter for four seconds, followed by a 0.4-second fade. Repeated attempts refresh
the alert. The timer pauses with gameplay. Completed requirements open a responsive
mahogany/brass confirmation with ivory serif text. Keep investigating or Escape
cancels without advancing, and keyboard focus starts on cancellation.

Confirming sleep locks movement, closes a circular iris in 0.3 seconds, holds fully
black for 0.75 seconds, rechecks requirements, advances once, then opens the iris in
0.3 seconds. The day HUD updates and controls return. Repeated requests, stale days,
revoked requirements, room travel, settings, and dialogue/evidence locks are guarded.
The button and alert avoid overlap on narrow screens.

## Integration and scope

`day_progression_state.gd` owns advancement and day-change notifications.
`daily_requirements.gd` reads evidence and refreshes completion. `bed_sleep.gd`,
`sleep_confirmation.gd`, and `sleep_iris.gdshader` implement the interaction.
The existing DayProgression autoload owns this state and the HUD/temporary alert.
CaseProgression keeps its public query/signal but delegates to the same day owner.

This intentionally replaces automatic advance-on-collection. The group's existing
clue availability, ledger prerequisites, collection, journal, art, and room scenes
remain unchanged. EvidenceState.reset() clears discoveries and revokes completion
without rewinding the day. A coordinated in-session new-game reset is separate;
tutorial/save-game branches need to align with these semantics when integrated.

Only User Story 1 is submitted here. No additional clue schedule, story-event
scheduler, milestone banners, NPC behavior, or save/load system is included. The
original combined branch remains preserved for later story-specific pull requests.
No README or backend files are changed.

## Testing

Run Godot 4.7.2 import first, then the bed_sleep, daily_requirements,
sleep_layout, current_day_display, and case_evidence test scenes. The production
case test collects real room clues, asserts collection alone does not advance the
day, and confirms sleep through both transitions. The other existing game tests
must continue to pass. Backend checks use config.settings_ci and no live services.

For manual testing, open res://tests/bed_sleep_demo.tscn and press F6. The isolated
simulation button records the day's clues through EvidenceState; it is never loaded
by normal gameplay. F5 starts the real manor with its placed clues. No day-event
banner is expected on this Story 1 branch.

Validation recorded 2026-12-06 for this isolated branch: Godot 4.7.2 import
completed with no SCRIPT ERROR; all 12 game test scenes passed. This includes
40 sleep checks, 15 daily-requirement checks, 72 sleep-layout checks, 165
production-case checks, and 105 room-travel checks. The room-generation check
passed with existing missing-art notices. Django CI-settings check passed;
143 tests ran successfully with 13 skips and a missing staticfiles-directory
warning. Dependencies were verified in the existing local Python 3.14 environment.
These are automated checks; no physical Android or new manual playthrough of the
isolated branch is claimed.
