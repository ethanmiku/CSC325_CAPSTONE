# User Story 3: introduce new clues as days progress

Authors: Jeffery Jean and OpenAI Codex.

## Scope and ownership

US-25 / issue #31 requires new clues to become accessible on their assigned day
and unavailable before it. The production-room route is implemented by the
team's merged PR #89. Story 1 (PR #95) connects its existing CaseProgression query
and day-change signal to confirmed Guest Room sleep.

This change adds focused regression coverage and documents that integration.
It introduces no production clue mechanic, duplicate schedule, or extra
EvidenceObject availability check. Authored EvidenceData.available_from_day and
prerequisite_evidence_ids remain the single source of clue unlock rules;
EvidenceState enforces them for both interactions and direct discovery calls.
Clue placements, sprites, collisions, journal, README, and backend are unchanged.
NPC clue awards are not implemented or claimed.

## Acceptance and verification

The existing case_evidence_test visits the actual manor rooms, verifies locked
clues are hidden and unreachable, collects all eight clues with the real player
interaction, confirms Guest Room sleep for both day changes, and checks the
ledger's prerequisites and journal. This includes the production appearance path.

The focused clue_availability_test adds coverage for:

- Every sleep requirement resolving to exactly one authored clue with the same day.
- Direct early awards being rejected for all future-day resources.
- Display-only day changes being unable to unlock future clues.
- An already-loaded interaction updating after the actual day changes.
- A newly loaded object immediately reading the current day.
- Owner-disabled or hidden objects remaining inaccessible after unlock.
- Earlier-day availability and discovery records surviving advancement.
- Unscheduled sample resources and empty props retaining their existing behavior.

The focused test advances shared state only after real evidence requirements are
satisfied; the existing case test separately exercises the real bed transition.
Run with Godot 4.7.2 after a headless import:

```text
godot --headless --path game res://tests/clue_availability_test.tscn
godot --headless --path game res://tests/case_evidence_test.tscn
```

For manual review, use F5 and collect the assigned Day 1 clues, then confirm sleep
in the ground-floor Guest Room. Check Day 2 clues in Clara's Bedroom, Snowy
Backyard, and upstairs Guest Room. After the next confirmed sleep, check the
Brass Key in Library Study and the Financial Ledger in Edmund's Bedroom.
Earlier days must block future-day clues; the ledger additionally requires all
seven other clues. This is a review procedure, not a claim of a new manual run.

## PR dependency

This branch targets codex/user-story-1-sleep while PR #95 awaits merge. Its diff
contains only this story's tests and documentation. Retarget to main and inspect
the diff after #95 merges; rebase if the merge strategy changes commit ancestry.
Do not merge this verification PR before its sleep-state dependency.

## Recorded validation (2026-12-06)

Godot 4.7.2 headless import passed without SCRIPT ERROR. All 13 game test scenes
passed, including 40 focused clue-availability checks, 165 production-case checks,
and 105 room-travel checks. Room-generation validation passed with existing
missing-art notices. The Python 3.14 environment satisfied requirements.txt;
Django CI-settings checks from backend/ passed and 143 tests ran successfully
with 13 MongoDB-dependent skips and a missing staticfiles-directory warning.
No live Claude/MongoDB calls, new manual playthrough, or physical Android test
is claimed. The full staged diff contains only this document and the test scene,
script, and required UID.
