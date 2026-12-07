extends Node
## The three-day case, using the rooms and evidence resources shipped with the game.

const DAY_ONE := [
	["attached_bathroom", "medicine_vial", "clue_006_medicine_vial.png"],
	["grand_study", "bloodstained_letter_opener", "clue_002_letter_opener.png"],
	["grand_study", "broken_pocket_watch", "clue_001_watch.png"],
]
const FOOTPRINTS := ["snowy_backyard", "mysterious_footprints", "clue_004_footprints.png"]
const DAY_TWO := [
	FOOTPRINTS,
	["guest_room_b", "torn_letter", "clue_003_torn_letter.png"],
	["clara_bedroom", "torn_fabric", "clue_008_torn_fabric.png"],
]
const KEY := ["library_study", "brass_key", "clue_005_brass_key.png"]
const LEDGER := ["edmund_bedroom", "financial_ledger", "clue_007_ledger.png"]

var _checks := 0
var _failures := 0


func _ready() -> void:
	get_tree().current_scene = null
	await get_tree().process_frame
	EvidenceState.reset()
	var completed := await _play_case()
	EvidenceState.reset()
	GameAudio.end_investigation()
	await get_tree().create_timer(0.15).timeout
	print("Case evidence tests: %d checks, %d failures" % [_checks, _failures])
	get_tree().quit(0 if completed and _failures == 0 else 1)


func _play_case() -> bool:
	var dialogue_session_id: String = ClaudeDialogue._game_session_id
	_check(not dialogue_session_id.is_empty(), "The playthrough has a dialogue session")
	_check_day(1)
	await _check_locked(FOOTPRINTS)
	await _check_locked(DAY_TWO[1])
	await _check_locked(KEY)
	for index in DAY_ONE.size():
		if not await _collect(DAY_ONE[index]):
			return false
		_check_day(1)
	await _sleep_to_next_day()
	_check_day(2)
	_check(EvidenceState.discovered_count() == DAY_ONE.size(), "Day 2 retains all Day 1 discoveries")
	_check(ClaudeDialogue._game_session_id == dialogue_session_id, "Day 2 keeps the dialogue session used to load prior NPC exchanges")

	await _check_locked(KEY)
	for index in DAY_TWO.size():
		if not await _collect(DAY_TWO[index]):
			return false
		_check_day(2)
	await _sleep_to_next_day()
	_check_day(3)
	_check(ClaudeDialogue._game_session_id == dialogue_session_id, "Day 3 keeps the original dialogue session")

	await _check_locked(LEDGER)
	var collected_watch := await _approach(DAY_ONE[2])
	if collected_watch == null:
		return false
	_check(not collected_watch.is_visible_in_tree() and collected_watch.collision_layer == 0
			and EvidenceState.is_discovered(collected_watch.evidence.evidence_id),
			"The watch stays gone when the player returns to the study")
	_check(EvidenceState.discovered_count() == 6, "Six clues are collected before the key")
	if not await _collect(KEY) or not await _collect(LEDGER):
		return false
	_check_day(3)
	_check(EvidenceState.discovered_count() == 8, "All eight case clues are collected")
	var room := get_tree().current_scene
	var display: EvidenceDisplay = room.get_node("EvidenceDisplay")
	display.journal.tab_button.pressed.emit()
	_check(display.journal.panel.is_visible_in_tree() and display.journal.tab_button.text == "CLUES  8 / 8",
		"The production journal shows the complete collection")
	display.journal.tab_button.pressed.emit()

	var inspected_footprints := await _approach(FOOTPRINTS)
	if inspected_footprints == null:
		return false
	_check(not inspected_footprints.can_investigate() and inspected_footprints.collision_layer == 0,
		"The footprints remain uninspectable when the player returns to the backyard")
	var trail := get_tree().current_scene.get_node("Rugs/FootprintTrail") as Node2D
	EvidenceState.reset()
	_check_day(3)
	_check(trail.is_visible_in_tree(), "Clearing evidence does not rewind the investigation day")
	await _check_locked(LEDGER)
	_check(EvidenceState.discovered_count() == 0, "A reset starts a fresh case")
	var reset_watch := await _approach(DAY_ONE[2])
	if reset_watch == null:
		return false
	_check(reset_watch.is_visible_in_tree() and reset_watch.collision_layer != 0,
		"A fresh case restores the Day 1 watch")
	return true


