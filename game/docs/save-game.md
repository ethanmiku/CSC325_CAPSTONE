# Manual Save Game

Contributors: Fred Zheng and Sean Wallace agreed on feature scope. OpenAI Codex implemented and tested the Godot changes and wrote this document.

## Player flow

Open **Settings**, select **Save Game**, and answer **Yes** or **No**. **Yes** saves the investigation as it stands and replaces the account's previous slot on success. Settings displays the result. **No** leaves the slot as it was. **Log Out** is visible and disabled pending account integration.

Saving requires an active account and a supported investigation room after the opening cutscene. The save service blocks saving while the room is changing, a dialogue box is open, or an NPC request is pending. The tutorial is before the investigation checkpoint.

## Local format and restore

The slot is version 1 JSON at `user://saves/<SHA-256 of stable account ID>.json`. It contains the account fingerprint, authoritative investigation day, room ID, evidence IDs in discovery order, Claude dialogue playthrough UUID, and the investigation checkpoint. The save service writes and verifies a staging file before replacing the slot. The previous file remains readable if replacement is interrupted. A successful write leaves one save per account. Use one running game instance per account on a device because simultaneous saves share the same staging file.

Continue validates the slot against the authored clue catalog, including the saved day and prerequisite order. It verifies the complete clue sequence before entering the saved room at its default spawn. Once the room is ready, it restores the dialogue UUID and starts investigation audio. A compatible live case has the saved day and an evidence sequence that is a prefix of the saved one.

The version 1 slot does not contain story event history. A different day or an incompatible live case returns an explicit error. New Game can start a fresh Day 1 case and rotate its dialogue UUID while retaining the manual slot. Resetting a running case is unavailable pending a progression reset contract.

## Remaining integration for Sean

- **Account lifecycle.** Coordinate with Angel to expose a stable, server-verified account ID that survives reconnects and credential rotation. Call `SaveGame.set_account_id(stable_id)` once the identity is verified. Clear it with `SaveGame.set_account_id("")` on logout, expiration, or account switch, and return to an account-gated screen before opening another investigation. Keep the bearer token in the authenticated dialogue flow and out of the save slot.
- **Progression restore and reset.** Coordinate with Jeffrey on public operations to restore the authoritative day and story-event history before applying saved evidence, defer milestone dispatch during restore, and recompute requirements once all clues are verified. Define how version 1 slots load without event history. New Game must reset day, requirements, event history, active and queued notices, the HUD alert, and evidence, then queue the fresh Day 1 events once. Until this is wired, Continue returns an error when the authoritative day differs and New Game rejects an active-case reset.
- **Title-screen handoff.** Coordinate with John on the production menu. Gate Continue on the verified account and slot, await `SaveGame.load_saved_game()`, and show its error if one is returned. Enter the tutorial only after `SaveGame.reset_for_new_game()` succeeds. Keep the opening-cutscene handoff to Main Hall and the successful Continue audio start intact.
- **Acceptance checks.** Cold-start Day 2 and Day 3 slots, confirm the saved day and ordered clues, then check the next sleep or milestone. Start a new case from Day 3 and verify no old notices, clues, or dialogue UUID carry over. Reconnect the same account and confirm its slot is still visible. Switch accounts and verify slots and live case state stay isolated.

## Test in Godot 4.7.2

From the repository root, import and run the automated scene. It creates and removes its own randomly named account slots and needs no backend.

```sh
godot --headless --path game --import
godot --headless --path game res://tests/save_game_test.tscn
```

To try the Settings UI in a game window, run the same test scene in manual mode:

```sh
godot --path game res://tests/save_game_test.tscn -- --manual
```

1. The harness starts in Main Hall on Day 1 with two journal clues and a temporary account.
2. Open Settings, scroll to **Save Game**, and choose **No**. Open the prompt again and choose **Yes**. Check for **Game saved.** and the disabled **Log Out** shell.
3. Close Settings, walk upstairs, then press **F8**. The harness calls the same Continue interface and returns you to Main Hall's default spawn with Day 1 and both clues.
4. Close the game window to end the session and clean up the test slot.
