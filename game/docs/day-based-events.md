# User Story 4: trigger day-based events

Authors: Jeffery Jean and OpenAI Codex.

## Player behavior and authored milestones

US-26 / issue #32 is implemented here as five narrative milestone notices based
on the supplied Blackwood Manor story. NPC movement, acted scenes, a confession,
and the forest epilogue are not implemented by these notices.

| Milestone | Trigger |
| --- | --- |
| Day 1 - The Murder | Day 1 begins; directs the investigation of Edmund's death. |
| Day 2 - The Forgotten Child | Day 2 begins after sleep; contains no letter revelation. |
| A name from the past | Day 2 and the torn letter has been discovered. |
| Day 3 - The Truth | Day 3 begins after sleep; contains no ledger revelation. |
| The ledger's revelation | Day 3 and the financial ledger has been discovered. |

Evidence ownership and prerequisites remain with the team's existing clue system.
The two evidence milestones read its records. No duplicate clue schedule or extra
clue-availability condition is introduced.

## Scheduling and presentation

The shared progression state registers unique event IDs, evaluates conditions only
on their scheduled day, and records an event before notifying listeners. Repeated
evaluation does not replay it. Reentrant advancement is blocked during dispatch.
Conditions that remain unmet on their assigned day do not fire on later days.
History is copied for readers and retained in memory across room/day changes;
there is no save/load or coordinated in-session new-game reset in this feature.

StoryEvents queues notices in trigger order. One notice displays at a time, with
a 0.25-second initial delay, 1.2-second fade in, five full seconds of reading time,
and a 0.8-second fade out. The ivory serif text, mahogany background, and brass
border match progression UI. Wrapped text fits desktop and mobile-sized viewports,
and the panel does not intercept gameplay input.

Notices appear only in gameplay rooms while player controls are available.
Pause, settings, dialogue/evidence locks, sleep, and room travel hide the notice
without consuming its remaining time. The active notice and queue survive travel.
Day notices therefore wait until the sleep transition has released its pause.

## Scope and dependency

The branch targets codex/user-story-1-sleep (PR #95) until that dependency merges.
Story 3 PR #96 contains separate verification and is not required by this code.
After #95 merges, retarget this PR to main, adjust ancestry if needed, and inspect
the diff before merging. Only the scheduler extension, StoryEvents integration,
three event-focused test scenes, and this documentation belong to this PR.
README, backend, clue resources/art/placements, and NPC behavior are unchanged.

## Verification

Import with Godot 4.7.2 before running event_scheduler_test.tscn,
story_events_test.tscn, and story_banner_layout_test.tscn in game/tests.
The scheduler test checks day/condition gating, unique registration, immutable
history snapshots, once-only dispatch, and advancement protection. The story test
exercises all five milestones, delayed disclosure, the exact fade/reading phases,
pause and travel interruption, and ordered queue draining without duplicates.
Layout coverage checks all five notices at seven viewport sizes and a return to
the original size, including bounds, wrapped text, controls, and click-through.

For a manual review, F6 on the existing bed_sleep_demo.tscn starts in the Guest
Room. Observe the Day 1 notice, simulate Day 1 discoveries and confirm sleep for
Day 2, then simulate Day 2 discoveries for the letter notice and sleep for Day 3.
The demo does not simulate the Day 3 ledger; its notice is covered by the story
test or actual manor collection with F5. These steps are reviewer instructions,
not a claim of a fresh manual playthrough or physical Android testing.

## Recorded validation (2026-12-06)

Godot 4.7.2 import passed without SCRIPT ERROR after correcting a copied script's
text encoding to UTF-8. All 15 headless test scenes passed. The final focused
scheduler rerun passed 34 checks, story events passed 53, banner layout passed
368, the production case passed 165, sleep passed 40, and room travel passed 105.
The room-generation check passed with existing missing-art notices. Dependencies
were satisfied in Python 3.14; Django CI-settings check from backend/ passed and
143 tests ran successfully with 13 MongoDB-dependent skips. The suite reported
a missing staticfiles-directory warning. No live Claude or MongoDB was needed.
These are automated results; no fresh manual playthrough or physical Android
validation is claimed for this isolated branch.

New Game clears active and queued notices before Day 1 events are evaluated
again. This prevents the Day 1 notice queued at startup from replaying after
the opening cutscene and keeps earlier playthrough notices out of the new one.
Fix and regression coverage by OpenAI Codex.