func _sleep_to_next_day() -> void:
	RoomTransition.go_to("res://maps/guest_room/guest_room.tscn", "start")
	await RoomTransition.transition_finished
	get_tree().get_first_node_in_group("player").position = Vector2(48, 91)
	var bed = DayProgression.get_node("BedSleep")
	bed.request_sleep()
	_check(bed.prompt.visible, "Collected daily clues unlock the bed confirmation")
	bed.prompt.confirm_button.pressed.emit()
	await get_tree().create_timer(1.7).timeout
	_check(not get_tree().paused and not bed._sleeping, "Sleep completes and releases controls")


func _check_day(expected: int) -> void:
	_check(CaseProgression.current_day() == expected and DayProgression.day_label.text == "Day %d" % expected,
		"The case and its HUD display Day %d" % expected)


func _check_locked(placement: Array) -> void:
	var clue := await _approach(placement)
	if clue == null:
		return
	var room := get_tree().current_scene
	var display: EvidenceDisplay = room.get_node("EvidenceDisplay")
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	_check(not clue.is_visible_in_tree() and player.get_interact_target() != clue,
		"%s is hidden from the player and absent from the ray" % clue.evidence.evidence_name)
	var sparkle: Polygon2D = clue.get_node("Sparkle")
	var animation: AnimationPlayer = sparkle.get_node("AnimationPlayer")
	_check(not sparkle.is_visible_in_tree() and not animation.is_playing(),
		"%s has no sparkle while locked" % clue.evidence.evidence_name)
	var chime := GameAudio.get_node("EvidenceChime") as AudioStreamPlayer
	chime.stop()
	_check(not display.interactor.investigate() and not EvidenceState.discover(clue.evidence),
		"%s cannot be collected before its day or prerequisite" % clue.evidence.evidence_name)
	_check(not chime.playing, "Locked %s leaves the evidence chime silent" % clue.evidence.evidence_name)
	if placement == LEDGER:
		await _check_other_ledger_sides(player, false)


