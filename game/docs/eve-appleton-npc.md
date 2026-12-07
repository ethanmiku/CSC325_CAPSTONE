# Eve Appleton in the playable manor

Author: OpenAI Codex, implementing Jeffrey Jean's requested Eve feature.

## Scope

Eve is implemented on main's existing room, evidence, progression and dialogue
APIs. The feature branch can run independently of the Arthur and Clara work.

## Implementation

- `game/entities/eve_appleton/eve.tscn`: uses the existing four-direction idle
  strip, front-facing frame, native 32-pixel frame size and scale, with the same
  feet collision and interactable metadata as Arthur and Clara. These idle
  frames are directions, not an animation cycle; Eve remains stationary.
- `game/entities/eve_appleton/eve_day_dialogue.gd`: deterministic greetings using
  established narrative disclosures, with no confession or accusation mechanic.
- `game/entities/player/interactor.gd`: recognizes `eve_appleton`, selects her
  greeting and reuses the existing dialogue, account and error handling.
- `game/ui/dialogue_box/dialogue_box.gd`: measures the panel's usable width
  when paginating the first greeting, before the nested label finishes layout.
- `game/maps/room.gd`: instantiates one Eve in the real dining room. Placement is
  idempotent. No generated room scenes or layouts were edited.
- `game/tests/eve_npc_test.gd`, its `.uid`, and `.tscn`: focused integration and
  disclosure checks, including the configured F5 entry route.
- This document and the greeting script's `.uid` complete the feature files.

## Location and directions

Days 1, 2 and 3: Dining Room, local feet position `(56, 127)`, west of the dining
table. From the Main Hall, take the upper east/right doorway (D3), then walk south
along the left side of the table. Stand just south of Eve, face north and press
Enter or the interaction button. Her chosen present-day location is a shared,
accessible room; it does not establish or change her claimed murder-night alibi.
No relocation is needed. Every interaction reads the live shared day and evidence
state, including immediately after transitions, without creating another Eve.

## Story and evidence behavior

The source is `narrative-content.md` and the existing `eve_appleton` seed profile.
Eve is the canonical murderer, but ordinary dialogue must not supply a confession.

| State | Greeting behavior |
| --- | --- |
| Day 1, any evidence | Warm introduction as former housekeeper and current merchant; sympathy for Clara. |
| Day 2, no torn letter | Guarded about painful memories, without naming Lazarus. |
| Day 2, torn letter discovered | Uneasy at Lazarus's first name; avoids identifying their relationship. |
| Day 3, no ledger | Increased discomfort, without revealing her son or compensation. |
| Day 3, ledger discovered | Acknowledges Lazarus was her son and refers to the payment; no murder confession. |

Uses `CaseProgression.current_day()` and `EvidenceState.is_discovered()` with
`blackwood_torn_letter` and `blackwood_financial_ledger`. The existing ledger
requires all seven other clues, including the Day 3 brass key. Unit checks also
cover impossible early-evidence combinations to ensure the day gate holds.

## Backend boundaries

The shared service sends `eve_appleton` to `/api/dialogue/message/` with the
existing session ID, player message and account token. No profile duplication,
API changes, credentials or dependencies are introduced. Offline greetings work
without an account once in the manor; after the greeting, signed-in players get
the existing question input. Existing service errors remain dismissible.

The existing API has no day/evidence context fields. Consequently, this feature's
later disclosures are deterministic greetings; freeform replies remain governed
by the server-owned existing profile and conversation history. No new secrets are
injected into player messages or server prompts. Live authentication, deployed
profile availability and real Claude answers were not verified. The seed profile
exists, but narrative documentation still marks production ID confirmation pending.

## Verification

Godot 4.7.2 imports without script errors. The headless Eve scene passes
95 checks, including New Game and the story intro, walking from the Main Hall
to the Dining Room, keyboard and button interaction, collision, day transitions,
evidence gates, and the unavailable-account path. The backend system check
passes and the test suite reports 169 tests with 14 skipped. The room validator
passes and reports the existing missing sprites.

The automated playthrough stubs authentication and does not call Claude.
Use the manual steps below to check a signed-in conversation.

## Manual F5 review

1. Open this worktree's `game/project.godot`, not the original day-progression
   checkout. Press F5. The configured entry is
   `res://ui/main_screen/main_screen_preview.tscn`.
2. Connect an account to enable New Game (existing requirement). Start New Game
   and continue through the introduction to the Main Hall.
3. Take the upper right doorway to the Dining Room; approach Eve west of the
   table from below. Press Enter; check the full Day 1 greeting and Continue.
   Signed-in play proceeds to questions. Close and interact again.
4. Collect the Day 1 clues and use the existing guest-room bed to advance.
   Revisit Eve on Day 2 before and after collecting the Torn Letter in Guest
   Room B. Only the latter greeting names Lazarus.
5. Collect the remaining Day 2 clues and sleep. Revisit on Day 3 before finding
   the ledger, then collect the brass key and financial ledger using the existing
   investigation route. Her next greeting acknowledges her son without confessing.
6. Check the journal, doors and movement. Eve remains in the dining
   room on every day, with one instance and accessible surrounding floor space.
