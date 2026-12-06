extends Node
## Run after an editor import; see game/docs/evidence-discovery.md.

const PLAYER_SCENE = preload("res://entities/player/player.tscn")
const BUTTON_SCENE = preload("res://ui/interaction_button/interaction_button.tscn")
const TOUCH_CONTROLS_SCENE = preload("res://ui/touch_controls/touch_controls.tscn")
const OBJECT_SCENE = preload("res://entities/evidence/evidence_object.tscn")
const INTERACTOR_SCENE = preload("res://entities/player/interactor.tscn")
const DISPLAY_SCENE = preload("res://ui/evidence_display/evidence_display.tscn")

var failures: int = 0
var checks: int = 0
var discoveries: int = 0
var notices: int = 0
var world: Node2D
var player: CharacterBody2D
var interaction_button: InteractionButton
var button: Button
var interactor: EvidenceInteractor
var object: EvidenceObject
var display: EvidenceDisplay
var state: Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	state = get_tree().root.get_node("EvidenceState")
	state.evidence_discovered.connect(_on_discovered)
	await _test_range_and_discovery()
	await _test_empty_and_invalid()
	await _test_selection()
	await _test_object_lifetime()
	await _test_object_removed_during_investigation()
	await _test_display_replacement()
	await _test_display_input()
	await _test_touch_and_layout()
	await _test_room_wiring()
	await _test_demo()
	_cleanup()
	print("Evidence tests: %d checks, %d failures" % [checks, failures])
	get_tree().quit(1 if failures else 0)


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _fixture(reset_state := true) -> void:
	_cleanup()
	if reset_state:
		state.reset()
		discoveries = 0
		notices = 0
	world = Node2D.new()
	get_tree().root.add_child(world)
	player = PLAYER_SCENE.instantiate()
	world.add_child(player)
	player.face("right")
	interaction_button = BUTTON_SCENE.instantiate()
	world.add_child(interaction_button)
	button = interaction_button.get_node("Button")
	interactor = INTERACTOR_SCENE.instantiate()
	world.add_child(interactor)
	interactor.clue_found.connect(_on_clue_found)
	object = OBJECT_SCENE.instantiate()
	object.name = "AClue"
	object.object_name = "Desk"
	object.evidence = _evidence()
	object.position = Vector2(12, -3)
	world.add_child(object)
	interactor.bind_controls(player, interaction_button)
	await _settle_physics()


func _settle_physics() -> void:
	# The first tick syncs colliders with the physics server; the next updates the HUD.
	for _frame in range(3):
		await get_tree().physics_frame


func _evidence() -> EvidenceData:
	var data := EvidenceData.new()
	data.evidence_id = &"test_note"
	data.evidence_name = "Torn Note"
	data.description = "Meet me in the study."
	return data


func _cleanup() -> void:
	if is_instance_valid(world):
		world.free()
	if is_instance_valid(display):
		display.free()


func _on_discovered(_data: EvidenceData) -> void:
	discoveries += 1


func _on_clue_found(_player: CharacterBody2D) -> void:
	notices += 1


func _test_range_and_discovery() -> void:
	await _fixture()
	object.position.x = 19
	await _settle_physics()
	_check(not interactor.investigate(), "Out-of-range objects cannot be investigated")
	_check(state.discovered_count() == 0 and notices == 0, "Out-of-range attempts have no effects")
	object.position.x = 17
	await _settle_physics()
	_check(interactor.investigate(), "A collider inside the player's 14-pixel ray can be investigated")
	_check(state.is_discovered(&"test_note"), "First investigation records the evidence ID")
	_check(discoveries == 1 and notices == 1, "First investigation emits one discovery and notice")
	_check(not interactor.is_display_open and interactor.investigate(), "The notice leaves the shared interaction available")
	_check(discoveries == 1 and notices == 1 and state.discovered_count() == 1,
		"Repeat investigations do not duplicate discovery or show another notice")
	player.face("left")
	_check(not interactor.investigate(), "The press refreshes the ray after an immediate turn")
	player.face("right")
	state.reset()
	_check(not state.is_discovered(&"test_note"), "New-game reset clears IDs")
	_check(interactor.investigate() and discoveries == 2, "Evidence can be discovered in a new run")


