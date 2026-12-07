# Story introduction

Issue #74 · Story Introduction

- Contributor: Fred Zheng
- Implementation assistant: Codex

The scripted prologue follows the canonical narrative documented by Issue #75 in `game/docs/narrative-content.md`. That document arrives with PR #78. The prologue scene runs independently of the #75 resources and NPC profiles. The storm separates Arlen Elseworth from his family and brings him to the manor. Edmund offers supper and a bed, reprimands Arthur, then resumes his welcoming manner. A blackout precedes the discovery of Edmund's murder inside his locked study. The final line sets the Day 1 objective to search for evidence and question the five suspects.

The prologue uses existing room art, character sprites, and the shared dialogue box. Scripted lines use its pagination and the active dialogue speed. The player and movement controls enter with Main Hall after the existing room fade.

## Play and test

- Open `maps/story_intro/story_intro.tscn` in the Godot editor and press **F6** to run the scene on its own.
- Press **Enter** or **Space**, click or tap **Continue**, or click or tap the dialogue panel. The first advance finishes typing and the next continues. Advancing past the Day 1 objective starts normal gameplay.
- Run the focused offline test from the repository root with `godot --headless --path game res://tests/story_intro_test.tscn`.

## Startup and future saves

The agreed production flow is **Main Menu → New Game → Snowy Backyard Tutorial → Fade to Black → Opening Cutscene → Main Hall (Day 1)**.

John's menu and tutorial integration should route **New Game** to the tutorial and transition to `res://maps/story_intro/story_intro.tscn` after the tutorial's fade to black. The cutscene then uses `RoomTransition` to enter Main Hall at `start`. The current project entry point remains Main Hall until menu integration. Doors continue to load their room destinations directly.

When save loading is available, **Continue** should restore the saved gameplay room, spawn, progression, and evidence state. Sean is working on user accounts.

## Dialogue and Day 1 progression

The prologue supplies local text through `DialogueBox.show_scripted_line()` and advances on `scripted_line_finished`. Both modes use the same typewriter, pagination, and advance controls. NPC interviews still open through `DialogueBox.open()`, submit questions through `question_submitted`, and display replies or errors from the existing `ClaudeDialogue` flow.

The final scripted line presents the Day 1 objective, and the handoff enters ordinary gameplay. Jeffrey owns Day Progression. The new-game flow can initialize Day 1 at this handoff when progression is integrated.

The kitchen guide uses the same joined, beveled gold arrow as the US-13 sleep route, with a dark outline and no drop shadow. This visual update was made by Codex.

The movement instruction panels now use the same mahogany background, gold border/text accents, and 6px corners as the journal and sleep hints. The kitchen destination ring matches the dark-outlined gold clue/sleep rings; its target and completion conditions are unchanged. Authors: John Rosario Castro; Codex (AI-assisted visual consistency).
