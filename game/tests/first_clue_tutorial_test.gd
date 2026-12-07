extends Node

func _ready() -> void:
	get_tree().create_timer(10.0).timeout.connect(func(): _fail("First-clue lesson timed out"))
	await get_tree().process_frame
	EvidenceState.reset()
	var study := preload("res://maps/first_clue_tutorial/first_clue_tutorial.tscn").instantiate()
	get_tree().current_scene = null
	get_tree().root.add_child(study)
	get_tree().current_scene = study
	var watch: EvidenceObject = study.get_node("Entities/Clue_broken_pocket_watch")
	var display: EvidenceDisplay = study.get_node("EvidenceDisplay")
	var journal := display.journal
	var interaction: InteractionButton = study.get_node("InteractionButton")
	var player: CharacterBody2D = study.get_node("Entities/Player")
	if not _check(study._clue_markers.pending_clues().size() == 2,
			"Both first-encounter clues have tutorial circles"):
		return

	if not _check(not journal.visible and not display.interactor.investigate(),
			"Clues starts hidden and the watch is out of reach"):
		return
	# Use the production watch's authored interaction point.
	player.global_position = watch.global_position + Vector2(16, 3)
	player.face("left")
	for frame in range(3):
		await get_tree().physics_frame
	if not _check(interaction.visible and player.get_interact_target(true) == watch,
			"The production watch is selected by the shared Interact control"):
		return
	interaction.get_node("Button").pressed.emit()
	if not _check(study._clue_markers.pending_clues().size() == 1
			and not study._clue_markers.pending_clues().has(watch),
			"Collecting the watch hides only its circle"):
		return
	if not _check(display.clue_notice.visible and EvidenceState.is_discovered(watch.evidence.evidence_id),
			"Interact must collect the watch using the normal evidence system"):
		return
	if not _check(journal.visible and study._step == study.Step.OPEN_JOURNAL,
			"Collecting the clue should reveal Clues and prompt the player to review"):
		return

	var highlight: Panel = journal.tab_button.get_node_or_null("NewEvidenceHighlight")
	if not _check(highlight != null and highlight.is_visible_in_tree()
			and highlight.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"The highlight must guide the player without blocking the Clues button"):
		return
	journal.tab_button.pressed.emit()
	await get_tree().create_timer(0.45).timeout
	if not _check(is_instance_valid(highlight) and highlight.visible, "The shared unread highlight stays until clue details are viewed"):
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
	study.free()
	study = load("res://maps/first_clue_tutorial/first_clue_tutorial.tscn").instantiate()
	get_tree().root.add_child(study)
	get_tree().current_scene = study
	if not _check(study._clue_markers.pending_clues().size() == 1
			and study._clue_markers.pending_clues()[0].evidence.evidence_id == &"blackwood_bloodstained_letter_opener",
			"Revisiting preserves first-time circle visibility without restoring the collected watch"):
		return
	print("PASS: discover, collect, review, acknowledge, and first-time clue circles")
	GameAudio.end_investigation()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()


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
