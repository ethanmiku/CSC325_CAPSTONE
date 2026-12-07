extends Node

const LINES = preload("res://entities/suspect_greetings.gd")
const HALL = preload("res://maps/main_hall/main_hall.tscn")
const LIBRARY = preload("res://maps/library_study/library_study.tscn")
const LEDGER := &"blackwood_financial_ledger"
var failures := 0


func _ready() -> void:
	await get_tree().process_frame
	for day in [1, 2, 3]:
		for has_letter in [false, true]:
			for has_ledger in [false, true]:
				for line in [LINES.benedict(day, has_letter, has_ledger), LINES.victor(day, has_letter, has_ledger)]:
					check(line.contains("Lazarus") == ((day == 2 and has_letter) or (day == 3 and has_ledger)), "Lazarus's name is evidence gated")
					check(line.contains("Appleton") == (day == 3 and has_ledger), "The full name requires the Day 3 ledger")
	check(LINES.benedict(2, true, false).contains("growl"), "Benedict recalls the growl")
	check(LINES.victor(2, true, false).contains("friends as children"), "Victor remembers his childhood friend")

	for day in [1, 2, 3]:
		if day > 1:
			for clue in CaseProgression.CLUES:
				if clue.available_from_day < day:
					EvidenceState.discover(clue)
			check(DayProgression.state.end_day(day - 1), "Previous day's evidence unlocks progression")
		if day == 2:
			discover(LINES.TORN_LETTER_ID)
		if day == 3:
			discover(&"blackwood_brass_key")
			discover(LEDGER)
			check(EvidenceState.is_discovered(LEDGER), "The ledger was discovered with its prerequisites")
		var letter := EvidenceState.is_discovered(LINES.TORN_LETTER_ID)
		var ledger := EvidenceState.is_discovered(LEDGER)
		await visit(LIBRARY, "Benedict", "Benedict Saintclair", LINES.BENEDICT_ID, LINES.benedict(day, letter, ledger), true)
		await visit(HALL, "Victor", "Victor Cain", LINES.VICTOR_ID, LINES.victor(day, letter, ledger), false)
	print("Benedict and Victor: %d failures" % failures)
	get_tree().quit(1 if failures else 0)


func visit(scene: PackedScene, node_name: String, speaker: String, id: String, greeting: String, keyboard: bool) -> void:
	var room := scene.instantiate() as Room
	var entrance := "from_main_hall" if scene == LIBRARY else "start"
	room.default_spawn = entrance
	add_child(room)
	var suspect := room.get_node_or_null("Entities/" + node_name) as StaticBody2D
	check(suspect != null, "%s is in the expected room" % speaker)
	if suspect != null:
		var player = room.get_node("Entities/Player")
		var spawn: Marker2D = room.get_node("SpawnPoints/" + entrance)
		check(player.position.is_equal_approx(spawn.position), "%s visit starts at the normal entrance" % speaker)
		var route: Array[Vector2]
		if scene == LIBRARY:
			route = [Vector2(328, 105), Vector2(168, 105), Vector2(168, 101)]
		else:
			route = [Vector2(64, 207), Vector2(64, 96)]
		check(await walk_to(player, route), "%s can be reached by walking from the entrance" % speaker)
		player.face("up")
		for frame in range(3):
			await get_tree().physics_frame
		check(suspect.get_meta("npc_id") == id, "%s has the existing backend ID" % speaker)
		var feet: CollisionShape2D = suspect.get_node("CollisionShape2D")
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = feet.shape
		query.transform = feet.global_transform
		query.exclude = [suspect.get_rid()]
		check(suspect.get_world_2d().direct_space_state.intersect_shape(query).is_empty(), "%s stands clear of furniture" % speaker)
		var button = room.get_node("InteractionButton/Button")
		check(button.is_visible_in_tree() and not button.disabled, "%s can be approached from the south" % speaker)
		if keyboard:
			for pressed in [true, false]:
				var event := InputEventKey.new()
				event.keycode = KEY_ENTER
				event.pressed = pressed
				get_viewport().push_input(event, true)
				await get_tree().process_frame
		else:
			button.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		var dialogue := room.get_node_or_null("Interactor/DialogueBox") as DialogueBox
		check(dialogue != null and dialogue.is_open(), "%s can be interviewed" % speaker)
		if dialogue != null:
			check(dialogue._speaker.text == speaker and " ".join(dialogue._pages) == greeting, "%s shows the expected opening line" % speaker)
			dialogue.close()
			check(player._controls_enabled, "Closing the greeting restores movement")
	room.queue_free()
	await room.tree_exited


# Follow the same cardinal inputs as a player, with a timeout for blocked paths.
func walk_to(player: CharacterBody2D, waypoints: Array[Vector2]) -> bool:
	for point in waypoints:
		for axis in range(2):
			var remaining := point[axis] - player.position[axis]
			if absf(remaining) <= 1.5:
				continue
			var action: StringName
			if axis == 0:
				action = &"right" if remaining > 0 else &"left"
			else:
				action = &"down" if remaining > 0 else &"up"
			Input.action_press(action)
			for frame in range(240):
				await get_tree().physics_frame
				if absf(point[axis] - player.position[axis]) <= 1.5:
					break
			Input.action_release(action)
			if absf(point[axis] - player.position[axis]) > 1.5:
				push_error("Blocked walking %s toward %s at %s" % [action, point, player.position])
				return false
	return true


func discover(id: StringName) -> void:
	for clue in CaseProgression.CLUES:
		if clue.evidence_id == id:
			EvidenceState.discover(clue)
			return


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
