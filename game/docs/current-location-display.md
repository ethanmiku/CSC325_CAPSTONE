# Room-entry location notice

Authors: John Rosario Castro; Codex (AI-assisted implementation).

A room-name card appears near the top center whenever a gameplay room loads. Codex matched it to the day banners with the shared story serif, ivory lettering, a mahogany panel, and a thin brass border. Linear filtering keeps the lettering clear at different viewport sizes. The card fades in for 0.25 seconds, holds for four seconds, and fades out for 0.6 seconds. The room owns the notice, so it clears on departure and reappears for the destination, including revisits.

Room names come from `room_key` metadata with readable capitalization and possessive names for Clara and Edmund. The notice sits below Settings and Clues, fits narrow viewports, and ignores input. Its timer pauses behind room fades, Settings, Clues, NPC dialogue, and overlapping story notices. Expired notices stay hidden until the player enters another room.

## Verify in Godot

1. Open `game/project.godot`. For a quick test, open `res://maps/main_hall/main_hall.tscn` and press **F6**.
2. Walk through a doorway. Check that the destination name appears near the top center and fades after about five seconds. Walk back to check that revisiting a room shows a fresh notice.
3. Open **Settings** or **Clues** while the notice is visible. Close the panel and check that the notice resumes with its remaining display time.
4. To check the normal route after integrating with current main, press **F5**, connect an account, and select **New Game**. Finish the intro and walk into another room. If you have a compatible save, you can also use **Continue** and check the notice in the restored room.

Run `res://tests/current_location_test.tscn` with **F6** to check transitions, room names, centering, pause behavior, and fade timing.
