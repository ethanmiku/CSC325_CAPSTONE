# Room-entry location notice

Authors: John Rosario Castro; Codex (AI-assisted implementation).

A gold pixel-text notice appears near the top center whenever a gameplay room loads. It matches the New Clue Found notice's Pixelify Sans font, gold text, and dark outline, inside a dark mahogany background with a thin gold border matching the Clues button, without a LOCATION caption. The whole panel fades together. It fades in for 0.25 seconds, holds for four seconds, and fades out for 0.6 seconds. The room owns the notice, so it clears on departure and reappears for the destination (including revisits).

Room names come from existing room_key metadata with readable capitalization and possessive names for Clara and Edmund. The notice is placed below Settings and Clues, fits narrow viewports, ignores input, and pauses its reading time during room fades, Settings, Clues, or NPC dialogue. Expired notices stay hidden until entering another room. Generated scenes, movement, and progression rules are unchanged.

## Verify in Godot

1. Open `game/project.godot`. For a quick test, open `res://maps/main_hall/main_hall.tscn` and press **F6**.
2. Walk through a doorway. Check that the destination name appears near the top center and fades after about five seconds. Walk back to check that revisiting a room shows a fresh notice.
3. Open **Settings** or **Clues** while the notice is visible. Close the panel and check that the notice resumes with its remaining display time.
4. To check the normal route after integrating with current main, press **F5**, connect an account, and select **New Game**. Finish the intro and walk into another room. If you have a compatible save, you can also use **Continue** and check the notice in the restored room.

Run `res://tests/current_location_test.tscn` with **F6** to check transitions, room names, centering, pause behavior, and fade timing.


The room notice loads Pixelify Sans from shared_assets/fonts/pixelifysans.ttf, which is byte-identical to the previous settings-menu copy. Its compact panel design, typography, position, and fade timing are unchanged. Authors: John Rosario Castro; Codex (AI-assisted shared-asset cleanup).
