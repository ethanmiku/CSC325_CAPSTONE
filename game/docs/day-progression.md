# Day progression

Authors: Jeffery Jean and OpenAI Codex.
Last reviewed: 2026-12-05.

## Latest group update

Integrated by OpenAI Codex for Jeffery Jean on 2026-12-05: local feature branch
`codex/day-progression-integration` now includes shared main `fbd3b5c` (PRs #83,
#86, #87, and #89). Before updating, all local tracked/untracked work was saved
in the retained stash `Day progression before group update 2026-12-05 styled sleep iris`.
All 39 untracked backup files were verified present afterward; only the two tests
requiring new evidence-gate assumptions differed. Both text conflicts were resolved.

The group's CaseProgression interface is bridged to the local sleep-owned day
state, with its clue prerequisites, room placements, art, and journal retained.
All 15 game test scenes passed after integration, including 165 production-case
checks, 40 sleep checks, 424 layout checks, 53 event checks, and 105 room-walk checks.
Godot import and room-generation validation passed (the generator still lists
existing missing art). The project's `.venv` dependencies were updated; Django's
CI-settings check passed and its suite ran 143 tests successfully with 13 skipped.
No live Claude or MongoDB service was required. The shared README was updated by
the fast-forward only and matches origin/main exactly. At the end of that update,
changes were still local and uncommitted; the backup stash is retained.

## Review scope for Stories 1–4

The existing current-day HUD (Story 2) was already merged through PR #81. This
submission adds its gameplay-state connection, required-clue sleep progression
(Story 1), integration with the group's placed clue gates (Story 3), and five
scheduled milestone notices (Story 4). It does not complete NPC behavior (Story 5)
or later NPC use of retained investigation history (Story 6).

Review the intentional change from automatic advancement to bed-confirmed sleep:
collecting the day's clues makes Sleep available but does not change the day.
Also, evidence reset clears discoveries without rewinding progression or event
history. An in-session new-game/reset flow needs a coordinated reset API. Tutorials
that describe automatic advancement must be aligned when their branches integrate.
The README, backend, clue art, and generated room placements are unchanged by this
submission. The older prototype branch is preserved and is not being merged.

## Scope and current behavior

Day progression tracks the investigation day, displays it during gameplay, checks
assigned clue requirements, and lets the player end a completed day by sleeping
at the ground-floor Guest Room bed. It also supplies clue availability queries
and a once-only event scheduler for other mechanics.

A new game process starts on Day 1. Day state and event history survive room
changes in memory; progression does not save or restore them between launches.
The existing clue system owns discovery records and the journal. NPC behavior,
authentication, backend hosting, clue placement, and the ending remain separate.

## Story status

| Story | Implemented | Remaining work / status |
| --- | --- | --- |
| 1. Advance to the Next Day | Guest Room sleep interaction, confirmation/cancellation, iris transition, exact-clue completion checks, blocked feedback, and duplicate/stale-action protection. | **Implemented and integration-tested:** the production manor clue-to-sleep flow passes the case evidence test. |
| 2. Display the Current Day | Shared day HUD updates after advancement and survives room changes. | **Implemented and tested.** |
| 3. Introduce New Clues as Days Progress | Eight-clue availability schedule connected to the group's placed clue sprites, collisions, and prerequisites. | **Production room path implemented and integration-tested.** NPC clue-award integration remains separate. |
| 4. Trigger Day-Based Events | Five authored milestones, day/evidence conditions, once-only dispatch, retained history, and queued gameplay notices. | **Implemented and tested for this milestone scope.** Production clues are now placed; NPC/world events and ending sequences are not claimed. |
| 5. Update NPC Behavior Between Days | Day-change notifications and retained event history are available to consumers. | **Integration interface only:** NPC movement, behavior, dialogue changes, and use of earlier events are not implemented here. |
| 6. Preserve Previous Investigation Progress | Progression retains event history across days/rooms, leaves the dialogue session intact, and does not clear evidence. Tests confirm clue retention across day advancement. | **Partially complete:** use of previous NPC interactions in future content and full production investigation flow remain unverified. No cross-launch persistence is claimed. |

## Daily requirements and clue availability

The user approved collecting the assigned clues as the only sleep requirement
for this iteration. Interviews are not required.

| Day | Clues that become available | Sleep requirement |
| --- | --- | --- |
| 1 | Broken pocket watch, bloodstained letter opener, medicine vial | All three assigned clues must be recorded. |
| 2 | Torn fabric, mysterious footprints, torn letter | All three assigned clues must be recorded. |
| 3 | Brass key, financial ledger | No further sleep advancement; the ending is a separate feature. |

`daily_requirements.gd` reads the exact authored IDs through
`EvidenceState.is_discovered()` and listens to discovery/reset signals. Duplicate
or unrelated discoveries cannot substitute for missing clues. Previously recorded
clues can satisfy a later day's list; the availability gate controls normal early
access. A reset by the evidence owner revokes completion.

The bridge reevaluates after day changes. Sleep rechecks the records when opening
confirmation, confirming, and after fading out. Incomplete sleep attempts show a
remaining count without exposing undiscovered clue names. Day 3 has separate
feedback explaining that sleeping cannot advance the investigation.

`clue_schedule.gd` maps the eight authored IDs to unlock days.
`DayProgression.is_clue_available(id)` checks actual day state, not the displayed
label. Earlier clues remain available afterward. Unscheduled IDs retain their
existing behavior.

The shared evidence integration is one additional condition in
`EvidenceObject.can_investigate()`. It preserves the existing enabled, visibility,
and validity checks. The current interactor uses that method both for its button
and on press, so future-day clues cannot be collected through that action. Newly
loaded objects immediately read the current day. Props and furniture stay visible
and retain their collisions; delayed artwork is not implemented by this gate.

### Integration with the group's placed clues

The 2026-12-05 update to shared main `fbd3b5c` supplies all eight case clues in
production rooms, their art, discovery notices, and prerequisite checks. Watch
and letter opener are in Grand Study; vial in Attached Bathroom; fabric in Clara's
Bedroom; footprints in Snowy Backyard; letter in upstairs Guest Room; key in
Library Study; ledger in Edmund's Bedroom. The ledger requires all seven others.

`CaseProgression.current_day()` now delegates to `DayProgression.state`, and its
existing `day_changed(day)` signal forwards actual sleep advancement. This replaces
the incoming automatic advance-on-collection behavior, preserving the approved
bed mechanic and avoiding competing day owners. Clue placement and art are retained
unchanged. `EvidenceState.is_available()` and `discover()` now enforce authored
day/prerequisite rules even for direct awards; the interaction also retains the
local schedule check. Clearing evidence revokes completion but does not rewind
the day or replay story history. Starting a new process still begins on Day 1.
An in-session new-game reset is a separate integration task.

## Sleep interaction and presentation

Approach within 18 world pixels of the existing Guest Room bed collision rectangle
(`res://maps/guest_room/guest_room.tscn`, `Entities/BD/Body/Shape`). A **Sleep** button
appears near the bottom center. Other beds do not end the day.

The button matches the day HUD: Baskerville/Georgia serif font stack, ivory text,
mahogany background, brass border, and distinct hover, pressed, and keyboard-focus
states. The day HUD remains at the bottom left. The old **End Day** control is
hidden and disabled in normal gameplay.

Incomplete requirements show an ivory-on-mahogany alert beneath the day counter,
with a brass border, without pausing. It remains fully visible for four seconds,
then fades out over 0.4 seconds and clears its text and layout space. Another
blocked attempt restarts the alert. The reading timer pauses with the game.
The previous persistent completion caption is no longer displayed. On screens
narrower than 640 pixels, Sleep aligns to the right; while an alert is visible,
it moves above the day/alert stack so neither is covered. With requirements complete,
Sleep opens a centered, responsive mahogany panel with brass trim, ivory serif
type, a divider, and a dimmed backdrop, naming the current and next day. Two
stacked actions fit mobile screens: **Sleep until tomorrow** and **Keep investigating**.
**Keep investigating** or Escape cancels without consuming completion. Keyboard
focus begins on cancellation and cycles between the two actions. Confirmation
pauses the world and hides touch controls using a dedicated ownership key.

Sleep cannot start during settings, an existing dialogue/evidence control lock, or
room travel. Confirmation closes a centered circular opening over 0.3 seconds,
holds fully black for 0.75 seconds, rechecks requirements and advances once, then
opens the circle over 0.3 seconds to reveal the same room and updated day HUD.
The `sleep_iris.gdshader` uses pixel distances to keep the opening circular at
different aspect ratios. Controls remain locked throughout; the day banner waits
until the transition releases the pause. Repeated clicks and stale requests cannot skip days;
completion revoked before or during the fade prevents advancement. Controls resume
after cancellation or the fade. The new day's completion is recomputed from its
own clue list rather than inherited from the previous day.

## Files and integration contracts

Paths below are relative to `game/`.

| File | Responsibility |
| --- | --- |
| `ui/day_progression/day_progression.gd` | Existing autoload, shared state, day HUD, presentation API, clue query, and child integration components. |
| `progression/day_progression_state.gd` | Day advancement, completion reports, notifications, and event history. |
| `progression/daily_requirements.gd` | Read-only evidence-to-completion bridge for Days 1 and 2. |
| `progression/clue_schedule.gd` | Eight-clue unlock-day mapping. |
| `progression/bed_sleep.gd` | Proximity, styled button, confirmation, pause handling, fade, and sleep validation. |
| `progression/sleep_iris.gdshader` | Centered circular black mask for the sleep transition. |
| `progression/sleep_confirmation.gd` | Styled responsive in-game confirmation, backdrop, action buttons, and Escape cancellation. |
| `progression/story_events.gd` | Registers five narrative milestones, listens for evidence discoveries, and presents queued gameplay notices. |
| `entities/evidence/evidence_object.gd` | One added availability condition in the existing investigation check. |

`DayProgression.state` is the sole gameplay day-state owner. Consumers must not
replace it or write its private fields. `set_displayed_day(day)` is presentation
only; changing the label does not advance state or unlock clues.

The generic state accepts `report_activities_complete(day, complete)` and
`end_day(expected_day)`. Late reports, reports during transitions, and invalid
advancement requests are rejected. Production sleep uses the connected
`daily_requirements.gd` producer; other systems should not force completion to
bypass its evidence checks. The generic state is not intrinsically limited to
three days, but the production requirements bridge blocks sleep after Day 2.

Consumers entering a scene later should read current state as well as subscribe:

```gdscript
func _ready() -> void:
    DayProgression.state.day_changed.connect(_on_day_changed)
    _apply_day(DayProgression.state.current_day)

func _on_day_changed(_previous_day: int, new_day: int) -> void:
    _apply_day(new_day)
```

The consumer implements `_apply_day` within its own mechanic. A completion report
triggered by `day_changed` must be deferred until transition dispatch finishes;
the requirements bridge already does this.

For events, connect `event_triggered(id, day)` before evaluating. Register a stable,
unique ID with `schedule_event(id, day, optional_condition)`, then call
`evaluate_events()` after registration and when relevant conditions change.
Conditions must be synchronous, side-effect-free callables with live owners.
Events only evaluate on their scheduled day; unmet events do not fire on later
days. Registration alone does not dispatch. Duplicate IDs, blank IDs, and past
dates are rejected. History is recorded before notification, and `event_history()`
returns a defensive copy. The five production registrations below are installed by
`StoryEvents`, a child of the existing DayProgression autoload.

## Authored story events

Implemented by OpenAI Codex for Jeffery Jean on 2026-12-05, based on the supplied
Blackwood Manor storyline and `narrative-content.md`. Notice wording is a short
implementation adaptation of that story, not additional testimony or a new plot.

| Event ID | Trigger | Player-facing effect |
| --- | --- | --- |
| `story_day_1` | Day 1 initialization | "Day 1 — The Murder" and an investigation reminder. |
| `story_day_2` | Advance to Day 2 | "Day 2 — The Forgotten Child" and a spoiler-free search reminder. |
| `story_lazarus_name` | Day 2 and recorded torn letter | A brief notice about the letter's Lazarus reference and old silence. |
| `story_day_3` | Advance to Day 3 | "Day 3 — The Truth" and a spoiler-free investigation reminder. |
| `story_ledger_revelation` | Day 3 and recorded financial ledger | A notice summarizing the ledger's Lazarus Appleton/Eve relationship and compensation. |

The scheduler records each event before notifying listeners. Discovery signals
reevaluate conditions; repeated checks, duplicate discoveries, evidence resets,
and room changes do not replay an already recorded event. Events are evaluated
only on their scheduled day. Historical milestones survive within the playthrough,
even if the evidence owner resets its collection; this is not a new-game reset API.

Notices queue in order and use ivory serif text, mahogany fill, and brass trim.
Each waits 0.25 seconds after unobstructed gameplay resumes (after the sleep fade
for a new day), fades in smoothly over 1.2 seconds, stays fully visible for five
seconds, then ends with a
smooth 0.8-second fade-out of the whole banner, including its text and border.
The next queued notice starts transparent after the previous fade finishes. They hide and
stop counting down (including fade progress) during settings, sleep, room transitions, dialogue/evidence
control locks, and non-room scenes such as the introduction. They neither pause
the game nor consume clicks. A notice's display may be delayed, but its event
history records the actual trigger day. The queue survives room changes.

No event exposes the letter's contents before its discovery or the ledger's
revelation before its discovery on Day 3. Reaching Day 3 alone does not reveal the
murderer. Eve's confession, storm subsiding, two-Eves epilogue, NPC behavior changes,
and world alterations have not been implemented. They need their owning systems
and defined triggers; the following morning is not invented as a playable Day 4.

Consumers can subscribe to `DayProgression.state.event_triggered` and read
`event_history()` on entering later scenes. This supplies integration data; it
does not automatically change backend dialogue or NPC behavior. The clue system,
room generator, and README were not changed for Story 4.

## Testing and verification

Latest recorded automated results, 2026-12-05, Godot 4.7.2:

| Test scene | Result |
| --- | --- |
| `story_events_test.tscn` | 53 checks passed, including initial delay, fade-in/out, interruption, five-second hold, and exact banner queue ordering. |
| `story_banner_layout_test.tscn` | 424 checks passed in the latest rendered run: banners, sleep alerts, and confirmation bounds/text/buttons/focus across seven viewport sizes and a return resize. |
| `clue_availability_test.tscn` | 47 checks passed. |
| `daily_requirements_test.tscn` | 15 checks passed. |
| `bed_sleep_test.tscn` | 40 checks passed, including styled confirmation actions/Escape, extended 0.75-second black hold, iris closing/opening, temporary alerts, repeated requests, Settings locks, revoked requirements, and Day 3 blocking. |
| `day_progression_test.tscn` | 42 checks passed. |
| `current_day_display_test.tscn` | Passed. |
| `case_evidence_test.tscn` | 165 checks passed with actual placed clues and both Guest Room sleep transitions. |
| `evidence_collection_test.tscn` | 94 checks passed. |
| `evidence_discovery_test.tscn` | 91 checks passed. |
| `evidence_retention_test.tscn` | 29 checks passed. |
| `narrative_evidence_test.tscn` | Eight clue resources checked; zero failures. |
| `settings_test.tscn` / `story_intro_test.tscn` | Passed. |

Import completed without script errors. The room-walk suite passed 105 checks and
the room-generator check passed again during the 2026-12-05 group integration.
The generator reported existing missing art. Backend changes came from shared main;
no backend code was authored for this integration. No live Claude/MongoDB calls
were used by the tests.

Event-order follow-up by OpenAI Codex for Jeffery Jean, 2026-12-05: reran
`story_events_test.tscn` with 53 passes and zero failures. Added deterministic
coverage for rapid event triggers while a banner is active, exact queue retention
through room travel, duplicate suppression, and draining the letter, Day 3, and
ledger notices in order. Each notice displays its matching content, starts
transparent, receives its full reading time, and finishes before its successor.
Reevaluation after draining does not replay notices. Only the test and this
documentation changed for this follow-up; no production behavior change was needed.

Banner layout follow-up by OpenAI Codex for Jeffery Jean, 2026-12-05: tested
1920x1080, 1100x700, 800x600, 568x320, 640x360, 320x568, and 390x844, then
returned to 1100x700. Checked wrapped text, viewport bounds, day HUD and visible
button clearance, and click-through behavior. Rendered ledger previews at
1100x700, 568x320, and 320x568 were visually inspected using the compatibility
renderer. On narrow screens below 400 pixels, the banner now starts at 120 pixels
instead of 105 to clear the stacked clue/settings controls. Fonts, colors, and
timing are unchanged. The event regression suite still passes 53 checks; import
completed without script errors. These simulate viewport sizes, not physical
Android device validation. The separate Sleep/day overlap observed at 320 pixels
was subsequently fixed in the sleep follow-up below. README was not changed.

Sleep follow-up by OpenAI Codex for Jeffery Jean, 2026-12-05: added temporary
blocked-sleep alerts and responsive Sleep positioning, and inspected rendered
desktop/portrait previews. Expanded the sleep test to 33 passing checks and layout
test to 392 passing checks. The real Settings overlay is blocked during sleep
confirmation and animation; its open state also blocks sleep. Cancellation signal
coverage verifies pause/touch restoration; this does not claim separate manual
Escape/title-bar checks. Repeated confirmation advances once, revoking requirements
before confirmation or during the fade blocks advancement, and Day 3 rejects
another sleep with feedback. Event (53), generic progression (42), requirements
(15), and current-day display regression suites also passed. No clue/NPC mechanic,
generated room, or README changes were made.

Circular sleep transition by OpenAI Codex for Jeffery Jean, 2026-12-05: replaced
the uniform fade with a quick iris close, black hold (subsequently increased to
0.75 seconds at the user's request), and iris open.
Verified the rendered closing shape and all 38 sleep checks, including keeping
the old day through closure/hold, revealing the new day on opening, and removing
the visual/input mask afterward. The event regression still passes 53 checks.

Confirmation styling by OpenAI Codex for Jeffery Jean, 2026-12-05: replaced the
default system-style ConfirmationDialog with a progression-owned Control panel.
Existing confirmation/cancellation signals and sleep validation remain connected.
Rendered previews were inspected at 1100x700, 320x568, and 568x320 using the
project's Mobile renderer. The layout suite passes 424 checks and sleep suite
passes 39, including the actual action-button signals and Escape cancellation.
No README, clue, NPC, or room changes were needed.

Manual Godot checks covered the styled button, blocked sleep, cancellation, and
Day 1 to Day 2 confirmation/fade in the isolated demo. The later clue-record and
availability connections were verified by automated integration tests, including
the real player ray, interaction button, evidence store, and bed flow. Full normal
manor collection-to-sleep testing subsequently passed in the updated case evidence
suite after the group added placement (165 checks).

From the repository root, replace `godot` with your executable if needed:

```text
godot --headless --path game --import
godot --headless --path game res://tests/story_events_test.tscn
godot --headless --path game res://tests/clue_availability_test.tscn
godot --headless --path game res://tests/daily_requirements_test.tscn
godot --headless --path game res://tests/bed_sleep_test.tscn
godot --headless --path game res://tests/day_progression_test.tscn
godot --headless --path game res://tests/current_day_display_test.tscn
```

### Normal gameplay and preferred demo

1. Press F5 to start normal gameplay. Enter the ground-floor Guest Room from the
   Main Hall, approach the bed, and select Sleep. Before collecting the three
   assigned Day 1 clues, expect the temporary missing-clues alert.
2. For an isolated successful-flow test, open `res://tests/bed_sleep_demo.tscn`
   and press F6. The labeled development scene starts beside the bed.
3. Try blocked Sleep. Select **Simulate today's activities complete**; this now
   simulates discoveries of the day's authored resources through the real
   `EvidenceState.discover()` API rather than forcing a completion flag.
4. Test cancellation, then confirm Sleep. Expect Day 2 after the fade. Without
   further discoveries, another sleep attempt must be blocked.
5. Simulate Day 2 discoveries and sleep to Day 3. Sleeping again is blocked;
   this demo does not implement the ending. Stop with F8; F5 returns to normal play.

`day_progression_demo.tscn` is an older, isolated state/event harness. It directly
reports completion and enables the legacy End Day control; it does not demonstrate
the production evidence requirements or enforce the production Day 3 boundary.
Use the bed-sleep demo for the current gameplay flow. Neither demo is loaded by
normal gameplay, and simulated discovery controls must stay out of production.

For Story 4, the bed demo also shows the Day 2 notice after confirmed sleep.
Simulating Day 2 discoveries queues the letter milestone, and sleeping again queues
the Day 3 opening. The demo does not simulate Day 3 evidence; the ledger condition
is covered by `story_events_test.tscn`. Manual visual verification confirmed the
Day 2 banner appeared after the sleep fade at 1100x700. Automated checks verified
all five triggers, early-disclosure prevention, reading-time pause, once-only
history, and room-change retention. Existing progression, requirements, sleep,
clue-availability, day-display, evidence, settings, and introduction suites passed
with StoryEvents enabled. The later shared update added production placement,
verified with the case evidence suite described above.

## Preservation history

The local progression work was integrated onto shared main commit `3b33fce` on
2026-12-04 using branch `codex/day-progression-integration`. The shared display API
and styling were retained. All 13 pre-update local files were backed up and hash
verified in the external `capstone-backup-20261204` folder. The Git stash named
`Day progression before shared update 2026-12-04` and older stashes were retained.
The earlier prototype remains on `feature/day-progression`; its original saved
edits were not applied wholesale. No commits or pushes were made by the subsequent
progression implementation or this documentation cleanup.

## Story source

The original story text below is preserved from the existing document. Its source
is `D:\Downloads\New folder\userstorys.docx`, epic **Day Progression Mechanic**.
The current implementation and limitations are summarized above; the stories are
requirements, not claims that every criterion has been completed.

## Original story text
Epic: Day Progression Mechanic
Epic Description
The Day Progression Mechanic controls how time advances throughout the murder-mystery game. As the player investigates the environment, talks to NPCs, and completes objectives, they will eventually be able to progress to the next day. Advancing the day will cause the game world to change. New clues may appear, NPCs may move to different locations or change their behavior, and new events may occur based on the player's previous actions. This mechanic helps make the game feel dynamic while encouraging the player to carefully investigate each day before deciding to move forward.

User Story 1 – Advance to the Next Day

As a player, I want to advance to the next day after completing the required activities, so that I can continue progressing through the murder mystery and experience new events.
Acceptance Criteria
Given the player has completed the required activities for the current day,When the player selects the option to end the day,Then the game should advance to the next day and update the displayed day number.
Given the player has not completed the required activities,When the player attempts to advance to the next day,Then the game should prevent progression and inform the player that there are still required activities to complete.

User Story 2 – Display the Current Day

As a player, I want to see what day I am currently on, so that I can understand where I am in the investigation timeline.
Acceptance Criteria
Given the player is actively playing the game,When a new day begins,Then the game should clearly display the current day number.
Given the player advances from one day to another,When the transition is completed,Then the displayed day should update to the correct new day.
User Story 3 – Introduce New Clues as Days Progress

As a player, I want new clues to become available as the days progress, so that I can uncover more information about the murder and continue the investigation.
Acceptance Criteria
Given the player advances to a day containing a new clue,When the new day begins,Then the clue should appear in its predetermined location or become available through an NPC.
Given a clue has not yet been unlocked,When the player is on an earlier day,Then the clue should not be accessible until the appropriate day is reached.

User Story 4 – Trigger Day-Based Events

As a player, I want new events to occur on different days, so that the game world changes over time and the mystery continues to develop.
Acceptance Criteria
Given the player reaches a day with a scheduled event,When that day begins or the event conditions are met,Then the appropriate event should be triggered.
Given an event belongs to a specific day,When the player has not yet reached that day,Then the event should not occur.
Examples of events could include an NPC disappearing, an argument between characters, a new crime scene becoming available, or an NPC revealing important information.

User Story 5 – Update NPC Behavior Between Days

As a player, I want NPC locations, dialogue, or behavior to change as the days progress, so that the characters react to events and the world feels alive.
Acceptance Criteria
Given the player advances to a new day,When an NPC has a scheduled change for that day,Then the NPC's location, dialogue, or behavior should update.
Given an NPC has learned about an event from a previous day,When the player talks to that NPC afterward,Then the NPC should provide dialogue appropriate to the current state of the investigation.
User Story 6 – Preserve Previous Investigation Progress

As a player, I want my discovered clues and investigation progress to remain after advancing to another day, so that I do not lose important information needed to solve the mystery.
Acceptance Criteria
Given the player has discovered clues during the current day,When the player advances to the next day,Then previously discovered clues should remain recorded in the player's investigation data.
Given the player has interacted with NPCs or triggered important events,When a new day begins,Then the game should remember those interactions and use them when determining future dialogue, clues, or events.
