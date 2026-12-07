extends RefCounted

const BENEDICT_ID := "benedict_saintclair"
const VICTOR_ID := "victor_cain"
const TORN_LETTER_ID := &"blackwood_torn_letter"


static func benedict(day: int, has_letter: bool, has_ledger: bool) -> String:
	match day:
		1:
			return "I used to be a priest. I hunt now. I was alone when Edmund died, and I'd rather leave our history alone."
		2:
			if has_letter:
				return "Lazarus vanished ten years ago. I remember a growl outside that night. The old stories say something in the forest can borrow a face and voice. I can't say what I heard."
			return "The old stories say something in the forest can borrow a face and voice. I take those stories seriously."
		_:
			if has_ledger:
				return "Lazarus Appleton was sent out into that storm. I remember the growl, but I still don't know what made it. I wish we'd done more for him."
			return "I've thought about that night for years. There are things we may never know about what happened in the snow."


static func victor(day: int, has_letter: bool, has_ledger: bool) -> String:
	match day:
		1:
			return "The storm stranded me here. I was resting when it happened. I don't know much about this household."
		2:
			if has_letter:
				return "Lazarus? We were friends as children. I remember him, but I don't remember much about how he disappeared."
			return "I can't tell you much about the Blackwoods. I was only trying to get out of the storm."
		_:
			if has_ledger:
				return "Lazarus Appleton. I knew him as a boy. I didn't know what he'd been sent out to do that night. I'm sorry he never came home."
			return "I keep thinking about the people we leave behind. I wish I had more to tell you."
