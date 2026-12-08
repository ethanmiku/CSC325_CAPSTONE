# Story introduction

Issue #74 · Story Introduction

- Contributor: Fred Zheng
- Implementation assistant: Codex

The scripted prologue follows the [canonical narrative](narrative-content.md). The prologue scene runs independently of the Issue #75 resources and NPC profiles. The storm separates Arlen Elseworth from his family and brings him to the manor. Edmund offers supper and a bed, reprimands Arthur, then resumes his welcoming manner. A blackout precedes the discovery of Edmund's murder inside his locked study. The final line sets the Day 1 objective to search for evidence and question the five suspects.

The prologue uses existing room art, character sprites, and the shared dialogue box. Scripted lines use its pagination and the active dialogue speed. The hall and study use cutscene copies of their previews with the embedded player removed. The player, movement controls, and day readout enter with Main Hall after the opening fades out.

## Play and test

- Open `maps/story_intro/story_intro.tscn` in the Godot editor and press **F6** to run the scene on its own.
- Press **Enter** or **Space**, click or tap **▼**, or click or tap the dialogue panel. The first advance finishes typing and the next continues. Advancing past the Day 1 objective starts normal gameplay.
- Run the focused offline test from the repository root with `godot --headless --path game res://tests/story_intro_test.tscn`.

## Starting and continuing a game

US-10 now has a dedicated Main Hall entry scene: `res://maps/movement_tutorial/movement_tutorial.tscn`. It inherits the room and teaches movement before guiding the player through the Guest Room door. The ordinary Main Hall remains exploration-only, so loading a saved room or returning through a door does not restart the lesson.

The game starts on the title screen. Once the player has connected an account, **New Game** opens `res://maps/story_intro/story_intro.tscn` through `RoomTransition` (see `game/docs/main-screen.md`), and the cutscene enters Main Hall at `start`.

**Continue** opens the saved room at its default spawn, restores the saved day and clues, and starts a fresh interview session. See [Manual Save Game](save-game.md).

## Dialogue and Day 1 progression

The prologue supplies local text through `DialogueBox.show_scripted_line()` and advances on `scripted_line_finished`. The prologue opts into the compact scripted panel with two lines per page and a gold advance arrow. Both modes use the same typewriter and pagination logic. NPC interviews still open through `DialogueBox.open()`, submit questions through `question_submitted`, and display replies or errors from the existing `ClaudeDialogue` flow.

**New Game** initializes Day 1 before the opening cutscene. Advancing past the final objective line enters ordinary gameplay in Main Hall. Jeffrey owns Day Progression.

The Main Hall Guest Room guide uses the same joined, beveled gold arrow as the US-13 sleep route, with a dark outline and no drop shadow. This visual update was made by Codex.

The movement instruction panels now use the same mahogany background, gold border/text accents, and 6px corners as the journal and sleep hints. The Main Hall Guest Room destination ring matches the dark-outlined gold clue/sleep rings; the target follows the authored Guest Room doorway, and arrival uses its Approach area. Authors: John Rosario Castro; Codex (AI-assisted visual consistency).
