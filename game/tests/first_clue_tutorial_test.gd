extends Node

func _ready() -> void:
	get_tree().create_timer(10.0).timeout.connect(func(): _fail("First-clue lesson timed out"))
	await get_tree().process_frame
	EvidenceState.reset()
	var study := preload("res://maps/first_clue_tutorial/first_clue_tutorial.tscn").instantiate()
	get_tree().current_scene = null
	get_tree().root.add_child(study)
	get_tree().current_scene = study
	var watch: EvidenceObject = study.get_node("PracticeWatch")
	var display: EvidenceDisplay = study.get_node("EvidenceDisplay")
	var journal := display.journal
	var interaction: InteractionButton = study.get_node("InteractionButton")
	var player: CharacterBody2D = study.get_node("Entities/Player")

	if not _check(not journal.visible and not display.interactor.investigate(),
			"Clues starts hidden and the watch is out of reach"):
		return
	# Walk around the east side of the desk before approaching the watch.
	await _walk("right", 52)
	await _walk("up", 89)
	Input.action_press("left")
	for frame in range(25):
		await get_tree().physics_frame
		if interaction.visible:
			break
	Input.action_release("left")
	if not _check(interaction.visible and player.get_interact_target() == watch,
			"Walking to the highlighted watch should reveal the normal Interact button"):
		return
	player.global_position = watch.global_position + Vector2(15, 8)
	player.face("left")
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not _check(interaction.visible and player.get_interact_target(true) == watch,
			"The watch should remain interactable from a slightly offset side approach"):
		return
	interaction.get_node("Button").pressed.emit()
	if not _check(display.modal.visible and EvidenceState.is_discovered(watch.evidence.evidence_id),
			"Interact must collect the watch using the normal evidence system"):
		return
	display.close_button.pressed.emit()
	if not _check(journal.visible and study._step == study.Step.OPEN_JOURNAL,
			"Closing the inspection should reveal Clues and prompt the player to review"):
		return

	var highlight: Panel = journal.tab_button.get_node_or_null("CluesHighlight")
	if not _check(highlight != null and highlight.is_visible_in_tree()
			and highlight.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"The highlight must guide the player without blocking the Clues button"):
		return
	journal.tab_button.pressed.emit()
	await get_tree().create_timer(0.45).timeout
	if not _check(not is_instance_valid(highlight), "The highlight must fade after opening Clues"):
		return
	var entry: Button = journal.found_entries.get_child(0)
	if not _check(journal.panel.visible and entry.text == watch.evidence.evidence_name
			and study._journal_hints[0].is_visible_in_tree() and study._journal_hints[1].is_visible_in_tree()
			and not study._continue.visible, "The journal must show both list callouts before offering completion"):
		return
	entry.pressed.emit()
	if not _check(journal.detail.visible and study._detail_hint.is_visible_in_tree() and study._continue.is_visible_in_tree(),
			"Viewing the watch must show the acknowledgment"):
		return
	study._continue.pressed.emit()
	if not _check(study._step == study.Step.COMPLETE and not journal.panel.visible and journal.visible,
			"Acknowledging the detail should complete the lesson and return to exploration"):
		return

	interaction.get_node("Button").pressed.emit()
	if not _check(EvidenceState.discovered_count() == 1 and study._step == study.Step.COMPLETE,
			"Inspecting the watch again must not duplicate it or restart the tutorial"):
		return
	display.close_button.pressed.emit()
	if not _check(not study._connect_button.visible, "Connecting requires the second clue"):
		return
	var opener: EvidenceObject = study.get_node("PracticeOpener")
	if not _check(study._next_clue() == opener, "Watch-first practice must guide players to the opener next"):
		return
	player.global_position = opener.global_position + Vector2(-19, 3)
	player.face("right")
	await get_tree().physics_frame
	await get_tree().physics_frame
	interaction.get_node("Button").pressed.emit()
	if not _check(EvidenceState.is_discovered(opener.evidence.evidence_id),
			"The letter opener must be collected through Interact"):
		return
	display.close_button.pressed.emit()
	if not _check(study._clues_highlight != null and study._clues_highlight.is_visible_in_tree()
			and not study._connect_button.visible, "The second clue must bring back the review cue"):
		return
	journal.tab_button.pressed.emit()
	journal.tab_button.pressed.emit()
	if not _check(study._clues_highlight != null and not study._connect_button.visible,
			"Closing the list must keep the current review pending"):
		return
	journal.tab_button.pressed.emit()
	if not _check(not journal.found_entries.get_child(0).get_node("TutorialHighlight").visible
			and journal.found_entries.get_child(1).get_node("TutorialHighlight").is_visible_in_tree(),
			"Only the pending clue entry should be highlighted"):
		return
	journal.found_entries.get_child(1).pressed.emit()
	if not _check(study._continue.is_visible_in_tree(), "The second clue must offer the same review step"):
		return
	journal.tab_button.pressed.emit()
	if not _check(not journal.panel.visible and study._clues_highlight == null and study._connect_button.visible,
			"Closing Clues from the active detail must acknowledge the review"):
		return
	var vial := preload("res://entities/evidence/blackwood_manor/medicine_vial.tres") as EvidenceData
	EvidenceState.discover(vial)
	journal.tab_button.pressed.emit()
	study._connect_button.pressed.emit()
	var connections: VBoxContainer = study._connections
	if not _check(connections.visible and not journal.scroll.visible, "Clues must open the connection view"):
		return
	connections._first.select(1)
	connections._second.select(3)
	connections._second.item_selected.emit(3)
	connections._confirm.pressed.emit()
	if not _check(not connections._continue.visible and "Try pairing" in connections._feedback.text,
			"An incorrect pair should display a hint and permit retry"):
		return
	connections._first.select(2)
	connections._second.select(1)
	connections._second.item_selected.emit(1)
	connections._confirm.pressed.emit()
	if not _check(connections._continue.visible and "possible weapon" in connections._feedback.text,
			"The intended pair should work in either order and preserve uncertainty"):
		return
	connections._continue.pressed.emit()
	if not _check(study._connection_complete and not journal.panel.visible and not study._connect_button.visible,
			"Acknowledgment must end connection practice and return to exploration"):
		return
	study.free()
	EvidenceState.reset()
	if not await _check_opener_first():
		return
	print("PASS: find, review, and connect the practice clues in either discovery order")
	get_tree().quit()


