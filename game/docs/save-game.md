# Manual Save Game

Contributors: Fred Zheng and Sean Wallace agreed on feature scope. OpenAI Codex implemented and tested the first Godot save service and wrote the original version of this document. Sean Wallace with Claude Code (Anthropic) wired it into the game: the account ID, Continue, day restore, Quit to Title and Log Out.

OpenAI Codex updated Continue to start a fresh interview session.

## Player flow

1. On the title screen, **Connect Account**. Save files are per account.
2. **New Game** starts a fresh case. **Continue** is enabled when the connected account has a save on this device. It opens the saved room at its default spawn, on the saved day, with the saved clues.
3. In a room, open **Settings** and select **Save Game**, then **Yes** or **No**. **Yes** saves the investigation as it stands and replaces the account's previous save. **No** leaves the save as it was.
4. **Quit to Title** and **Log Out** in a room ask first, because unsaved progress is lost. **Log Out** also disconnects the account.

Saving requires a connected account and a manor room after the opening cutscene. It's blocked while the room is changing, a dialogue box is open, or an NPC reply is pending. The tutorial and opening cutscene can't be saved.

Title-screen Settings shows only the audio and dialogue settings, **Restore Defaults**, **Quit Game** (closes the app), and **Dev Console** for developer accounts. Save Game and Log Out appear only in rooms. The title screen already has **Disconnect**.

## Which account a save belongs to

When the player approves a game link, the backend's poll response includes `account_id`, the account's stable ID ([accounts.md](../../backend/docs/accounts.md#game-account-linking)). `GameAuth` keeps it, and `SaveGame` follows it through `GameAuth.status_changed`.

- It stays the same across reconnects, so the same save shows up after reconnecting.
- It survives token expiry, so a long session can still save locally. **Disconnect** and **Log Out** clear it.
- A backend that doesn't send `account_id` leaves it empty. Saving then says "Sign in to save your game."

The save stores a hash of the ID, never the bearer token.

## Local format

The save is version 1 JSON at `user://saves/<SHA-256 of account ID>.json`. It contains the account hash, investigation day, room ID, evidence IDs in discovery order, the Claude dialogue playthrough UUID, and the investigation checkpoint. The save service writes and verifies a staging file before replacing the save, and the previous file stays readable if replacement is interrupted. A successful write leaves one save per account. Use one running game per account on a device, because simultaneous saves share the same staging file.

The dialogue UUID remains in the version 1 format for compatibility with older builds. Continue generates a new UUID.

Saves are local only. Syncing them to MongoDB was considered and left out for time: it needs a model, endpoints, upload and download, and rules for a local save that differs from the server's.

## How Continue restores a case

`SaveGame.load_saved_game()` validates the save against the authored clue catalog, including the saved day and prerequisite order. It then calls `CaseProgression.restore_case(day, evidence)` to replace the in-memory case.

1. Clears queued story notices and the HUD alert.
2. Sets the saved day with `DayProgressionState.restore_day()`. This happens first, so clues from later days are available when they're rediscovered.
3. Resets evidence and rediscovers each saved clue in order.
4. Starts a fresh dialogue session.
5. Evaluates the day's story events. Events from earlier days never fire again, because events only fire on their own day. The current day's notices show once as a recap.

If a clue can't be restored or the room can't open, Continue starts a fresh case and returns an error, so no half-restored case is left. Once the room is ready, investigation audio starts.

### NPC memory after loading

Continue restores your saved room, investigation day, and discovered clues. NPCs can discuss facts those clues unlock, but they don’t remember earlier conversations after Continue. This prevents a reply from later in the investigation from reappearing if you load an older save. During uninterrupted play, interview history still follows you across rooms and is available when you return to the same NPC. The old exchanges stay in the backend under the previous dialogue session.

**New Game** calls `SaveGame.reset_for_new_game()`, which runs `CaseProgression.start_new_game()`. It also clears notices and the HUD alert. The account's save is kept until the next save.

## Test in Godot 4.7.2

From the repository root, import and run the automated scenes. They create and remove their own randomly named account saves and need no backend.

```sh
godot --headless --path game --import
godot --headless --path game res://tests/save_game_test.tscn
godot --headless --path game res://tests/main_screen_test.tscn
godot --headless --path game res://tests/settings_test.tscn
```

`save_game_test` covers the account ID from `GameAuth`, saving and its blocks, failed writes, account isolation, invalid saves, and cold-start Day 1, Day 2 and Day 3 restores with stale notices cleared. It also checks a New Game from Day 3 and verifies that loading an earlier save starts a fresh interview session. `main_screen_test` covers Continue, and `settings_test` covers the room and title menus, the leave prompt, and Log Out.

To try saving in a game window without a backend, run the save test in manual mode:

```sh
godot --path game res://tests/save_game_test.tscn -- --manual
```

1. The harness starts in Main Hall on Day 1 with two journal clues and a temporary account.
2. Open Settings, scroll to **Save Game**, and choose **No**. Open the prompt again and choose **Yes**. Check for **Game saved.**
3. Close Settings, walk upstairs, then press **F8**. The harness calls the same Continue interface and returns you to Main Hall's default spawn with Day 1 and both clues.
4. Close the game window to end the session and clean up the test save.

## End-to-end check with a backend

Run the backend locally (`python manage.py runserver` from `backend/`) and start the game with `BLACKWOOD_BACKEND_URL=http://127.0.0.1:8000 godot --path game`.

1. Connect, start a **New Game**, finish the intro, and save in Main Hall.
2. **Quit to Title** and confirm. **Continue** lights up, and it returns you to Main Hall with your clues.
3. Sleep to Day 2 and save. Close the game, relaunch, connect, and press **Continue**. The game loads on Day 2.
4. **Log Out** from a room and confirm. You return to the title screen disconnected, and **Continue** is disabled.
5. Connect a different account. It has its own save, or none.
