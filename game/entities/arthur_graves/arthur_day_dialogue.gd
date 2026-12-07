extends RefCounted
## Scheduled opening lines for use by Arthur's conversation controller.

const POCKET_WATCH_ID := &"blackwood_broken_pocket_watch"
const LEDGER_ID := &"blackwood_financial_ledger"


static func greeting_for_day(day: int, pocket_watch_discovered: bool, ledger_discovered: bool = false) -> String:
	if day <= 1:
		return "I was preparing dinner when I heard the noise. I'll keep an eye on the house while you make your first rounds."
	if day >= 3:
		if ledger_discovered:
			return "I remember what Mr. Blackwood did to the boy. I should have spoken up long before that ledger came to light."
		return "I have spent years keeping this house in order. Keeping its secrets was another matter."
	if pocket_watch_discovered:
		return "I heard you found Mr. Blackwood's broken pocket watch. Keep it safe. Things have a way of disappearing in this house."
	return "Have you had a chance to search the study? Let me know if you find anything."
