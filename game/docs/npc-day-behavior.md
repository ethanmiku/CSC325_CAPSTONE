# US-27: Update NPC Behavior Between Days

Authors: Jeffrey Jean and OpenAI Codex.

Arthur's opening greeting changes each day. On Day 2 he acknowledges
Edmund's broken pocket watch when the investigation has recorded the discovery.
Start a game with F5. Reach the snowy backyard through the kitchen or dining
room, face Arthur, then press Enter or select the interaction button. After
collecting the required Day 1 clues and sleeping in the guest room, find
Arthur in the kitchen to hear him acknowledge the watch. The greeting reads the current day and
evidence from the same state used by sleep and the journal. Freeform questions
require a linked account and an API key.

Arthur starts in the snowy backyard and spends Day 2 in the kitchen where he says
he heard the noise. His Day 3 location is the Grand Study, which ties into his
testimony about its lock. Clara Blackwood starts in her upstairs
bedroom, moves to the library study on Day 2, and returns to her bedroom on Day 3.
Both have an opening line for each day. Clara only mentions Lazarus by name
after the torn letter is found. Both reserve their remarks about the father's
actions for Day 3 after the ledger is found.

Run `res://tests/arthur_day_dialogue_test.tscn` for the dialogue rules and manor
interactions. In normal play, the watch is required to reach Day 2.

## Freeform interview knowledge

OpenAI Codex connected investigation progress to the shared dialogue service.
Every question sends the current day and discovered evidence IDs to Django.
The next question reflects any newly collected clue or day change. The same
request works for Arthur, Clara, Eve, Benedict, and Victor. Django selects which
of each suspect's existing story facts Claude can discuss, using the day and
clue requirements in the [dialogue API contract](../../backend/docs/dialogue-api.md).

Deploy the updated backend before releasing this Godot client. After loading a
save, interviews use the restored evidence and a fresh dialogue session. See
[NPC memory after loading](save-game.md#npc-memory-after-loading) for what players
lose across Continue.
