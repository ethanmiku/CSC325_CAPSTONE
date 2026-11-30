# Restore Default Settings (US-31)

Author: OpenAI Codex, implementing GitHub issue #38 for Epic 07.

The GameSettings autoload keeps the current settings available when the player closes the menu or changes rooms. The reset applies 100% Master Volume, 100% SFX Volume, sound effects on, and Normal dialogue speed (30 characters per second). The menu refreshes from the same values applied to the audio mixer and dialogue box. Settings are kept for the current run.

Use the Settings button or Escape in a manor room to open the menu. The room pauses while the overlay is open. Preview Sound plays the existing door clip through the SFX bus. Select Restore Defaults and close the overlay to resume gameplay.

The headless settings test opens the real gameplay overlay, changes the controls, resets them, and checks the shared settings, the displayed values, the mixer, and the dialogue reveal rate. It also checks a fresh menu after a room transition. Run it from the repository root after the Godot import with `godot --headless --path game res://tests/settings_test.tscn`.

The Settings panel uses a local Godot theme with Pixelify Sans, antique-gold borders, and separate Audio and Dialogue sections. Live percentages display the current shared volume values. The centered panel scrolls on shorter screens, with Close Settings kept above the scroll area. Pixelify Sans is bundled with its SIL Open Font License in the Settings folder.

For PR #68, OpenAI Codex moved the GameSettings autoload into `game/services/game_settings/` while keeping its Godot UID. Opening Settings hides the touch controls and clears held movement. Settings releases its own touch-control disable when closed so gameplay can keep the controls hidden as needed. The headless test interrupts a simulated joystick drag with Settings and verifies that a fresh touch works after the overlay closes.
