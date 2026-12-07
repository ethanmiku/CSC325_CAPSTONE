extends RefCounted
## Disclosures follow narrative-content.md; questioning never supplies a confession.

const TORN_LETTER_ID := &"blackwood_torn_letter"
const LEDGER_ID := &"blackwood_financial_ledger"


static func greeting_for_day(day: int, letter_discovered: bool, ledger_discovered: bool) -> String:
	if day <= 1:
		return "I'm Eve Appleton. I used to keep house here; now I'm a merchant. Poor Clara... Please, let me know how I can help."
	if day >= 3:
		if ledger_discovered:
			return "Yes, Lazarus was my son. That ledger records a payment, not what losing him meant to me. Please understand how difficult this is."
		return "You still have questions. I understand, but returning to this house has been harder than I expected."
	if letter_discovered:
		return "Lazarus... I haven't heard that name in a long time. Please, I'd rather not speak about that winter."
	return "I know you're trying to understand what happened. This house holds painful memories. Please be gentle with Clara."