func _test_empty_and_invalid() -> void:
	await _fixture()
	object.evidence = null
	_check(interactor.investigate(), "Objects without evidence are investigable")
	_check(state.discovered_count() == 0 and discoveries == 0 and notices == 0, "Empty objects do not record or announce discoveries")
	for field in ["evidence_id", "evidence_name", "description"]:
		var invalid := _evidence()
		invalid.set(field, "   ")
		object.evidence = invalid
		_check(not interactor.investigate(), "Blank %s prevents investigation" % field)
		_check(not state.discover(invalid), "Invalid %s cannot enter discovery state" % field)
	_check(not state.discover(null), "Null evidence cannot enter discovery state")
	object.evidence = _evidence()
	object.hide()
	_check(not interactor.investigate(), "Hidden objects cannot be investigated")
	object.show()
	object.enabled = false
	_check(not interactor.investigate(), "Disabled objects cannot be investigated")


func _test_selection() -> void:
	await _fixture()
	# A second interactable uses the same body/group contract as an NPC.
	var blocker := StaticBody2D.new()
	blocker.add_to_group("interactable")
	blocker.position = Vector2(8, -3)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(2, 8)
	shape.shape = rect
	blocker.add_child(shape)
	world.add_child(blocker)
	await _settle_physics()
	_check(player.get_interact_target() == blocker, "The first body on the ray is targeted")
	_check(not interactor.investigate(), "A nearer non-evidence interactable prevents discovery")
	blocker.remove_from_group("interactable")
	_check(player.get_interact_target() == null and not interactor.investigate(), "A wall blocks the ray from hitting evidence")
	blocker.free()
	object.position.x = -12
	await _settle_physics()
	_check(not interactor.investigate() and button.disabled, "Evidence behind the player cannot be investigated")
	player.face("left")
	_check(interactor.investigate() and notices == 1, "Turning toward the same evidence allows investigation")
	_check(discoveries == 1, "Only the ray-selected evidence is discovered")


func _test_object_lifetime() -> void:
	await _fixture()
	interactor.investigate()
	await _fixture(false)
	var saved: Array[EvidenceData] = state.get_discovered()
	_check(saved.size() == 1 and saved[0].description == "Meet me in the study.", "The clue content survives freeing its original level")
	saved.clear()
	_check(state.get_discovered().size() == 1, "Changing the returned list does not erase stored clues")
	_check(interactor.investigate(), "Recreated objects remain investigable")
	_check(discoveries == 1 and state.discovered_count() == 1, "Discovery survives level recreation")
	object.free()
	_check(not interactor.investigate(), "Freed targets are discarded safely")
	state.reset()
	_check(state.get_discovered().is_empty(), "New-game reset clears saved clue content")


func _test_object_removed_during_investigation() -> void:
	await _fixture()
	display = DISPLAY_SCENE.instantiate()
	display.interactor = interactor
	get_tree().root.add_child(display)
	# Free the clue immediately inside the discovery signal.
	var remove_object := func(_value): object.free()
	state.evidence_discovered.connect(remove_object, CONNECT_ONE_SHOT)
	_check(interactor.investigate(), "Investigation completes if a discovery listener frees the object")
	_check(not is_instance_valid(object), "The discovery listener actually freed the object")
	_check(display.clue_notice.visible, "Object removal still shows the discovery notice")
	var saved: Array[EvidenceData] = state.get_discovered()
	_check(saved.size() == 1 and saved[0].evidence_name == "Torn Note" and saved[0].description == "Meet me in the study.",
		"Object removal preserves the full clue")
	await _settle_physics()
	_check(button.disabled and not interactor.is_display_open, "A freed clue cannot be investigated again, and movement stays unlocked")


func _test_display_replacement() -> void:
	for deferred in [false, true]:
		await _fixture()
		display = DISPLAY_SCENE.instantiate()
		display.interactor = interactor
		get_tree().root.add_child(display)
		_check(interactor.investigate() and display.clue_notice.visible, "Discover evidence before replacing the display")
		await _tap(display.journal.tab_button)
		_check(interactor.is_display_open, "The journal has the display lock")
		if deferred:
			display.queue_free()
		else:
			display.free()
		await get_tree().process_frame
		await get_tree().process_frame
		_check(not is_instance_valid(display), "The old display was freed")
		_check(not interactor.is_display_open, "Removing the display releases the interaction lock")
		_check(state.discovered_count() == 1, "Removing the display preserves discovery state")
		display = DISPLAY_SCENE.instantiate()
		display.interactor = interactor
		get_tree().root.add_child(display)
		_check(not display.clue_notice.visible and not button.disabled, "Replacement display starts ready for interaction")
		await _tap(button)
		_check(not display.clue_notice.visible and discoveries == 1, "Replacing the display does not repeat the notice or duplicate discovery")


