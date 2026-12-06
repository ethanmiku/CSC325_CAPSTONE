extends Node

func _ready() -> void:
	await get_tree().process_frame
	EvidenceState.reset()
	DayProgressionGuide.begin()
	if not _check(not DayProgressionGuide.completed and DayProgressionGuide._message.text.contains("3 required"), "Guide reads the three Day 1 requirements"):
		return
	for clue in CaseProgression.CLUES:
		if clue.available_from_day != 1:
			continue
		EvidenceState.discover(clue)
		if clue != CaseProgression.CLUES[2] and not _check(CaseProgression.current_day() == 1, "A partial discovery does not advance the day"):
			return
	if not _check(CaseProgression.current_day() == 2 and DayProgressionGuide.completed and DayProgressionGuide._message.text.contains("Day 2 has begun"), "The guide explains the actual automatic day change"):
		return
	var message: String = DayProgressionGuide._message.text
	DayProgressionGuide._on_day_changed(3)
	if not _check(DayProgressionGuide._message.text == message, "The introduction completes only once"):
		return
	EvidenceState.reset()
	if not _check(not DayProgressionGuide.completed and not DayProgressionGuide._active, "A new case clears guide progress"):
		return
	print("PASS: automatic day progression guidance, one-time completion, and reset")
	get_tree().quit()

func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		get_tree().quit(1)
	return condition
