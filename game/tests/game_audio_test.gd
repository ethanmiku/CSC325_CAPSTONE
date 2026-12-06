extends Node

const HALL := "res://maps/main_hall/main_hall.tscn"
const UPSTAIRS := "res://maps/upstairs_hallway/upstairs_hallway.tscn"
const KITCHEN := "res://maps/kitchen/kitchen.tscn"
const BACKYARD := "res://maps/snowy_backyard/snowy_backyard.tscn"
const INTRO := "res://maps/story_intro/story_intro.tscn"

var _failures := 0


func _ready() -> void:
	get_tree().current_scene = null
	await get_tree().process_frame
	var music: AudioStreamPlayer = GameAudio.get_node("InvestigationMusic")
	var door: AudioStreamPlayer = GameAudio.get_node("DoorOpen")
	_check(music.bus == &"Master" and music.volume_db < 0.0, "Music uses Master with a quiet trim")
	_check(door.bus == &"SFX" and door.stream is AudioStreamWAV, "Door clip is available on SFX")
	if music.stream != null:
		_check(music.stream is AudioStreamMP3 and music.stream.loop, "Installed music uses native MP3 looping")
		music.play(music.stream.get_length() - 0.25)
		var installed_playback := music.get_stream_playback()
		await get_tree().create_timer(0.65).timeout
		_check(music.playing and music.get_stream_playback() == installed_playback
			and music.get_playback_position() < 2.0, "Installed track wraps on the same playback")
		music.stop()
	else:
		_check(not music.playing, "Missing local music is silent")

	# A generated silent loop keeps these checks independent of the local asset.
	var loop := AudioStreamWAV.new()
	var samples := PackedByteArray()
	samples.resize(88200)
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = samples.size()
	loop.mix_rate = 22050
	loop.data = samples
	music.stream = loop

	get_tree().change_scene_to_file(BACKYARD)
	await get_tree().scene_changed
	_check(not music.playing and not door.playing, "A tutorial room stays silent without investigation entry")
	get_tree().change_scene_to_file(INTRO)
	await get_tree().scene_changed
	await get_tree().process_frame
	_check(not music.playing and not door.playing, "Opening cutscene starts without investigation audio")

	GameAudio.begin_investigation()
	_check(not music.playing, "Arming the investigation leaves the cutscene quiet")
	RoomTransition.go_to(HALL, "start")
	await RoomTransition.transition_finished
	_check(music.playing and not door.playing, "Intro handoff starts music without a door cue")
	var playback := music.get_stream_playback()
	DayProgression.set_displayed_day(2)
	GameAudio.begin_investigation()
	DayProgression.set_displayed_day(3)
	_check(playback != null and music.get_stream_playback() == playback, "Day changes and repeated entry keep the same playback")

	var overlay := get_tree().current_scene.get_node("SettingsOverlay")
	var toggle: Button = overlay.get_node("SettingsButton")
	var menu := overlay.get_node("SettingsMenu")
	toggle.pressed.emit()
	menu.master_slider.value = 45
	menu.sfx_slider.value = 25
	menu.sfx_toggle.button_pressed = false
	menu.test_button.pressed.emit()
	await get_tree().process_frame
	var sfx_bus := AudioServer.get_bus_index("SFX")
	_check(get_tree().paused and music.playing and not music.stream_paused and music.get_stream_playback() == playback,
		"Opening Settings keeps the same music playing")
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.45)
		and is_equal_approx(AudioServer.get_bus_volume_linear(sfx_bus), 0.25),
		"Settings applies Master and SFX changes immediately")
	_check(AudioServer.is_bus_mute(sfx_bus) and not AudioServer.is_bus_mute(0)
		and menu.test_sfx_player.bus == door.bus, "SFX mute covers door and preview without muting music")
	menu.restore_button.pressed.emit()
	toggle.pressed.emit()
	_check(not menu.test_sfx_player.playing and not get_tree().paused, "Closing Settings stops preview and unpauses gameplay")

	await get_tree().physics_frame
	if not await _start_walk("up"):
		_check(false, "Walking upstairs starts the stairs transition")
		get_tree().quit(1)
		return
	await RoomTransition.transition_finished
	_check(get_tree().current_scene.scene_file_path == UPSTAIRS and not door.playing, "Open stairs make no door sound")

	RoomTransition.go_to(HALL, "from_kitchen")
	await RoomTransition.transition_finished
	await get_tree().create_timer(0.3).timeout
	_check(get_tree().current_scene.get_node("Doors/Door_D4").is_open() and not door.playing,
		"Standing next to an open door does not play a cue")
	if not await _start_walk("right"):
		_check(false, "Walking through the kitchen door starts a traversal")
		get_tree().quit(1)
		return
	_check(not door.playing, "Door cue waits for successful scene arrival")
	RoomTransition.go_to(HALL, "start", true)
	await RoomTransition.transition_finished
	var door_playback := door.get_stream_playback()
	_check(get_tree().current_scene.scene_file_path == KITCHEN and door.playing and door_playback != null,
		"Actual door traversal plays the door cue through the fade-in")
	await get_tree().create_timer(0.35).timeout
	_check(door.get_stream_playback() == door_playback, "Door cue plays once without restarting")
	_check(music.playing and music.get_stream_playback() == playback, "Room swap keeps the same music playback")

	GameAudio.end_investigation()
	_check(not music.playing and not door.playing, "In-room menu exit stops both players")
	RoomTransition.go_to(HALL, "start")
	await RoomTransition.transition_finished
	_check(not music.playing and not door.playing, "Unrelated room transition does not start audio")
	GameAudio.begin_investigation()
	_check(music.playing, "Continue can start music after restoring a room")
	get_tree().change_scene_to_file(INTRO)
	await get_tree().scene_changed
	await get_tree().process_frame
	_check(not music.playing, "Leaving gameplay for a non-room scene stops music")
	playback = null
	door_playback = null
	music.stream = null
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(1 if _failures else 0)


func _start_walk(direction: String) -> bool:
	Input.action_press(direction)
	var deadline := Time.get_ticks_msec() + 3500
	while not RoomTransition.is_busy() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	Input.action_release(direction)
	return RoomTransition.is_busy()


func _check(condition: bool, message: String) -> void:
	print("%s %s" % ["PASS" if condition else "FAIL", message])
	if not condition:
		_failures += 1
