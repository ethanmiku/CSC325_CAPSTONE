# US-22 Maintain Evidence Between Areas

Author is Codex. [GitHub issue #28](https://github.com/ethanmiku/CSC325_CAPSTONE/issues/28)

The `EvidenceState` AutoLoad holds discovered clues for the active playthrough
in discovery order. A door replaces the current room scene. The next room
creates a fresh journal, which reads the same session records and subscribes to
new discoveries. An explicit evidence reset starts an empty collection.

The regression test uses two temporary clues in the production Main Hall and
Upstairs Hallway. It investigates them using the normal **!** button and walks
through the existing stairs in both directions.

1. Collect the Visitor Pass in the Main Hall and walk upstairs. The journal in
   the new room still shows the pass after the original object is freed.
2. Collect the Misplaced Key upstairs. Reopen the journal and verify both
   clues are displayed in discovery order with their original session data.
3. Walk back downstairs. The new Main Hall journal still shows both clues.

## Run the check

In Godot, open `game/tests/evidence_retention_test.tscn` and press **F6**. The
test performs the route automatically and prints the result in Output.

From the repository root, use Godot 4.7.2 to run the same check headlessly.

```sh
godot --headless --path game --import
godot --headless --path game res://tests/evidence_retention_test.tscn
```

CI picks up the test through the existing `*_test.tscn` convention.
