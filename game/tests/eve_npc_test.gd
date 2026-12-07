extends Node

const LINES = preload("res://entities/eve_appleton/eve_day_dialogue.gd")
const DINING = preload("res://maps/dining_room/dining_room.tscn")
var checks := 0
var failures := 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func _ready() -> void:
	await get_tree().process_frame
	get_tree().create_timer(45.0).timeout.connect(func() -> void:
		push_error("Eve test timed out")
		get_tree().quit(1)
	)
	TutorialProgress.storage_path = "user://eve_test_tutorial.cfg"
	await enter_from_main_scene()
	for day in [1, 2, 3]:
		for letter in [false, true]:
			for ledger in [false, true]:
				var line := LINES.greeting_for_day(day, letter, ledger)
				check(line.contains("my son") == (day == 3 and ledger), "Relationship is ledger/day gated")
				check(line.contains("Lazarus") == ((day == 2 and letter) or (day == 3 and ledger)), "Name is evidence/day gated")
	var room := get_tree().current_scene
	var eve := room.get_node("Entities/Eve") as StaticBody2D
	var player = room.get_node("Entities/Player")
	check(eve.get_meta("npc_id") == "eve_appleton", "Existing backend ID")
	check(eve.get_node("Sprite2D").texture.resource_path.ends_with("eve_idle.png"), "Existing Eve sprite")
	room._place_eve()
	check(room.get_node("Entities").find_children("Eve*", "StaticBody2D", false, false).size() == 1, "Placement is idempotent")
	await get_tree().physics_frame
	var shape := PhysicsShapeQueryParameters2D.new()
	shape.shape = eve.get_node("CollisionShape2D").shape
	shape.transform = eve.get_node("CollisionShape2D").global_transform
	shape.exclude = [eve.get_rid()]
	check(eve.get_world_2d().direct_space_state.intersect_shape(shape).is_empty(), "Eve feet do not overlap furniture or doors")
	for day in [1, 2, 3]:
		check(CaseProgression.current_day() == day, "Uses shared day state")
		await interview(room, player, false)
		if day >= 2:
			for clue in CaseProgression.CLUES:
				if clue.evidence_id == LINES.TORN_LETTER_ID or (day == 3 and clue.available_from_day == 3):
					EvidenceState.discover(clue)
			check(EvidenceState.is_discovered(LINES.TORN_LETTER_ID), "Letter collected before reaction test")
			if day == 3:
				check(EvidenceState.is_discovered(LINES.LEDGER_ID), "Ledger collected with all seven prerequisites")
			await interview(room, player, true)
		if day < 3:
			for clue in CaseProgression.CLUES:
				if clue.available_from_day <= day:
					EvidenceState.discover(clue)
			check(DayProgression.state.end_day(day), "Advance through existing requirements")
			check(is_instance_valid(eve) and room.get_node("Entities/Eve") == eve, "Day transition keeps exactly the same Eve")
	room.queue_free()
	await room.tree_exited
	var hall: Node = load("res://maps/main_hall/main_hall.tscn").instantiate()
	add_child(hall)
	check(not hall.has_node("Entities/Eve"), "No Eve in main hall")
	hall.queue_free()
	await hall.tree_exited
	room = DINING.instantiate()
	add_child(room)
	check(room.has_node("Entities/Eve"), "Returning to dining room restores Eve")
	room.queue_free()
	await room.tree_exited
	GameAudio.end_investigation()
	# Let the audio thread release door/day playback before headless shutdown.
	await get_tree().create_timer(0.25).timeout
	print("Eve NPC: %d checks, %d failures" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)

