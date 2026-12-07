# US-27: Update NPC Behavior Between Days

Authors: Jeffrey Jean and OpenAI Codex.

Arthur's opening greeting changes after Day 1. On later days he acknowledges
Edmund's broken pocket watch when the investigation has recorded the discovery.
The NPC integration owns placement, interaction input, and dialogue presentation.
The greeting rules can be exercised before Arthur is placed in a room.

When Arthur's conversation opens, evaluate the greeting using the existing state:

```gdscript
const ArthurDayDialogue = preload("res://entities/arthur_graves/arthur_day_dialogue.gd")

# Inside Arthur's existing conversation-open handler:
var greeting := ArthurDayDialogue.greeting_for_day(
	CaseProgression.current_day(),
	EvidenceState.is_discovered(ArthurDayDialogue.POCKET_WATCH_ID)
)
```

Run `res://tests/arthur_day_dialogue_test.tscn` for the dialogue rules. Once the
NPC integration calls them, talk to Arthur on Day 1 and again after finding
the watch and sleeping. His later greeting should acknowledge the discovery.
