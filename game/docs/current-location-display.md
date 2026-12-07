# Room-entry location notice

Authors: John Rosario Castro; Codex (AI-assisted implementation).

A gold pixel-text notice appears near the top center whenever a gameplay room loads. It matches the New Clue Found notice's Pixelify Sans font, gold text, and dark outline, inside a dark mahogany background with a thin gold border matching the Clues button, without a LOCATION caption. The whole panel fades together. It fades in for 0.25 seconds, holds for four seconds, and fades out for 0.6 seconds. The room owns the notice, so it clears on departure and reappears for the destination (including revisits).

Room names come from existing room_key metadata with readable capitalization and possessive names for Clara and Edmund. The notice is placed below Settings and Clues, fits narrow viewports, ignores input, and pauses its reading time during room fades, Settings, or an open journal. Expired notices stay hidden until entering another room. Generated scenes, movement, and progression rules are unchanged.

Open game/project.godot, open game/maps/main_hall/main_hall.tscn, and press F6. F5 now opens the main menu, whose New Game/Continue routing is still pending. Walk through a doorway, wait about five seconds to see the room name disappear, and return to test a fresh notice. The branch is based on main and has no tutorial dependencies. Implementation branch: feature/current-location-display. Run res://tests/current_location_test.tscn after importing the project to check transitions, names, centering, pause behavior, and the notice lifetime.


The room notice loads Pixelify Sans from shared_assets/fonts/pixelifysans.ttf, which is byte-identical to the previous settings-menu copy. Its compact panel design, typography, position, and fade timing are unchanged. Authors: John Rosario Castro; Codex (AI-assisted shared-asset cleanup).
