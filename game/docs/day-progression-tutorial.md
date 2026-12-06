# US-14: Tutorial — Automatic Day Progression

As a new player, I want guidance explaining when the investigation advances to the next day so that I understand how collecting the required clues progresses the case.

Acceptance Criteria:

- Given the player has reviewed the two study clues, when this tutorial begins, then it explains that the day advances automatically after all current-day clues are collected.
- Given the current day's requirements are incomplete, when another clue is collected, then the guide updates its remaining-clue count using CaseProgression's authored requirements.
- Given the last required Day 1 clue is discovered, when CaseProgression reports Day 2, then the guide explains the new day and completes this lesson once.
- Given the lesson is complete, when a later day begins, then the introduction does not repeat.

Possible Technical Tasks:

- Show a non-blocking guide after the two study clues have been reviewed.
- Read the existing CaseProgression clue requirements and subscribe to its day_changed signal.
- Keep the hint available across room changes and hide it during cutscenes.
- Explain the first successful day change and record session-local completion.
- Reset the guide when EvidenceState starts a new case.
- Test incomplete requirements, automatic advancement, completion, and reset.

There is no End Day button in PR #89. This guide never advances the day or defines its own requirements. It uses the production case's eight clues and respects their day/prerequisite gates. Discovery uses the brief gold notice; detailed evidence remains in Clues.

Authors — John Rosario Castro (project work), Codex (AI-assisted implementation).
