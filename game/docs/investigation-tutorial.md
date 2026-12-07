# US-10: Introduction to Movement

As a first-time player, I want to learn how to move and follow an on-screen marker so I can start exploring Blackwood Manor on my own.

## Main Hall lesson

Open `game/maps/movement_tutorial/movement_tutorial.tscn` and press **F6**. This scene inherits the generated Main Hall, including its art, collisions, doors, player, and normal entrance spawn at (168, 207). Only this tutorial variant starts movement practice. The ordinary Main Hall and Snowy Backyard scenes remain normal exploration rooms.

The introduction explains the investigation objective and keyboard or touch controls. After **Start walking**, try all four directions; diagonal input counts for both directions. Clues stays hidden while Settings remains usable below the instructions. Finishing direction practice reveals the beveled gold arrow and outlined ring beside the Guest Room door on the lower left. Walking toward that doorway completes the lesson, releases the existing doors, and lets the normal door transition enter the Guest Room.

## Scope and integration

The tutorial script and scene live in `game/maps/movement_tutorial/`. Reusable instructional UI and TutorialProgress remain in `game/ui/tutorial/`. The original backyard-only script and fountain start override are removed; `tools/build_rooms.py` again generates the backyard with the common Room script and its ordinary default spawn. Generated room scenes must still be rebuilt through the generator.

New Game and cutscene routing remain separate integration work. A controller that starts US-10 should load the dedicated movement tutorial scene rather than the ordinary Main Hall. Returning to Main Hall through the Guest Room uses the ordinary generated scene and does not repeat practice. This move does not change evidence availability, sleep progression, or other tutorial PRs.

## Manual checks

1. Run `maps/movement_tutorial/movement_tutorial.tscn` with **F6**.
2. Advance both introduction pages; movement stays locked while reading.
3. Try all four directions with WASD/arrows or the on-screen joystick. Check marks update, diagonal input counts both axes, and releasing input stops movement.
4. Open and close Settings; movement practice resumes and the controls remain available.
5. Follow the gold arrow to the Guest Room door on the lower left. Walk into it to enter the Guest Room.
6. Return to Main Hall from the Guest Room: no lesson repeats, doors work, and Clues is visible.
7. Run the ordinary Main Hall and Snowy Backyard scenes directly: neither starts the lesson.

Run `res://tests/investigation_intro_test.tscn` headlessly, also with `-- --preview-touch-tutorial` for the touch-instruction variant. It verifies input, control ownership, the Main Hall start, the lower-left destination, normal Guest Room travel, and ordinary room returns.

Authors: John Rosario Castro; Codex (AI-assisted movement tutorial and Main Hall relocation).

Door arrival uses the production door's Approach area and player collision overlap, not distance to the ring center. Players can finish from any valid part of the doorway, including a straight walk from the entrance height. The arrow disappears near the target so it cannot overshoot or turn back toward the player; the ring remains until completion. The regression test walks into the lower edge rather than lining up with the ring center. Authors: John Rosario Castro; Codex.

Automatic room-travel discovery uses room_key metadata to visit each authored room once. The inherited movement tutorial shares Main Hall's geometry and is exercised by investigation_intro_test instead of duplicating all five Main Hall exits in the generic walk, keeping that test within CI's existing per-scene timeout. Explicit room-walk arguments can still target the variant for focused checks.
