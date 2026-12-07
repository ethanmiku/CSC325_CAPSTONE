# Story banner styling

Author: OpenAI Codex.

The game uses the day banners’ serif font for the main menu controls, dialogue and
cutscene text, tutorial instructions, clue journal, and HUD. Godot selects
Baskerville Old Face, Georgia, or Noto Serif from the available system fonts.
The Blackwood Manor title uses the original Jacquard 24 font.
The journal, dialogue, tutorial panels, main menu controls, and interaction
button use the banners’ mahogany, brass, and ivory palette. The Settings
theme retains its existing colors, borders, spacing, and controls.

`ui/story_serif.tres` defines the font shared by the project and explicitly
themed controls. `ui/story_controls.tres` supplies the dialogue and tutorial
control styles. The day caption hides during dialogue and returns when the
dialogue closes, and sleep alerts resume their countdown once visible.
The journal fits all eight empty slots on a phone and uses a bright pulsing
outline to call attention to unread clues. Linear filtering keeps text sharp
on the menu, Settings, dialogue, journal, and tutorial panels.
