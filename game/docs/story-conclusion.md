# Story conclusion and epilogue

Issue #76

- Contributor: Fred Zheng
- Implementation assistant: Codex

The standalone ending follows the canonical narrative documented by Issue #75 in `game/docs/narrative-content.md`, which arrives with PR #78. The ledger leads to Eve's confession and Clara's response. The following morning uses the snowy backyard preview and two copies of Eve's sprite to show what Arlen sees without explaining it. Fades carry the scene from the manor to the morning and then to the title and final question. The ending leaves the source of the growl, the existence of a creature, and both Eves' identities unresolved.

The scene uses existing pixel art and the opening's scripted dialogue mode, including its pagination, typewriter speed, and keyboard and touch controls. The confession lives in the standalone scene script. No suitable growl recording exists in the project. The final narration provides a temporary cue. Assign a suitable clip to the scene's `Growl` player when available. It plays alongside the cue on the existing `SFX` bus, which observes master volume, SFX volume, and mute.

## Play and test

- Open `game/maps/story_conclusion/story_conclusion.tscn` in Godot and press **F6**. Press **Enter** or **Space**, or click or tap **Continue** or the dialogue panel. Advance past the growl cue to reach the title and final question.
- Run `godot --headless --path game res://tests/story_conclusion_test.tscn` from the repository root. The offline test checks story order, panel and keyboard advancement, the two Eves' staging, and the final fade and title.

## Final-day integration

Jeffrey owns the Day Progression epic. The progression flow should initiate the scene change to `res://maps/story_conclusion/story_conclusion.tscn` only after it confirms Day 3 authorization and discovery of both the brass key (`blackwood_brass_key`) and the financial ledger (`blackwood_financial_ledger`). The scene assumes those checks have already succeeded. Project startup, ordinary interviews, and room transitions have no route to the ending.

The scene emits `ending_finished` once the final card is fully visible. A future progression or menu controller can connect to that signal if it needs to record completion or offer a return path. The standalone scene holds on the final card for review.
