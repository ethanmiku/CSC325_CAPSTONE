# Main screen asset pack

Three reusable Godot 4 scenes based on Figma's **Main Screen**, node `1:6`:

1. `res://ui/main_screen/background.tscn` — original mansion texture, blur shader and readability gradient. Stretch to fill its parent.
2. `res://ui/main_screen/title.tscn` — editable, centered Blackwood Manor title using the original Jacquard 24 font, cream lettering, and wine-colored shadow.
3. `res://shared_assets/ui/menu_button.tscn` — 300 × 54 Button with gold accent, normal/hover/pressed/focus/disabled styles. Change `text` and connect `pressed`.

Open `res://ui/main_screen/main_screen_preview.tscn` and press F6 to inspect the assembled layout. The title and a single column of menu buttons are centered on the screen. The layout is sized for the project's default 1152 × 648 viewport with canvas-items stretch and `expand` aspect, and it stays centered on wider phones. The components can also be instanced independently.

An ivory status above the buttons shows the account connection state. While approval is pending, the eight-digit code appears in brass and **Open browser** reopens the approval page.

The menu buttons, in order:

1. **New Game**: greyed out until the game is connected. Once **Account connected** shows, it calls `CaseProgression.start_new_game()` and fades into the story intro (`res://maps/story_intro/story_intro.tscn`) through `RoomTransition`. The intro ends in Main Hall, so this starts the game. If the token has expired by the time it is pressed, nothing happens and the button greys out again.

   `start_new_game()` returns the day to Day 1 (replaying Day 1 story events), clears discovered evidence, and gives `ClaudeDialogue` a new conversation session ID, so a second New Game in the same run doesn't keep the earlier playthrough's day, clues or NPC memory. Day 2 and Day 3 clues lock again because their availability follows the day. `GameAudio` needs no reset: it ends the investigation whenever a scene that isn't a room loads, which clears the day cue so the Day 1 chime plays again. A fresh launch of the app starts clean either way. Taps while the fade to the cutscene is running are ignored, so a double tap resets the playthrough only once.
2. **Continue**: enabled when the game is connected and that account has a save on this device. It loads the saved room, day and clues through `SaveGame.load_saved_game()`, ignores repeat taps while loading, and shows any load error in the status line. See [save-game.md](save-game.md).
3. **Connect Account** starts game linking. It displays the code and opens the browser approval page, which preserves the link through signup or login. Submitting the matching code takes the browser to the account page while Godot finishes connecting. The button displays **Cancel** while waiting and **Disconnect** after approval.
4. **Manage API Keys** becomes available once the game is connected, even if the player has no saved key. It opens `<base_url>/accounts/`, where players add or remove their Anthropic API key.
5. **Settings**: opens the same settings overlay the rooms use (`res://ui/settings_menu/settings_overlay.tscn`). On the title screen it shows the audio and dialogue settings, **Restore Defaults**, **Quit Game** (closes the app), and **Dev Console** for developer accounts. Rooms set the overlay's `in_game`, which adds **Save Game** and **Log Out** and turns Quit Game into **Quit to Title**.

`GameAuth` uses the hosted address in `game/config/backend.json` unless `BLACKWOOD_BACKEND_URL` is set. It keeps the game token in memory when the player changes scenes. The title screen opens browser pages with `OS.shell_open`. Tests replace `open_url` to capture the URLs.

The main screen sets the settings overlay's `show_button_when_closed` to false, so the overlay's own button only appears as **Close Settings** while the menu is open. Esc also closes it.

## Why the login form was removed

Players log in or sign up on the website and approve the game link there. The title screen and dialogue test scene share the same `GameAuth` autoload. The *A Murder Mystery* subtitle was removed from the title.

`preview.png` is a Godot-rendered reference. `render_preview.gd` regenerates it when run with Godot's `--script` argument using a graphics renderer.

Source: https://www.figma.com/design/zzwNNu4B3vjq5VeYKZuX4K/MurderMystery-Prototype?node-id=1-6

The menu controls and day banners share `res://ui/story_serif.tres`. The title uses `res://shared_assets/fonts/jacquard24.ttf`, with its Open Font License alongside it. The mansion image and menu button live in `res://shared_assets/`. Screen-specific scenes, scripts, and the readability shader live in `res://ui/main_screen/`.

The mansion image was downloaded directly from the supplied Figma design. The shared image can also be used by settings screens without duplicating the texture.

## Purpose and authors

The main screen provides reusable visual assets for the title and menu layout. Following Angel’s review on PR #52, the Developer and Player account cards, sample credentials, test-account label, and autofill wiring were removed. Later the login form was replaced by links to the account website.

Authors: rosaj21 (original main screen assets, PR #52); Codex (AI-assisted account-card removal, documentation, and title-screen game linking); mozzyvr with Claude Code (centered layout, account links, Settings wiring, login form and subtitle removal, New Game routing to the story intro, Continue and the separate title-screen Settings).

## PR review

Press **F5** to open the title screen. With Django running, click **Connect Account**, confirm the code appears in Godot, and approve the matching code in the browser. After Godot shows **Account connected**, verify that **New Game** and **Manage API Keys** light up, **Manage API Keys** opens the account page, and **Disconnect** greys both out again. Connect again and press **New Game**: the screen fades into the opening cutscene, and advancing past the last line enters Main Hall. Save in Settings, choose **Quit to Title**, and check that **Continue** lights up and returns you to the saved room. To test gameplay separately, open Main Hall and press **F6**.

## Validation

`res://tests/main_screen_test.tscn` checks centered layout, Settings, the pending code and browser link, cancellation, and enabling **New Game** and **Manage API Keys** after approval while **Continue** stays disabled for an account without a save. It checks that **New Game** does nothing while disconnected, opens the story intro once connected (a double tap resets once and starts only one transition), and that the connection survives that scene change. Before pressing it, the test reaches Day 2 with three clues and plays the Day 2 cue, as in the PR #104 review. Afterwards it checks Day 1 in the state and the HUD, no discovered clues, a locked Day 2 clue, a new dialogue session ID, a cleared day cue, and an event history holding only the Day 1 event. Finally it connects an account that has a Day 2 save and checks that **Continue** enables, ignores a second tap, and opens the saved room with the saved day, clue and dialogue session. It fails after 15 seconds instead of hanging if no transition starts.
