extends Node

const HALL := "res://maps/main_hall/main_hall.tscn"
const KITCHEN := "res://maps/kitchen/kitchen.tscn"
const BACKYARD := "res://maps/snowy_backyard/snowy_backyard.tscn"
const EVIDENCE_OBJECT := preload("res://entities/evidence/evidence_object.tscn")
const FIREPLACE_ROOMS := [
	"main_hall", "dining_room", "library_study", "master_bedroom",
	"guest_room_b", "grand_study", "edmund_bedroom",
]
var _failures := 0


func _ready() -> void:
	get_tree().current_scene = null
	await get_tree().process_frame
	var footstep: AudioStreamPlayer = GameAudio.get_node("Footstep")
	var wind: AudioStreamPlayer = GameAudio.get_node("SnowWind")
	var clue: AudioStreamPlayer = GameAudio.get_node("EvidenceChime")
	var day: AudioStreamPlayer = GameAudio.get_node("NewDayChime")
	for effect in [footstep, wind, clue, day]:
		_check(effect.bus == &"SFX", "%s uses SFX" % effect.name)

	GameAudio.begin_investigation()
	for key in FIREPLACE_ROOMS:
		await _enter("res://maps/%s/%s.tscn" % [key, key])
		var room := get_tree().current_scene
		var fires := room.find_children("FireplaceAmbience", "AudioStreamPlayer2D", false, false)
		var listener := get_tree().get_first_node_in_group("player").get_node_or_null("FireplaceListener") as AudioListener2D
		_check(fires.size() == 1 and fires[0].playing and fires[0].bus == &"SFX"
			and fires[0].stream.loop and is_equal_approx(fires[0].volume_db, -3.74)
			and is_equal_approx(fires[0].max_distance, 160.0)
			and is_equal_approx(fires[0].attenuation, 0.7) and listener != null
			and listener.is_current(), "%s has one positional fireplace at -3.74 dB with a 160-pixel range and player listener" % key)
	await _enter(KITCHEN)
	_check(get_tree().current_scene.find_children("FireplaceAmbience", "AudioStreamPlayer2D", false, false).is_empty()
		and not wind.playing, "Kitchen has neither fireplace nor wind")

	await _enter(HALL)
	var room := get_tree().current_scene
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	var blocker := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(64, 8)
	shape.shape = rectangle
	blocker.add_child(shape)
	room.add_child(blocker)
	blocker.global_position = player.global_position + Vector2(0, -11)
	await get_tree().physics_frame
	await get_tree().create_timer(0.4).timeout
	_check(not footstep.playing, "Standing still is silent")
	Input.action_press("up")
	await get_tree().create_timer(0.5).timeout
	Input.action_release("up")
	_check(not footstep.playing and player.get_position_delta().length() < 0.01, "Pushing against a wall is silent")
	blocker.queue_free()
	Input.action_press("up")
	var step_timeout := Time.get_ticks_msec() + 900
	while not footstep.playing and Time.get_ticks_msec() < step_timeout:
		await get_tree().process_frame
	Input.action_release("up")
	_check(footstep.playing and footstep.bus == &"SFX" and footstep.stream.resource_path.ends_with("footstep-wood.wav")
		and footstep.pitch_scale >= 0.94 and footstep.pitch_scale <= 1.06, "Real indoor movement produces a pitched wooden step")
	get_tree().paused = true
	await get_tree().process_frame
	_check(footstep.stream_paused, "Active footsteps pause with gameplay")
	get_tree().paused = false

	EvidenceState.reset()
	var object: EvidenceObject = EVIDENCE_OBJECT.instantiate()
	var first := _make_clue(&"pickup")
	object.evidence = first
	room.add_child(object)
	object.global_position = player.global_position + Vector2(12, -3)
	player.face("right")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var interactor: EvidenceInteractor
	for child in room.get_children():
		if child is EvidenceInteractor:
			interactor = child
			break
	_check(interactor.investigate() and clue.playing, "Investigation plays a cue for a newly collected clue")
	var clue_playback := clue.get_stream_playback()
	interactor.dismiss()
	_check(interactor.investigate() and clue.get_stream_playback() == clue_playback, "Reinvestigating does not replay the cue")
	interactor.dismiss()
	_check(interactor.try_open_display() and clue.get_stream_playback() == clue_playback, "Opening the journal does not replay the cue")
	interactor.dismiss()
	clue.stop()
	EvidenceState.discover(_make_clue(&"restored"))
	_check(not clue.playing, "Restoring evidence directly into state is silent")
	clue_playback = null

	DayProgression.set_displayed_day(1)
	_check(not day.playing, "Day label refresh is silent")
	GameAudio.play_new_day(1)
	var day_playback := day.get_stream_playback()
	GameAudio.play_new_day(1)
	_check(day.playing and day.get_stream_playback() == day_playback, "Day 1 cue plays once")
	GameAudio.play_new_day(2)
	_check(day.get_stream_playback() != day_playback, "Genuine Day 2 receives its own cue")
	GameAudio.play_new_day(3)
	day_playback = day.get_stream_playback()
	DayProgression.set_displayed_day(3)
	_check(day.playing and day.get_stream_playback() == day_playback, "Day 3 plays and a label update keeps the same cue")
	day.stop()
	day_playback = null

	await _enter(BACKYARD)
	_check(wind.playing and wind.stream.loop and wind.volume_db < -12.0 and not day.playing,
		"Backyard wind fades in without replaying a day cue")
	await get_tree().create_timer(0.7).timeout
	_check(is_equal_approx(wind.volume_db, -12.0), "Wind reaches -12 dB")
	seed(613849)
	var snow_clips := {}
	for _step in range(12):
		GameAudio.update_footsteps(28.0)
		snow_clips[footstep.stream.resource_path] = true
		await get_tree().process_frame
	var wood_path := "res://shared_assets/audio/footstep-wood.wav"
	_check(snow_clips.size() > 1 and not snow_clips.has(wood_path) and footstep.bus == &"SFX",
		"Snow selects only snow clips and plays them through SFX")
	_check(is_equal_approx(footstep.volume_db, -23.0), "Snow footsteps play at -23 dB")
	_check_mixer()
	RoomTransition.go_to(KITCHEN, "start")
	GameAudio.update_footsteps(28.0)
	_check(not footstep.playing, "Active room transition suppresses footsteps")
	await get_tree().create_timer(0.13).timeout
	_check(wind.playing and wind.volume_db < -12.0, "Wind fades down before leaving the yard")
	await RoomTransition.transition_finished
	_check(not wind.playing and not footstep.playing, "No wind or footsteps leak into the destination")
	GameAudio.update_footsteps(28.0)
	_check(footstep.playing and footstep.stream.resource_path == wood_path
		and is_equal_approx(footstep.volume_db, -20.0), "Wood footsteps return to -20 dB after leaving snow")
	GameAudio.end_investigation()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(1 if _failures else 0)


