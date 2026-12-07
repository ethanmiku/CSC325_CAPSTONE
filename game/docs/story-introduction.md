# Story introduction

Issue #74 · Story Introduction

- Contributor: Fred Zheng
- Implementation assistant: Codex

The scripted prologue follows the canonical narrative documented by Issue #75 in `game/docs/narrative-content.md`. That document arrives with PR #78. The prologue scene runs independently of the #75 resources and NPC profiles. The storm separates Arlen Elseworth from his family and brings him to the manor. Edmund offers supper and a bed, reprimands Arthur, then resumes his welcoming manner. A blackout precedes the discovery of Edmund's murder inside his locked study. The final line sets the Day 1 objective to search for evidence and question the five suspects.

The prologue uses existing room art, character sprites, and the shared dialogue box. Scripted lines use its pagination and the active dialogue speed. The hall and study use cutscene copies of their previews with the embedded player removed. The player, movement controls, and day readout enter with Main Hall after the opening fades out.

## Play and test

- Open `maps/story_intro/story_intro.tscn` in the Godot editor and press **F6** to run the scene on its own.
- Press **Enter** or **Space**, click or tap **▼**, or click or tap the dialogue panel. The first advance finishes typing and the next continues. Advancing past the Day 1 objective starts normal gameplay.
- Run the focused offline test from the repository root with `godot --headless --path game res://tests/story_intro_test.tscn`.

## Startup and future saves

US-10 now has a dedicated Main Hall entry scene: `res://maps/movement_tutorial/movement_tutorial.tscn`. It inherits the room and teaches movement before guiding the player through the Guest Room door. The ordinary Main Hall remains exploration-only, so loading a saved room or returning through a door does not restart the lesson.

The game starts on the title screen. Once the player has connected an account, **New Game** opens `res://maps/story_intro/story_intro.tscn` through `RoomTransition` (see `game/docs/main-screen.md`), and the cutscene enters Main Hall at `start`.

The previous Snowy Backyard tutorial route is retired. Handing off from the opening cutscene to the movement tutorial is separate, pending integration work; it must deliberately select the tutorial scene when appropriate. This location change does not alter `story_intro.gd` or the existing cutscene's normal Main Hall destination.

When save loading is available, **Continue** should restore the saved gameplay room, spawn, progression, and evidence state. Sean is working on user accounts.

## Dialogue and Day 1 progression

The prologue supplies local text through `DialogueBox.show_scripted_line()` and advances on `scripted_line_finished`. The prologue opts into the compact scripted panel with two lines per page and a gold advance arrow. Both modes use the same typewriter and pagination logic. NPC interviews still open through `DialogueBox.open()`, submit questions through `question_submitted`, and display replies or errors from the existing `ClaudeDialogue` flow.

The final scripted line presents the Day 1 objective, and the handoff enters ordinary gameplay. Jeffrey owns Day Progression. The new-game flow can initialize Day 1 at this handoff when progression is integrated.

The Main Hall Guest Room guide uses the same joined, beveled gold arrow as the US-13 sleep route, with a dark outline and no drop shadow. This visual update was made by Codex.

The movement instruction panels now use the same mahogany background, gold border/text accents, and 6px corners as the journal and sleep hints. The Main Hall Guest Room destination ring matches the dark-outlined gold clue/sleep rings; the target follows the authored Guest Room doorway, and arrival uses its Approach area. Authors: John Rosario Castro; Codex (AI-assisted visual consistency).
