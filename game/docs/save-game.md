# Manual Save Game

Contributors: Fred Zheng and Sean Wallace agreed on feature scope. OpenAI Codex implemented and tested the Godot changes and wrote this document.

## Player flow

Open **Settings**, select **Save Game**, and answer **Yes** or **No**. **Yes** saves the investigation as it stands and replaces the account's previous slot on success. Settings displays the result. **No** leaves the slot as it was. **Log Out** is visible and disabled pending account integration.

Saving requires an active account and a supported investigation room after the opening cutscene. The save service blocks saving while the room is changing, a dialogue box is open, or an NPC request is pending. The tutorial is before the investigation checkpoint.

## Local format and restore

The slot is version 1 JSON at `user://saves/<SHA-256 of stable account ID>.json`. It contains the account fingerprint, displayed day, room ID, evidence IDs in discovery order, Claude dialogue playthrough UUID, and the investigation checkpoint. The save service writes and verifies a staging file before replacing the slot. The previous file remains readable if replacement is interrupted. A successful write leaves one save per account. Use one running game instance per account on a device because simultaneous saves share the same staging file.

Continue validates the version, account, day, evidence IDs, playthrough UUID, checkpoint, and room with its authored default spawn. It restores state before the room enters the scene tree, so the journal starts with the saved clues and the player appears at the room's default marker. The save service lists the supported rooms and authored evidence resources. Update those lists when adding saveable rooms or clues and preserve existing IDs for save compatibility.

The current story checkpoint represents completion of the tutorial and introduction. The day field follows the existing day readout. Later day-transition logic should update that readout and can extend the format when it has additional state to restore. The restored UUID reconnects to the existing dialogue history, which can include messages sent after the manual save.

## Integration

- **Sean.** After authenticating, call `SaveGame.set_account_id(stable_id)` with a stable, immutable, unique account ID from the signed-in account. Use the same ID across logins, including after a display name or email change. When ending the session, call `SaveGame.set_account_id("")` and leave the current room for the sign-in flow. The next account enters gameplay through New Game or Continue so the previous account's live investigation is reset or replaced. The Settings scene exposes `%LogOutButton` as the disabled button shell.
- **John.** After identity is set, use `SaveGame.has_save()` to enable Continue. Call `SaveGame.load_saved_game()` from the unpaused menu and show the returned message if it is nonempty. On success the service schedules the room change. For New Game, call `SaveGame.reset_for_new_game()` and enter the tutorial on `OK`. This resets live progress and starts a fresh dialogue UUID while keeping the previous slot available until an explicit save. The existing opening cutscene calls `SaveGame.begin_investigation()` as it sends the player into Main Hall.
- **Jeffrey.** Call `DayProgression.set_displayed_day(day)` when a day transition completes. Continue restores that value before the destination room enters the tree. When day progression gains state beyond the day number, coordinate how it is restored before the room initializes and how saving stays blocked during any new transition or cutscene.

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

1. The harness starts in Main Hall on Day 2 with two journal clues and a temporary account.
2. Open Settings, scroll to **Save Game**, and choose **No**. Open the prompt again and choose **Yes**. Check for **Game saved.** and the disabled **Log Out** shell.
3. Close Settings, walk upstairs, then press **F8**. The harness calls the same Continue interface and returns you to Main Hall's default spawn with Day 2 and both clues.
4. Close the game window to end the session and clean up the test slot.
