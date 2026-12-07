# US-27: Update NPC Behavior Between Days

Authors: Jeffrey Jean and OpenAI Codex.

Arthur's opening greeting changes after Day 1. On later days he acknowledges
Edmund's broken pocket watch when the investigation has recorded the discovery.
The existing dialogue test room demonstrates both greetings. NPC placement and
production-room conversations remain part of the team's manor integration.

To playtest, run `res://maps/dialogue_test/dialogue_test.tscn` with F6. Face Arthur
and press Enter. Close the dialogue, then press **N** to record the required
Day 1 clues and run the real day transition. Talk to Arthur again to hear him
mention the watch. His greeting works offline. Freeform questions still
require a linked account and an API key.

When Arthur's conversation opens, evaluate the greeting using the existing state:

```gdscript
const ArthurDayDialogue = preload("res://entities/arthur_graves/arthur_day_dialogue.gd")

# Inside Arthur's existing conversation-open handler:
var greeting := ArthurDayDialogue.greeting_for_day(
	CaseProgression.current_day(),
	EvidenceState.is_discovered(ArthurDayDialogue.POCKET_WATCH_ID)
)
```

Run `res://tests/arthur_day_dialogue_test.tscn` for the dialogue rules and the
Day 1 to Day 2 conversation playtest.
