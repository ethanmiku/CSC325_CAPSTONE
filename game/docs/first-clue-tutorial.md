# First clue tutorial

US-11 and US-12 are consecutive steps in the Grand Study. The Broken Pocket Watch is an existing Day 1 clue. The lesson uses the production clue placement authored in PR #89.

A gold arrow follows Arlen and points to the watch, which is marked by a pulsing ring. The arrow gives way to the Interact prompt once the watch is in reach. The regular Interact button inspects it, and the existing evidence system records it in Clues. The journal then prompts the player to open the watch entry, explains how the damage can support the investigation, and asks the player to acknowledge the explanation. After that, the journal closes and ordinary exploration resumes. Revisiting the watch cannot add it twice or repeat the lesson.

## Story handoff

The F6 launcher opens the regular Grand Study with the lesson active. When wiring the murder reveal, activate the study lesson before entering the regular Grand Study. The room mounts tutorial guidance while the lesson is active and uses its ordinary door connections.

## Manual check

1. Run the first-clue tutorial scene with **F6**. Clues should be hidden while you follow the arrow.
2. Walk toward the watch and press **!** when it appears. The brief New Clue Found notice does not pause movement.
3. The gold outline around **Clues** should pulse until you review the new clue. Open **Clues**, select **Broken Pocket Watch**, and press **Continue investigating**.
4. Check that the journal closes and you can move again. Return to the watch�s collection point: its sprite and interaction are gone, the journal contains one copy, and the guide stays closed.

Authors — rosaj21 (project work), Codex (AI-assisted tutorial implementation).

## PR #89 compatibility

Uses the production Grand Study watch and letter opener rather than duplicate practice objects. Discovery shows the non-blocking gold notice; full descriptions are read in Clues. The journal review signal and tutorial highlights remain available. CaseProgression owns clue availability and automatic day advancement.

Author: Codex, at John Rosario Castro’s request.

## First-encounter clue circles

The watch and letter opener each have a pulsing gold ring centered on their visible artwork. A tutorial-only overlay draws the rings above scenery. A ring is visible only while its clue is available and undiscovered; collection removes it and revisiting the room does not restore it. Resetting the case makes the clues new again. This does not add rings to ordinary production rooms.

Author: Codex, at John Rosario Castro’s request.

The upper-left instruction bar is hidden throughout the lesson. Gold clue circles and Clues-button/entry highlights provide discovery and review guidance instead.

All Clues-button reminders use the shared unread-evidence border, including the pocket watch. The old tutorial-specific glow and arrow are removed. Instructional list/detail callouts stop appearing after two actual journal closes in the current playthrough, including after returning to the study. Opening clue details still controls unread status; closing the panel does not pretend that evidence was reviewed. A new case resets the callouts.

Journal hints are dismissed after two closes of the tutorial panel while its guidance is shown. Closing Clues elsewhere does not dismiss unseen tutorial guidance.

Clue explanation acknowledgment is stored in shared case-local TutorialProgress state. Reading clears unread status; Continue investigating acknowledges the explanation. In the multi-clue lesson, Back to clues after reading also acknowledges that explanation. Closing the journal or dismissing hints does not complete the lesson. Returning resumes only unacknowledged clues; a new case resets this state. Tutorial instructions sit to the left of the journal, with a gold arrow pointing toward the discovered clue row. Authors: John Rosario Castro; Codex (AI-assisted implementation).

World-space clue guidance uses the same joined, beveled gold arrow and dark-outlined gold rings as movement and sleep guidance, without a drop shadow. Targeting, first-encounter visibility, interaction, and tutorial acknowledgment are unchanged. Journal connector arrows remain simple lines because they link textboxes to UI entries. Authors: John Rosario Castro; Codex (AI-assisted visual consistency).


World-space clue guidance uses the same joined, beveled gold arrow and dark-outlined gold rings as movement and sleep guidance, without a drop shadow. Targeting, first-encounter visibility, interaction, and tutorial acknowledgment are unchanged. Journal connector arrows remain simple lines because they link textboxes to UI entries. Authors: John Rosario Castro; Codex (AI-assisted visual consistency).


Tutorial clue entries use the same translucent gold fill, 3px gold border, 5px rounded corners, and gold glow in the first-clue and multi-clue lessons. The filled highlight identifies the clue awaiting tutorial acknowledgment and clears when that explanation is acknowledged. The separate border-only unread reminder and Clues-button reminder keep their existing behavior. Authors: John Rosario Castro; Codex (AI-assisted highlight consistency).

## Review order, room re-entry, and saves

Collect both study clues and read the second one first. Back to clues acknowledges
the open description and continues guiding the other clue. Walk through the normal
door to the upstairs hallway and back into the Grand Study to resume the unfinished
lesson during the same investigation. Once both explanations are acknowledged,
the door still opens the regular Grand Study, with the guidance dismissed.

Settings disables Save Game while the study lesson is active and tells the player to finish or leave
the tutorial room to save. The normal rooms use the existing save flow.

Author: Codex, at John Rosario Castro's request.
