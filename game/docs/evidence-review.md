# US-21 Review Collected Evidence

Author is Codex. [GitHub issue #27](https://github.com/ethanmiku/CSC325_CAPSTONE/issues/27)

Open **CLUES** and select a collected entry to read its name, description, and
location if one was authored. **Back to clues** returns to the list and focuses
the entry that was being read. Long descriptions scroll within the detail view
while the back button stays visible.

`ui/evidence_journal/` adds the detail view to the same panel that US-20 uses.
It reads the existing `EvidenceState` records in discovery order. Each found
entry opens its own record, and the undiscovered slots remain placeholders.
The empty journal says **No clues discovered yet.** Resetting discovery while
the journal is open returns to that empty state.

## Manual check

1. Run `game/maps/evidence_demo/evidence_demo.tscn` with **F6**. Open **CLUES**
   and verify that the empty message appears.
2. Close the journal, choose **Evidence in front**, and press **!**. Choose
   **Second clue in front** and press **!** again.
3. Open **CLUES**. Select **Torn Note** and confirm its name, description, and
   Study location. Select **Back to clues**.
4. Select **Broken Watch** and confirm its name and its own description. Close
   the journal with the **CLUES** tab, then reopen it to see the list again.

The headless `evidence_collection_test.tscn` suite exercises review through mouse
and touch in both orientations. It also checks back navigation, long lists and
descriptions, and resetting a journal during review.

## New evidence reminders

Every newly collected clue is unread until its details are opened. Clues pulses gold while unread evidence remains, and unread entries have gold outlines. Opening or closing the list alone does not clear the reminder. Viewing one clue clears only that entry; duplicate discoveries do not restart it. Review state survives room changes within the playthrough and resets with a new case. This shared behavior applies beyond the first-clue tutorial.

Author: Codex, at John Rosario Castro's request.