func _test_display_input() -> void:
	await _fixture()
	display = DISPLAY_SCENE.instantiate()
	display.interactor = interactor
	get_tree().root.add_child(display)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not button.disabled, "UI enables Interact for an in-range target")
	_check(interaction_button.visible and button.text == "!", "Discovery uses the existing interaction button")
	await _click(button)
	_check(display.clue_notice.visible and display.clue_notice.text == "New Clue Found!", "Actual button input shows the one-line notice")
	_check(not button.disabled and not interactor.is_display_open, "The notice does not take the display lock")
	await get_tree().create_timer(EvidenceDisplay.NOTICE_HOLD_TIME + EvidenceDisplay.NOTICE_FADE_TIME + 0.1).timeout
	_check(not display.clue_notice.visible, "The notice fades out on its own")
	await _click(button)
	_check(not display.clue_notice.visible and discoveries == 1, "Repeat input does not show another notice or emit another discovery")
	object.evidence = null
	await _click(button)
	_check(not display.clue_notice.visible and discoveries == 1, "Empty objects leave the notice hidden")
	object.position.x = 500
	await _settle_physics()
	_check(button.disabled, "Leaving range disables Interact")
	player.free()
	await _settle_physics()
	_check(not display.clue_notice.visible and button.disabled, "Removing the player safely disables the shared button")


func _click(button: Button) -> void:
	var location := button.get_global_transform_with_canvas() * (button.size / 2.0)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = location
		event.global_position = location
		event.pressed = pressed
		get_tree().root.push_input(event, true)
		await get_tree().process_frame


func _test_touch_and_layout() -> void:
	await _fixture()
	display = DISPLAY_SCENE.instantiate()
	display.interactor = interactor
	get_tree().root.add_child(display)
	var original_size := get_tree().root.size
	for viewport_size: Vector2i in [Vector2i(390, 844), Vector2i(844, 390)]:
		state.reset()
		get_tree().root.size = viewport_size
		await get_tree().process_frame
		await get_tree().process_frame
		var screen := Rect2(Vector2.ZERO, Vector2(viewport_size))
		_check(screen.encloses(_screen_rect(button)), "Interact fits viewport %s" % viewport_size)
		_check(_screen_rect(button).size.y >= 48, "The shared button has a touch-sized target")
		await _tap(button)
		var notice_rect := _screen_rect(display.clue_notice)
		var player_on_screen := get_tree().root.get_final_transform() * player.get_global_transform_with_canvas().origin
		_check(display.clue_notice.visible and screen.encloses(notice_rect), "Touch shows a notice that fits viewport %s" % viewport_size)
		_check(is_equal_approx(notice_rect.get_center().x, player_on_screen.x) and notice_rect.end.y < player_on_screen.y,
			"The notice is centered above the player at %s" % viewport_size)
		_check(state.discovered_count() == 1 and not interactor.is_display_open, "Touch collects without opening a panel")
	get_tree().root.size = original_size
	await get_tree().process_frame


func _tap(button: Button) -> void:
	# Containers finish relayout after the window rotates or the journal opens.
	await get_tree().process_frame
	await get_tree().process_frame
	var location := _screen_rect(button).get_center()
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = location
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame


func _screen_rect(control: Control) -> Rect2:
	return get_tree().root.get_final_transform() * control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