func _check_opener_first() -> bool:
	var study := preload("res://maps/first_clue_tutorial/first_clue_tutorial.tscn").instantiate()
	get_tree().root.add_child(study)
	get_tree().current_scene = study
	var opener: EvidenceObject = study.get_node("PracticeOpener")
	var player: CharacterBody2D = study.get_node("Entities/Player")
	var display: EvidenceDisplay = study.get_node("EvidenceDisplay")
	var journal := display.journal
	player.global_position = opener.global_position + Vector2(-19, 3)
	player.face("right")
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not _check(study._guided_clue == opener and display.interactor.investigate(),
			"The nearby opener should be guided and inspectable before the watch"):
		return false
	display.close_button.pressed.emit()
	if not _check(journal.visible and study._clue_to_review == opener.evidence,
			"Collecting the opener first must reveal Clues and select it for review"):
		return false
	var watch: EvidenceObject = study.get_node("PracticeWatch")
	player.global_position = watch.global_position + Vector2(19, 3)
	player.face("left")
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not _check(study._guided_clue == watch and display.interactor.investigate(),
			"The uncollected watch must still be guided while the opener awaits review"):
		return false
	display.close_button.pressed.emit()
	journal.tab_button.pressed.emit()
	journal.found_entries.get_child(0).pressed.emit()
	if not _check(study._continue.is_visible_in_tree(), "The opener must satisfy the first-clue review"):
		return false
	study._continue.pressed.emit()
	if not _check(study._clue_to_review == watch.evidence and study._clues_highlight != null
			and not study._connect_button.visible, "An already collected watch must be queued for review"):
		return false
	journal.tab_button.pressed.emit()
	journal.found_entries.get_child(1).pressed.emit()
	study._continue.pressed.emit()
	return _check(study._connect_button.visible, "Reviewing both clues must unlock connections")


func _walk(action: StringName, frames: int) -> void:
	Input.action_press(action)
	for frame in range(frames):
		await get_tree().physics_frame
	Input.action_release(action)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_fail(message)
	return condition


func _fail(message: String) -> void:
	for action in ["right", "up", "left"]:
		Input.action_release(action)
	push_error(message)
	get_tree().quit(1)