func _collect(placement: Array) -> bool:
	var clue := await _approach(placement)
	if clue == null:
		return false
	var room := get_tree().current_scene
	var display: EvidenceDisplay = room.get_node("EvidenceDisplay")
	var button: Button = room.get_node("InteractionButton/Button")
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	var record := clue.evidence
	if placement == FOOTPRINTS:
		await _check_footprints_approach(clue, player)
	if placement[1] in ["bloodstained_letter_opener", "torn_fabric", "brass_key"]:
		var art: Sprite2D = clue.get_node("ClueArt")
		var direction: StringName = player.get_facing()
		Input.action_press(direction)
		for frame in range(12):
			await get_tree().physics_frame
		Input.action_release(direction)
		_check(player.get_slide_collision_count() > 0 and player.get_slide_collision(0).get_collider() == clue,
			"%s stops movement at its pickup side" % record.evidence_name)
		_check(art.z_index == player.z_index, "%s draws in room depth order with the player" % record.evidence_name)
	if placement[1] == "torn_letter":
		Input.action_press("up")
		for frame in range(12):
			await get_tree().physics_frame
		Input.action_release("up")
		_check(player.global_position.y >= clue.global_position.y + 12.5
				and player.get_slide_collision_count() > 0
				and player.get_slide_collision(0).get_collider() == clue,
			"The Torn Letter stops the player at the edge of the paper")
	if placement == LEDGER:
		await _check_other_ledger_sides(player, true)
		_check(player.get_interact_target(true) == clue, "The ledger is searchable near the south side")
		player.global_position = clue.global_position + Vector2(0, 24)
		await get_tree().physics_frame
		await get_tree().physics_frame
		_check(player.get_interact_target(true) != clue, "The south-side pickup stays close to the desk")
		player.global_position = clue.global_position + Vector2(0, 2)
		await get_tree().physics_frame
		await get_tree().physics_frame
	if not _check(clue.is_visible_in_tree() and player.get_interact_target() == clue
			and button.is_visible_in_tree() and not button.disabled,
			"%s is visible and reachable with the shared interaction button" % record.evidence_name):
		return false
	var pickup_point := clue
	if placement == KEY:
		pickup_point = room.get_node("Entities/Clue_brass_key_South") as EvidenceObject
		player.global_position = pickup_point.global_position + Vector2(0, 12)
		player.face("up")
		await get_tree().physics_frame
		await get_tree().physics_frame
		if not _check(player.get_interact_target(true) == pickup_point and button.is_visible_in_tree() and not button.disabled,
				"The Brass Key can also be collected from below the table"):
			return false
	var sparkle: Polygon2D = clue.get_node("Sparkle")
	var animation: AnimationPlayer = sparkle.get_node("AnimationPlayer")
	_check(sparkle.is_visible_in_tree() and animation.is_playing(),
		"%s sparkles while available to inspect" % record.evidence_name)
	var clue_art := clue.get_node_or_null("ClueArt") as Sprite2D
	var art_anchor := clue_art.position if clue_art != null else Vector2.ZERO
	_check(sparkle.position - art_anchor == Vector2(5, -5),
		"The %s sparkle uses the shared upper-right placement" % record.evidence_name)
	if clue_art != null and sparkle.z_index == clue_art.z_index:
		_check(sparkle.get_index() > clue_art.get_index(),
			"The %s sparkle draws over its own sprite" % record.evidence_name)
	var chime := GameAudio.get_node("EvidenceChime") as AudioStreamPlayer
	chime.stop()
	button.pressed.emit()
	var playback := chime.get_stream_playback()
	_check(chime.bus == &"SFX" and chime.playing and playback != null,
		"%s plays the evidence chime through SFX" % record.evidence_name)
	var discovered := _check(display.clue_notice.visible and display.clue_notice.text == "New Clue Found!"
			and not display.interactor.is_display_open and EvidenceState.get_discovered().has(record),
			"The player collects %s with a non-blocking notice and stores its full resource" % record.evidence_name)
	_check(not sparkle.is_visible_in_tree() and not animation.is_playing(),
		"%s stops sparkling after inspection" % record.evidence_name)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if placement == FOOTPRINTS:
		var trail := room.get_node("Rugs/FootprintTrail") as Node2D
		_check(trail.is_visible_in_tree(), "Inspecting the footprints leaves the trail in place")
		_check(button.disabled and player.get_interact_target(true) != clue and not display.interactor.investigate(),
			"The footprints cannot be inspected again")
		display.journal.tab_button.pressed.emit()
		var entry := display.journal.found_entries.get_child(-1) as Button
		_check(display.journal.panel.is_visible_in_tree() and entry != null and entry.text == record.evidence_name
			and display.journal.tab_button.text == "CLUES  4 / 8",
			"The journal includes the footprints once after inspection")
		display.journal.tab_button.pressed.emit()
	else:
		_check(not clue.is_visible_in_tree() and clue.collision_layer == 0
				and pickup_point.collision_layer == 0 and player.get_interact_target(true) != pickup_point,
			"Collecting %s removes its sprite and collision" % record.evidence_name)
		_check(not display.interactor.investigate(), "Collected %s cannot be inspected again" % record.evidence_name)
	_check(chime.get_stream_playback() == playback, "Reinspection does not restart the chime for %s" % record.evidence_name)
	if placement == LEDGER:
		await _check_other_ledger_sides(player, false)
	return discovered


