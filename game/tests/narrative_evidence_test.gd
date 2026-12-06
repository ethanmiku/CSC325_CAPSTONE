extends Node

const RESOURCE_DIR = "res://entities/evidence/blackwood_manor/"
# Expected player-facing copy approved in game/docs/narrative-content.md.
const CLUES = [
	[
		"broken_pocket_watch",
		"Broken Pocket Watch",
		"Edmund's pocket watch has a cracked glass face and damaged hands. The damage suggests that it may have been broken during a struggle.",
	],
	[
		"bloodstained_letter_opener",
		"Bloodstained Letter Opener",
		"An ornate letter opener stained with blood. It appears to belong to Edmund, although it is unclear whether it was used to commit the murder.",
	],
	[
		"medicine_vial",
		"Medicine Vial",
		"A small medicine vial containing traces of an unidentified substance. Its connection to Edmund's death remains uncertain.",
	],
	[
		"torn_fabric",
		"Torn Fabric",
		"A small piece of lavender fabric caught against a rough surface. Its color resembles the clothing worn by Clara.",
	],
	[
		"mysterious_footprints",
		"Mysterious Footprints",
		"An unusual trail of footprints leading toward the surrounding forest. The falling snow has partially obscured their shape, making their origin difficult to determine.",
	],
	[
		"torn_letter",
		"Torn Letter",
		"A fragment of an old handwritten letter reads:\n\n\"Mr. Blackwood,\n\nYears have passed, yet I still find myself remembering that dreadful winter. You assured us that remaining silent about Lazarus was for the benefit of everyone involved. I am beginning to question whether our silence protected anyone but yourself...\"\n\nThe remainder of the letter is missing.",
	],
	[
		"brass_key",
		"Brass Key",
		"An old brass key showing considerable signs of wear. Its design matches the lock of Edmund's study, suggesting that another person may have been able to enter and leave the room without forcing the door.",
	],
	[
		"financial_ledger",
		"Financial Ledger",
		"An old financial ledger contains a confidential compensation entry dating back approximately ten years.\n\nSubject: Lazarus Appleton\n\nRecipient: Eve Appleton — Mother\n\nPurpose: Private compensation following disappearance.\n\nThe entry indicates that the matter was to remain confidential.",
	],
]

var _failures := 0


func _ready() -> void:
	var ids: Dictionary = {}
	var ledger: EvidenceData
	for entry in CLUES:
		var slug: String = entry[0]
		var clue := load(RESOURCE_DIR + slug + ".tres") as EvidenceData
		_check(clue != null, "%s loads as EvidenceData" % slug)
		if clue == null:
			continue

		_check(clue.is_valid(), "%s has valid evidence data" % slug)
		_check(clue.evidence_id == StringName("blackwood_" + slug), "%s has its assigned ID" % slug)
		_check(not ids.has(clue.evidence_id), "%s has a unique ID" % slug)
		ids[clue.evidence_id] = true
		_check(clue.evidence_name == entry[1], "%s preserves the approved title" % slug)
		_check(clue.description == entry[2], "%s preserves the approved description" % slug)
		_check(not clue.location.is_empty(), "%s has an authored room location" % slug)

		var references_lazarus := clue.description.containsn("Lazarus")
		var names_lazarus := clue.description.containsn("Lazarus Appleton")
		var identifies_mother := clue.description.contains("Recipient: Eve Appleton — Mother")
		var is_ledger := slug == "financial_ledger"
		if is_ledger:
			ledger = clue
		else:
			_check(clue.prerequisite_evidence_ids.is_empty(), "%s has no prerequisite clue" % slug)
		_check(references_lazarus == (slug == "torn_letter" or is_ledger),
			"%s follows the Lazarus reference boundary" % slug)
		_check(names_lazarus == is_ledger, "%s follows the full-name boundary" % slug)
		_check(identifies_mother == is_ledger, "%s follows the relationship boundary" % slug)

	_check(ids.size() == 8, "Exactly eight distinct clues loaded")
	if ledger != null:
		var other_ids := ids.keys()
		other_ids.erase(ledger.evidence_id)
		other_ids.sort()
		var prerequisites := ledger.prerequisite_evidence_ids.duplicate()
		prerequisites.sort()
		_check(prerequisites == other_ids, "The ledger requires each of the other seven clue IDs")
	print("RESULT clues=%d failures=%d" % [ids.size(), _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