func _test_room_wiring() -> void:
	_cleanup()
	state.reset()
	var room := Room.new()
	room.static_camera = true
	world = room
	player = PLAYER_SCENE.instantiate()
	room.add_child(player)
	var spawns := Node2D.new()
	spawns.name = "SpawnPoints"
	room.add_child(spawns)
	var spawn := Marker2D.new()
	spawn.name = "start"
	spawn.position = Vector2(160, 128)
	spawn.set_meta("facing", "right")
	spawns.add_child(spawn)
	var existing_button: InteractionButton = BUTTON_SCENE.instantiate()
	room.add_child(existing_button)
	var touch_controls: TouchControls = TOUCH_CONTROLS_SCENE.instantiate()
	touch_controls.name = "TouchControls"
	room.add_child(touch_controls)
	var clue: EvidenceObject = OBJECT_SCENE.instantiate()
	clue.evidence = _evidence()
	clue.position = spawn.position + Vector2(12, -3)
	room.add_child(clue)
	get_tree().root.add_child(room)
	await _settle_physics()
	var room_button: Button = existing_button.get_node("Button")
	var room_display: EvidenceDisplay = room.get_node("EvidenceDisplay")
	var button_count := 0
	for child in room.get_children():
		if child is InteractionButton:
			button_count += 1
	_check(button_count == 1 and not room_button.disabled, "The room reuses its existing interaction button")
	await _click(room_button)
	_check(room_display.clue_notice.visible and state.discovered_count() == 1, "A room shows the discovery notice through the shared button")
	var notice_layer := room_display.clue_notice.get_parent() as CanvasLayer
	var settings_layer: CanvasLayer = room.get_node("SettingsOverlay")
	_check(notice_layer != null and notice_layer.layer > settings_layer.layer and notice_layer.layer > RoomTransition.layer,
		"The notice renders above the room HUD and transition overlay")
	_check(touch_controls.visible, "Discovery leaves the room's touch controls visible")
	var position_before := player.position
	var notice_before := _screen_rect(room_display.clue_notice).get_center()
	Input.action_press("left")
	await _settle_physics()
	Input.action_release("left")
	await get_tree().process_frame
	_check(player.position.x < position_before.x, "The player can move during the notice")
	_check(_screen_rect(room_display.clue_notice).get_center().x < notice_before.x, "The notice follows the player")


func _test_demo() -> void:
	_cleanup()
	state.reset()
	world = load("res://maps/evidence_demo/evidence_demo.tscn").instantiate()
	get_tree().root.add_child(world)
	await _settle_physics()
	var demo_display: EvidenceDisplay = world.get_node("EvidenceDisplay")
	var demo_button: Button = world.get_node("InteractionButton/Button")
	var demo_player: CharacterBody2D = world.get_node("Player")
	var demo_target: Node = demo_player.get_interact_target()
	_check(demo_target == world.get_node("Clue") and not demo_button.disabled, "The demo starts facing the evidence collider")
	await _click(demo_button)
	_check(demo_display.clue_notice.visible and state.is_discovered(&"demo_torn_note"), "Demo uses the real player and interaction button")
	state.reset()
	var options: OptionButton = world.get_node("DemoControls/Margin/Content/Scenario")
	options.select(1)
	options.item_selected.emit(1)
	await _settle_physics()
	await _click(demo_button)
	_check(not demo_display.clue_notice.visible and state.discovered_count() == 0, "The demo's empty prop gives no discovery notice")
	for scenario in [2, 3]:
		options.select(scenario)
		options.item_selected.emit(scenario)
		await _settle_physics()
		_check(demo_button.disabled, "The demo rejects out-of-reach and behind-player targets")
	await _test_demo_movement(demo_player, options)


func _test_demo_movement(demo_player: CharacterBody2D, options: OptionButton) -> void:
	var prop_paths := {0: "Clue", 1: "EmptyObject", 4: "SecondClue"}
	for scenario in prop_paths:
		var prop: EvidenceObject = world.get_node(prop_paths[scenario])
		for offset in [-12.0, -8.0, 8.0]:
			options.select(scenario)
			options.item_selected.emit(scenario)
			demo_player.position.y = offset
			await _settle_physics()
			Input.action_press("right")
			for _frame in range(24):
				await get_tree().physics_frame
			Input.action_release("right")
			if offset == -12.0:
				_check(demo_player.position.x > prop.position.x, "The player can walk around %s" % prop.object_name)
			else:
				var collision := demo_player.get_last_slide_collision()
				_check(
					collision != null and collision.get_collider() == prop,
					"%s blocks a walk across its edge at y=%s" % [prop.object_name, offset],
				)
