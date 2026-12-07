extends RefCounted
## Clara's opening lines follow the investigation and what the player has found.

const TORN_LETTER_ID := &"blackwood_torn_letter"


static func greeting_for_day(day: int, letter_discovered: bool, ledger_discovered: bool) -> String:
	if day <= 1:
		return "I was reading in the library when I heard hurried footsteps. I still can't believe Father's gone."
	if day == 2:
		if letter_discovered:
			return "Lazarus... I remember a boy who lived here. I was too young to understand why he disappeared."
		return "I came back here to think. The manor felt different when I was a child."
	if ledger_discovered:
		return "I loved my father. That doesn't make what he did to that boy any easier to read."
	return "I keep thinking about Father. I want to know what happened, even if I won't like the answer."
