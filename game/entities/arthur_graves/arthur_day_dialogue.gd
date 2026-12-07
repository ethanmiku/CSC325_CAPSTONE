extends RefCounted
## Scheduled opening lines for use by Arthur's conversation controller.

const POCKET_WATCH_ID := &"blackwood_broken_pocket_watch"


static func greeting_for_day(day: int, pocket_watch_discovered: bool) -> String:
	if day <= 1:
		return "I'll keep an eye on the house while you make your first rounds."
	if pocket_watch_discovered:
		return "I heard you found Mr. Blackwood's broken pocket watch. Keep it with the other evidence."
	return "Have you had a chance to search the study? Let me know if you find anything."
