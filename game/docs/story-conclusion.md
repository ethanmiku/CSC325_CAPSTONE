# Story conclusion and epilogue

Issue #76

- Contributor: Fred Zheng
- Implementation assistant: Codex

The standalone ending follows the canonical narrative documented by Issue #75 in `game/docs/narrative-content.md`, which arrives with PR #78. The ledger leads to Eve's confession and Clara's response. The following morning uses the snowy backyard preview and two copies of Eve's sprite to show what Arlen sees without explaining it. Fades carry the scene from the manor to the morning and then to the title and final question. The ending leaves the source of the growl, the existence of a creature, and both Eves' identities unresolved.

The scene uses existing pixel art and the opening's scripted dialogue mode, including its pagination, typewriter speed, and keyboard and touch controls. The confession lives in the standalone scene script. No suitable growl recording exists in the project. The final narration provides a temporary cue. Assign a suitable clip to the scene's `Growl` player when available. It plays alongside the cue on the existing `SFX` bus, which observes master volume, SFX volume, and mute.

## Play and test

- Open `game/maps/story_conclusion/story_conclusion.tscn` in Godot and press **F6**. Press **Enter** or **Space**, or click or tap **▼** or the dialogue panel. Advance past the growl cue to reach the title and final question.
- Run `godot --headless --path game res://tests/story_conclusion_test.tscn` from the repository root. The offline test checks story order, panel and keyboard advancement, the two Eves' staging, and the final fade and title.

## Final-day integration

On Day 3, collect the Brass Key and the Financial Ledger. The ledger requires
the other seven clues. Close any open menu or clue panel and let the ledger
notice finish. The game then fades into the ending once. A Day 3 save with
both clues can also enter the ending after the recap notices finish.

The existing room transition handles the fade. Case progression checks the
day and discoveries, and the story event presenter waits until the player
regains control and the notice queue is empty.

Integration author: Codex, at John Rosario Castro's request.

The scene emits `ending_finished` once the final card is fully visible. A future progression or menu controller can connect to that signal if it needs to record completion or offer a return path. The standalone scene holds on the final card for review.
