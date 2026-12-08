# US-27: Update NPC Behavior Between Days

Authors: Jeffrey Jean and OpenAI Codex.

Arthur can acknowledge Edmund's broken pocket watch in his greeting and freeform
replies as soon as the player finds it on Day 1.
Start a game with F5. Reach the snowy backyard through the kitchen or dining
room, face Arthur, then press Enter or select the interaction button. After
finding the watch in the Grand Study, return to Arthur in the backyard to hear
him acknowledge it that day. The greeting reads the current day and evidence
from the same state used by sleep and the journal. Freeform questions require a
linked account and an API key.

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
The Torn Letter can unlock its disclosures as soon as it is found on Day 2,
and the Financial Ledger can unlock its disclosures as soon as it is found on
Day 3. OpenAI Codex aligned Arthur's watch acknowledgment with its Day 1 discovery.

Deploy the updated backend before releasing this Godot client. After loading a
save, interviews use the restored evidence and a fresh dialogue session. See
[NPC memory after loading](save-game.md#npc-memory-after-loading) for what players
lose across Continue.