func _check_other_ledger_sides(player: CharacterBody2D, available: bool) -> void:
	var room := get_tree().current_scene
	var ledger: EvidenceObject = room.get_node("Entities/Clue_financial_ledger")
	var origin := player.global_position
	var facing: String = player.get_facing()
	var north_shape: CollisionShape2D = ledger.get_node("NorthShape")
	player.face("down")
	for distance: int in [-16, 4]:
		player.global_position = north_shape.global_position + Vector2(0, distance)
		await get_tree().physics_frame
		await get_tree().physics_frame
		_check((player.get_interact_target(true) == ledger) == available,
			"North-side reach at offset %d matches ledger availability" % distance)
	player.global_position = north_shape.global_position + Vector2(0, -20)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(player.get_interact_target(true) != ledger, "The north-side pickup stays close to the desk")
	player.global_position = Vector2(101, 155)
	player.face("left")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(not player.get_interact_target(true) is EvidenceObject, "The former east-side pickup point is gone")
	player.global_position = origin
	player.face(facing)
	await get_tree().physics_frame
	await get_tree().physics_frame


func _check_footprints_approach(clue: EvidenceObject, player: CharacterBody2D) -> void:
	var trail := get_tree().current_scene.get_node("Rugs/FootprintTrail") as Node2D
	_check(trail.get_child_count() == 7, "The new footstep art covers the original seven track positions")
	var approach := player.global_position
	player.global_position = clue.global_position + Vector2(0, 34)
	await get_tree().physics_frame
	Input.action_press("up")
	for frame in range(32):
		await get_tree().physics_frame
	Input.action_release("up")
	_check(player.global_position.y < clue.global_position.y, "The player can walk across the inspected tracks")

	var scenery := trail.get_node("Track_20_7") as Sprite2D
	player.global_position = scenery.global_position + Vector2(0, 16)
	player.face("up")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(player.get_interact_target(true) == null, "Other track sprites are scenery")
	player.global_position = approach
	await get_tree().physics_frame
	await get_tree().physics_frame


func _approach(placement: Array) -> EvidenceObject:
	var room_path := "res://maps/%s/%s.tscn" % [placement[0], placement[0]]
	var room := get_tree().current_scene
	if room == null or room.scene_file_path != room_path:
		RoomTransition.go_to(room_path, "start")
		if not _check(RoomTransition.is_busy(), "The transition starts for %s" % placement[0]):
			return null
		await RoomTransition.transition_finished
		room = get_tree().current_scene
	var clue := room.get_node_or_null("Entities/Clue_" + placement[1]) as EvidenceObject
	if not _check(clue != null and clue.evidence != null, "%s has a placed evidence resource" % placement[1]):
		return null
	var sprite := clue.get_node_or_null("ClueArt") as Sprite2D
	if placement == FOOTPRINTS:
		sprite = room.get_node_or_null("Rugs/FootprintTrail/Track_18_10") as Sprite2D
		_check(sprite != null and sprite.is_visible_in_tree() == (CaseProgression.current_day() >= 2),
			"The snow trail is visible from Day 2 onward")
	_check(sprite != null and sprite.texture != null and sprite.texture.resource_path.get_file() == placement[2],
		"%s uses its sprite from the clue asset pack" % placement[1])
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	match placement[1]:
		"broken_pocket_watch":
			player.global_position = clue.global_position + Vector2(16, 3)
			player.face("left")
		"medicine_vial":
			player.global_position = clue.global_position + Vector2(-16, 3)
			player.face("right")
		"torn_fabric":
			player.global_position = clue.global_position + Vector2(16, 3)
			player.face("left")
		"brass_key":
			var shape: CollisionShape2D = clue.get_node("CollisionShape2D")
			player.global_position = shape.global_position + Vector2(0, -13)
			player.face("down")
		"financial_ledger":
			player.global_position = clue.global_position + Vector2(0, 21)
			player.face("up")
		_:
			player.global_position = clue.global_position + Vector2(0, 16)
			player.face("up")
	for frame in range(3):
		await get_tree().physics_frame
	return clue


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition
