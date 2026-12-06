# Main screen asset pack

Three reusable Godot 4 scenes based on Figma's **Main Screen**, node `1:6`:

1. `res://ui/main_screen/background.tscn` — original mansion texture, blur shader and readability gradient. Stretch to fill its parent.
2. `res://ui/main_screen/title.tscn` — editable, centered Blackwood Manor title using Jacquard 24.
3. `res://shared_assets/ui/menu_button.tscn` — 300 × 54 Button with gold accent, normal/hover/pressed/focus/disabled styles. Change `text` and connect `pressed`.

Open `res://ui/main_screen/main_screen_preview.tscn` and press F6 to inspect the assembled layout. The title and a single column of menu buttons are centered on the screen. The layout is sized for the project's default 1152 × 648 viewport with canvas-items stretch and `expand` aspect, and it stays centered on wider phones. The components can also be instanced independently.

A teal (`#33ad9e`, the website's message color) **CONNECT AN ACCOUNT TO PLAY** hint sits just above the buttons, because New Game, Continue and Manage API Keys stay disabled until sign-in.

The menu buttons, in order:

1. **New Game** and 2. **Continue**: disabled until gameplay routing is connected. `preview.gd` emits `menu_requested(action)` when they are pressed.
3. **Connect Account**: opens `<base_url>/accounts/signup/` in the system browser.
4. **Manage API Keys**: opens `<base_url>/accounts/`, where players add or remove their Anthropic API key. It is greyed out and disabled like New Game and Continue, because the game has no sign-in yet. The link is already wired for when sign-in enables it.
5. **Settings**: opens the same settings overlay the rooms use (`res://ui/settings_menu/settings_overlay.tscn`).

`base_url` is the backend address from `game/config/backend.json` (`ClaudeDialogue.base_url`), so by default the links go to https://blackwood.mozzydash.com/accounts/signup/ and https://blackwood.mozzydash.com/accounts/. The links use `OS.shell_open`. Tests replace the screen's `open_url` to capture the URL instead of opening a browser.

The main screen sets the settings overlay's `show_button_when_closed` to false, so the overlay's own button only appears as **Close Settings** while the menu is open. Esc also closes it.

## Why the login form was removed

Accounts and API keys are managed on the website, so the game no longer has username and password fields or a **Log In** button. The game also does not sign in to the backend: the dialogue API does not require an account. The *A Murder Mystery* subtitle was removed from the title.

`preview.png` is a Godot-rendered reference. `render_preview.gd` regenerates it when run with Godot's `--script` argument using a graphics renderer.

Source: https://www.figma.com/design/zzwNNu4B3vjq5VeYKZuX4K/MurderMystery-Prototype?node-id=1-6

Global resources live in `res://shared_assets/`: fonts and their SIL Open Font Licenses in `fonts/`, the mansion image in `backgrounds/`, and the menu button in `ui/`. Screen-specific scenes, scripts, and the readability shader remain in `res://ui/main_screen/`.

The mansion image was downloaded directly from the supplied Figma design. The shared image can also be used by settings screens without duplicating the texture.

## Purpose and authors

The main screen provides reusable visual assets for the title and menu layout. Following Angel’s review on PR #52, the Developer and Player account cards, sample credentials, test-account label, and autofill wiring were removed. Later the login form was replaced by links to the account website.

Authors: rosaj21 (original main screen assets, PR #52); Codex (AI-assisted account-card removal and documentation refactor); mozzyvr with Claude Code (centered layout, account links, Settings wiring, login form and subtitle removal).

## PR review

Open the preview with F6 and confirm that the title and buttons are centered, the teal hint shows above **New Game**, the buttons appear in the order above, **New Game**, **Continue** and **Manage API Keys** are greyed out, **Connect Account** opens the signup page in a browser, and **Settings** opens the settings menu. F5 opens the same scene at startup. To test gameplay while sign-in is being integrated, open Main Hall and press F6.

## Validation

The revised preview is rendered with Godot 4.7.2. `res://tests/main_screen_test.tscn` checks the button order, the teal hint above New Game, the link URLs, that Settings opens and closes the overlay, that New Game, Continue and Manage API Keys stay disabled, and that the title and buttons are centered. These assets do not add authentication or gameplay routing.
