# Story banner styling

Author: OpenAI Codex.

The game uses the day banners’ serif font for the main menu, dialogue and
cutscene text, tutorial instructions, clue journal, and HUD. Godot selects
Baskerville Old Face, Georgia, or Noto Serif from the available system fonts.
The journal, dialogue, tutorial panels, main menu controls, and interaction
button use the banners’ mahogany, brass, and ivory palette. The Settings
theme retains its existing colors, borders, spacing, and controls.

`ui/story_serif.tres` defines the font shared by the project and explicitly
themed controls. `ui/story_controls.tres` supplies the dialogue and tutorial
control styles. The day caption hides during dialogue and returns when the
dialogue closes. The journal uses brass section rules, evenly padded clue rows,
and a larger detail view with a separate location line.
The main menu text uses linear filtering for clean serif edges at small sizes.
