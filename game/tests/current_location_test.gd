extends Node
var failures := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	var stories = DayProgression.get_node("StoryEvents")
	stories.set_process(false)
	stories.clear_notices()
	get_tree().current_scene = null
	for pair in [["main_hall", "Main Hall"], ["guest_room", "Guest Room"], ["clara_bedroom", "Clara's Bedroom"]]:
		RoomTransition.go_to("res://maps/%s/%s.tscn" % [pair[0], pair[0]], "start")
		await RoomTransition.transition_finished
		for frame in range(3):
			await get_tree().process_frame
		var hud = get_tree().current_scene.get_node("CurrentLocationDisplay")
		check(hud.room_label.text == pair[1], "Location follows actual room metadata")
		check(hud.visible and hud.panel.mouse_filter == Control.MOUSE_FILTER_IGNORE, "The badge is visible and does not consume input")
		check(get_tree().root.find_children("CurrentLocationDisplay", "CanvasLayer", true, false).size() == 1, "Room changes leave exactly one badge")
	get_tree().root.size = Vector2i(390, 844)
	get_tree().root.content_scale_size = Vector2i(390, 844)
	for frame in range(4):
		await get_tree().process_frame
	var room := get_tree().current_scene
	var badge = room.get_node("CurrentLocationDisplay")
	check(badge.room_label.get_theme_font("font") == preload("res://ui/story_serif.tres"),
		"Room names use the day banners' serif font")
	check(badge.room_label.get_theme_color("font_color").is_equal_approx(Color("#ffebc6")),
		"Room names use the day banners' ivory text")
	var button: Control = room.get_node("SettingsOverlay/SettingsButton")
	var button_bounds: Rect2 = button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size)
	check(not badge.panel.get_global_rect().intersects(button_bounds), "Narrow badge avoids Settings")
	check(get_viewport().get_visible_rect().encloses(badge.panel.get_global_rect()), "Narrow badge stays on screen")
	var journal: EvidenceJournal = room.get_node("EvidenceDisplay").journal
	journal.set_open(true)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not badge.visible, "Narrow journal has priority over location")
	journal.set_open(false)
	get_tree().paused = true
	await get_tree().process_frame
	await get_tree().process_frame
	check(not badge.visible, "Settings pause hides the badge")
	get_tree().paused = false
	await get_tree().process_frame
	await get_tree().process_frame
	check(badge.visible, "The badge returns after pause")
	check(absf(badge.panel.get_global_rect().get_center().x - get_viewport().get_visible_rect().size.x * 0.5) < 1, "The notice is horizontally centered")
	badge.set_process(false)
	badge._elapsed = 0
	badge._process(badge.FADE_IN_SECONDS * 0.5)
	check(badge.panel.modulate.a > 0 and badge.panel.modulate.a < 1, "Entry notice fades in")
	badge._process(badge.FADE_IN_SECONDS * 0.5 + 1)
	check(is_equal_approx(badge.panel.modulate.a, 1), "Room name remains fully visible during the reading hold")
	var interactor: EvidenceInteractor = room.get_node("EvidenceDisplay").interactor
	# NPC dialogue uses this lock without opening the journal or pausing the tree.
	check(interactor.try_open_display(), "A conversation can acquire the shared display lock")
	var before_dialogue: float = badge._elapsed
	badge._process(5)
	check(not badge.visible and is_equal_approx(badge._elapsed, before_dialogue),
		"The conversation hides the notice and preserves its reading time")
	interactor.dismiss()
	badge._process(0.1)
	check(badge.visible and is_equal_approx(badge._elapsed, before_dialogue + 0.1),
		"The notice resumes from the same point when the conversation closes")
	for viewport_size in [Vector2i(960, 540), Vector2i(390, 844)]:
		get_tree().root.size = viewport_size
		get_tree().root.content_scale_size = viewport_size
		await get_tree().process_frame
		badge._process(0.0)
		var before_story: float = badge._elapsed
		stories.panel.position = badge.panel.position + Vector2(0, badge.panel.size.y - 2)
		stories.panel.show()
		badge._process(5)
		check(stories.panel.visible and not badge.visible and is_equal_approx(badge._elapsed, before_story),
			"Overlapping story notice has priority and preserves room reading time at %s" % viewport_size)
		stories.panel.hide()
		badge._process(0.1)
		check(badge.visible and is_equal_approx(badge._elapsed, before_story + 0.1),
			"The room notice resumes after the story notice disappears")
	get_tree().paused = true
	var elapsed: float = badge._elapsed
	badge._process(5)
	check(is_equal_approx(badge._elapsed, elapsed), "Pausing preserves remaining reading time")
	get_tree().paused = false
	badge._process(badge.HOLD_SECONDS)
	check(not badge.visible and badge._finished, "Room notice fades away after its short hold")
	badge._process(1)
	check(not badge.visible, "An expired notice does not reappear while staying in the room")
	print("Current location: %d failures" % failures)
	get_tree().quit(1 if failures else 0)

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
