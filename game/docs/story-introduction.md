# Story introduction

Issue #74 · Implemented by Codex

Blackwood Manor opens with a scripted prologue based on [the canonical narrative](narrative-content.md). The storm separates Arlen Elseworth from his family and brings him to the manor. Edmund offers supper and a bed, reprimands Arthur, then resumes his welcoming manner. A blackout precedes the discovery of Edmund's murder inside his locked study. The final line sets the Day 1 objective to search for evidence and question the five suspects.

The prologue uses existing room art, character sprites, and the shared dialogue box. Scripted lines use its pagination and the active dialogue speed. The player and movement controls enter with Main Hall after the existing room fade.

## Play and test

- Press **F5** in the Godot editor, or open `maps/story_intro/story_intro.tscn` and press **F6** to run the scene on its own.
- Press **Enter** or **Space**, click or tap **Continue**, or click or tap the dialogue panel. The first advance finishes typing and the next continues. Advancing past the Day 1 objective starts normal gameplay.
- Run the focused offline test from the repository root with `godot --headless --path game res://tests/story_intro_test.tscn`.

## Startup and future saves

The current project has a single startup scene and no saved-game loader. Startup opens the prologue, which hands off to the existing Main Hall `start` spawn. Doors load their room destinations directly. When a save loader is introduced, route **New Game** to the prologue and **Continue** directly to the saved gameplay room and state.

## Dialogue and Day 1 progression

The prologue supplies local text through `DialogueBox.show_scripted_line()` and advances on `scripted_line_finished`. Both modes use the same typewriter, pagination, and advance controls. NPC interviews still open through `DialogueBox.open()`, submit questions through `question_submitted`, and display replies or errors from the existing `ClaudeDialogue` flow.

The Day 1 objective is presented in the final scripted line. The handoff uses `RoomTransition` to enter ordinary gameplay. When day progression is implemented, the new-game flow can initialize Day 1 at that handoff, and the save loader can restore the saved day and evidence state before opening the saved room.