func _make_clue(id: StringName) -> EvidenceData:
	var evidence := EvidenceData.new()
	evidence.evidence_id = id
	evidence.evidence_name = "Audio test clue"
	evidence.description = "Temporary test evidence."
	return evidence


func _check_mixer() -> void:
	var overlay := get_tree().current_scene.get_node("SettingsOverlay")
	var toggle: Button = overlay.get_node("SettingsButton")
	var menu := overlay.get_node("SettingsMenu")
	var sfx := AudioServer.get_bus_index("SFX")
	var music: AudioStreamPlayer = GameAudio.get_node("InvestigationMusic")
	var door: AudioStreamPlayer = GameAudio.get_node("DoorOpen")
	toggle.pressed.emit()
	_check(AudioServer.get_bus_send(sfx) == &"Master" and music.bus == &"Master"
		and door.bus == &"SFX", "Master controls both paths and the door uses SFX")
	menu.sfx_slider.value = 30
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(sfx), 0.3)
		and not AudioServer.is_bus_mute(sfx) and is_equal_approx(AudioServer.get_bus_volume_linear(0), 1.0),
		"SFX slider adjusts effects independently of Master")
	menu.sfx_toggle.button_pressed = false
	_check(AudioServer.is_bus_mute(sfx) and not AudioServer.is_bus_mute(0)
		and is_equal_approx(AudioServer.get_bus_volume_linear(sfx), 0.3),
		"SFX toggle mutes effects independently and preserves the slider setting")
	menu.master_slider.value = 45
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.45)
		and is_equal_approx(AudioServer.get_bus_volume_linear(sfx), 0.3), "Master changes the whole mix without altering SFX trim")
	menu.restore_button.pressed.emit()
	toggle.pressed.emit()


func _enter(path: String) -> void:
	get_tree().change_scene_to_file(path)
	await get_tree().scene_changed


func _check(condition: bool, message: String) -> void:
	print("%s %s" % ["PASS" if condition else "FAIL", message])
	if not condition:
		_failures += 1