func interview(room: Node, player: CharacterBody2D, signed_in: bool) -> void:
	GameAuth._token = "eve-test-token" if signed_in else ""
	GameAuth._token_expires_ms = Time.get_ticks_msec() + 60_000
	var eve: StaticBody2D = room.get_node("Entities/Eve")
	player.position = eve.position + Vector2(0, 16)
	player.face("up")
	for frame in range(3):
		await get_tree().physics_frame
	check(player.test_move(player.global_transform, Vector2(0, -16)), "Eve blocks walking through her")
	var button: Button = room.get_node("InteractionButton/Button")
	check(button.is_visible_in_tree() and not button.disabled, "Eve can be approached with interaction prompt")
	if signed_in:
		button.pressed.emit()
	else:
		for pressed in [true, false]:
			var event := InputEventKey.new()
			event.keycode = KEY_ENTER
			event.pressed = pressed
			get_viewport().push_input(event, true)
			await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var interactor = room.get_node("Interactor")
	var dialogue = interactor.get_node_or_null("DialogueBox")
	check(dialogue != null and dialogue.is_open(), "Dialogue opens")
	if dialogue == null:
		return
	var expected := LINES.greeting_for_day(CaseProgression.current_day(), EvidenceState.is_discovered(LINES.TORN_LETTER_ID), EvidenceState.is_discovered(LINES.LEDGER_ID))
	check(" ".join(dialogue._pages) == expected, "Live day and evidence select correct greeting")
	if OS.get_cmdline_user_args().has("--capture-eve") and DisplayServer.get_name() != "headless":
		dialogue._finish_page()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("eve-day-%d-%s.png" % [CaseProgression.current_day(), str(signed_in)]))
	check(dialogue._pages.size() == 1, "Greeting is not fragmented")
	check(dialogue._speaker.text == "Eve Appleton", "Correct speaker")
	check(not dialogue._question_row.visible, "Question input hidden during greeting")
	check(not player._controls_enabled and not interactor.try_open_display(), "Dialogue locks movement and journal")
	for page in range(8):
		if not dialogue.is_open() or dialogue._question_row.visible:
			break
		dialogue.advance()
	if signed_in:
		check(dialogue._question_row.visible and interactor._active_npc_id == "eve_appleton", "Interview routes to Eve after greeting")
		await get_tree().process_frame
		check(dialogue._body.get_global_rect().end.y <= dialogue._question_row.get_global_rect().position.y, "Reply does not overlap question input")
		# Exercise the shared unavailable-account error path without an API request.
		GameAuth._token = ""
		await interactor._ask_npc("What happened?")
		check(dialogue.is_open(), "Backend error keeps conversation dismissible")
		dialogue.close()
	check(player._controls_enabled and not interactor.is_display_open, "Dismiss restores controls for repeat interactions")
	if OS.get_cmdline_user_args().has("--capture-eve") and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("eve-placement.png"))


# Exercise the configured F5 entry, real New Game action, intro and manor door.
# Only authentication is stubbed; no account or Claude request is made.
func enter_from_main_scene() -> void:
	get_tree().current_scene = null
	GameAuth._token = "eve-test-token"
	GameAuth._token_expires_ms = Time.get_ticks_msec() + 60_000
	get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await get_tree().scene_changed
	var menu := get_tree().current_scene
	check(not menu.get_node("%NewGame").disabled, "F5 menu enables New Game with test authentication")
	menu.get_node("%NewGame").pressed.emit()
	await RoomTransition.transition_finished
	var intro := get_tree().current_scene
	check(intro.scene_file_path == "res://maps/story_intro/story_intro.tscn", "New Game enters real story intro")
	var dialogue: DialogueBox = intro.get_node("DialogueBox")
	while is_instance_valid(intro) and not RoomTransition.is_busy():
		if dialogue._continue.is_visible_in_tree():
			dialogue.advance()
		await get_tree().process_frame
	await RoomTransition.transition_finished
	var hall := get_tree().current_scene
	check(hall.scene_file_path == "res://maps/main_hall/main_hall.tscn", "Intro enters F5 manor")
	var player = hall.get_node("Entities/Player")
	player.position = Vector2(290, 80)
	Input.action_press("right")
	await RoomTransition.transition_finished
	Input.action_release("right")
	check(get_tree().current_scene.scene_file_path == "res://maps/dining_room/dining_room.tscn", "Walking through east hall door reaches Eve's room")
	GameAuth._token = ""
