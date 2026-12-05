# First clue tutorial

US-11 and US-12 are consecutive steps in the Grand Study. The Broken Pocket Watch is an existing Day 1 clue. Its temporary placement on the rug beside the desk chair is specific to this lesson and can be moved once the case's final clue placement is set.

A gold arrow follows Arlen and points to the watch, which is marked by a pulsing ring. The arrow gives way to the Interact prompt once the watch is in reach. The regular Interact button inspects it, and the existing evidence system records it in Clues. The journal then prompts the player to open the watch entry, explains how the damage can support the investigation, and asks the player to acknowledge the explanation. After that, the journal closes and ordinary exploration resumes. Revisiting the watch cannot add it twice or repeat the lesson.

## Story handoff

After the murder reveal, route the first investigation to `res://maps/first_clue_tutorial/first_clue_tutorial.tscn` at the study's `start` spawn. This scene inherits the Grand Study and leaves its normal exits available. The current startup and story branches are independent of this handoff.

## Manual check

1. Run the first-clue tutorial scene with **F6**. Clues should be hidden while you follow the arrow.
2. Walk toward the watch and press **!** when it appears. Close the evidence description.
3. The gold outline around **Clues** should pulse until you open it. Open **Clues**, select **Broken Pocket Watch**, and press **Continue investigating**.
4. Check that the journal closes and you can move again. Reinspect the watch to verify that the journal still contains one copy and the guide stays closed.

Authors — rosaj21 (project work), Codex (AI-assisted tutorial implementation).
