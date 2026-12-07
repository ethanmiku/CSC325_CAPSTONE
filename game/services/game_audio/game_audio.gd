extends Node

const MAIN_HALL := "res://maps/main_hall/main_hall.tscn"
const MUSIC_PATH := "res://shared_assets/audio/GameMusic_ForestTheme_24.mp3"
const DOOR_PATH := "res://shared_assets/audio/321086__benjaminnelan__open-door-1.wav"
const MUSIC_VOLUME_DB := -18.0
const EFFECTS_PATH := "res://shared_assets/audio/"
const FIREPLACE_TEXTURES := ["fireplace_lit.png", "fireplace_mahogany.png"]
const STEP_DISTANCE := 28.0
const WOOD_STEP_VOLUME_DB := -20.0
const SNOW_STEP_VOLUME_DB := WOOD_STEP_VOLUME_DB - 3.0
const WIND_VOLUME_DB := -12.0
const SILENT_DB := -65.0

var _music: AudioStreamPlayer
var _door: AudioStreamPlayer
var _footstep: AudioStreamPlayer
var _evidence: AudioStreamPlayer
var _day: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _wind_fade: Tween
var _wood_step: AudioStream
var _snow_steps: Array[AudioStream] = []
var _fireplace_stream: AudioStream
var _fireplaces: Array[AudioStreamPlayer2D] = []
var _audio_room: Room
var _in_snow := false
var _step_distance := 0.0
var _last_day_cue := 0
var _investigating := false
var _first_scene := true


func _ready() -> void:
	# Settings pauses gameplay while the mixer controls are open.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music.name = "InvestigationMusic"
	_music.bus = &"Master"
	_music.volume_db = MUSIC_VOLUME_DB
	add_child(_music)
	if ResourceLoader.exists(MUSIC_PATH, "AudioStreamMP3"):
		var track := load(MUSIC_PATH) as AudioStreamMP3
		if track != null:
			track.loop = true
			_music.stream = track

	_door = AudioStreamPlayer.new()
	_door.name = "DoorOpen"
	_door.bus = &"SFX"
	_door.stream = load(DOOR_PATH) as AudioStreamWAV
	add_child(_door)

	_wood_step = load(EFFECTS_PATH + "footstep-wood.wav")
	for index in range(1, 6):
		_snow_steps.append(load(EFFECTS_PATH + "footstep-snow-%d.wav" % index))
	_fireplace_stream = _load_loop("fireplace-loop.ogg")
	_footstep = _add_effect("Footstep", null, WOOD_STEP_VOLUME_DB)
	_footstep.process_mode = Node.PROCESS_MODE_PAUSABLE
	_evidence = _add_effect("EvidenceChime", load(EFFECTS_PATH + "evidence-chime.wav"), -12.0)
	_day = _add_effect("NewDayChime", load(EFFECTS_PATH + "new-day-chime.wav"), -15.0)
	_wind = _add_effect("SnowWind", _load_loop("snow-wind-loop.ogg"), SILENT_DB)

	RoomTransition.transition_started.connect(_on_transition_started)
	RoomTransition.transition_failed.connect(_on_transition_failed)
	get_tree().scene_changed.connect(_on_scene_changed)
	_on_scene_changed.call_deferred()


## Call when the intro hands off to gameplay or after Continue loads a saved room.
func begin_investigation() -> void:
	_investigating = true
	_play_music_in_room()
	_sync_room_audio(get_tree().current_scene as Room)


## Call before returning to a menu if it is shown without changing scenes.
func end_investigation() -> void:
	_investigating = false
	_music.stop()
	_door.stop()
	_evidence.stop()
	_day.stop()
	_last_day_cue = 0
	_sync_room_audio(null)


func play_door_open() -> void:
	_door.play()


## Receives real travel after collision resolution, in world pixels.
func update_footsteps(distance: float) -> void:
	if not _investigating or _audio_room == null or get_tree().paused or RoomTransition.is_busy() or distance <= 0.01:
		_step_distance = 0.0
		return
	_step_distance += distance
	if _step_distance < STEP_DISTANCE:
		return
	_step_distance = fmod(_step_distance, STEP_DISTANCE)
	_footstep.stream = _snow_steps.pick_random() if _in_snow else _wood_step
	_footstep.volume_db = SNOW_STEP_VOLUME_DB if _in_snow else WOOD_STEP_VOLUME_DB
	_footstep.pitch_scale = randf_range(0.94, 1.06)
	_footstep.play()


func play_evidence_discovery() -> void:
	_evidence.play()


## Notify once when a genuine day title first appears. The day readout and load paths are silent.
func play_new_day(day: int) -> void:
	if day <= _last_day_cue or day > 3:
		return
	_last_day_cue = day
	_day.play()


func _on_scene_changed() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if _first_scene:
		_first_scene = false
		# The project currently launches straight into the Main Hall for development.
		if scene.scene_file_path == MAIN_HALL \
				and ProjectSettings.get_setting("application/run/main_scene") == MAIN_HALL:
			begin_investigation()
			return

	if not scene is Room:
		end_investigation()
	elif _investigating:
		_sync_room_audio(scene)
		_play_music_in_room()


func _play_music_in_room() -> void:
	if _investigating and get_tree().current_scene is Room and _music.stream != null and not _music.playing:
		_music.play()


func _add_effect(player_name: String, stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.bus = &"SFX"
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player


func _load_loop(file_name: String) -> AudioStreamOggVorbis:
	var stream := load(EFFECTS_PATH + file_name) as AudioStreamOggVorbis
	stream.loop = true
	return stream


func _sync_room_audio(room: Room) -> void:
	if is_instance_valid(_audio_room) and room == _audio_room:
		return
	_audio_room = room
	_footstep.stop()
	_step_distance = 0.0
	_evidence.stop()
	for fireplace in _fireplaces:
		if is_instance_valid(fireplace):
			fireplace.stop()
			fireplace.queue_free()
	_fireplaces.clear()
	_in_snow = room != null and room.get_meta("room_key", "") == "snowy_backyard"
	if _in_snow:
		if not _wind.playing:
			_wind.volume_db = SILENT_DB
			_wind.play()
		_fade_wind(WIND_VOLUME_DB, 0.6)
	else:
		if _wind_fade:
			_wind_fade.kill()
		_wind.stop()
	if room != null:
		_add_fireplaces(room)


func _add_fireplaces(room: Room) -> void:
	for sprite: Sprite2D in room.find_children("Sprite", "Sprite2D"):
		if sprite.texture == null or sprite.texture.resource_path.get_file() not in FIREPLACE_TEXTURES:
			continue
		var emitter := AudioStreamPlayer2D.new()
		emitter.name = "FireplaceAmbience"
		emitter.stream = _fireplace_stream
		emitter.bus = &"SFX"
		emitter.volume_db = -3.74
		emitter.max_distance = 160.0
		emitter.attenuation = 0.7
		room.add_child(emitter)
		emitter.global_position = sprite.to_global(sprite.get_rect().get_center())
		emitter.play()
		_fireplaces.append(emitter)
	if not _fireplaces.is_empty():
		var player := room.get_tree().get_first_node_in_group("player")
		if player != null and not player.has_node("FireplaceListener"):
			var listener := AudioListener2D.new()
			listener.name = "FireplaceListener"
			player.add_child(listener)
			listener.make_current()


func _on_transition_started(_scene: String, _spawn: String) -> void:
	_footstep.stop()
	_step_distance = 0.0
	_evidence.stop()
	if _in_snow:
		_fade_wind(SILENT_DB, 0.22)


func _on_transition_failed() -> void:
	if _in_snow:
		_fade_wind(WIND_VOLUME_DB, 0.6)


func _fade_wind(target_db: float, duration: float) -> void:
	if _wind_fade:
		_wind_fade.kill()
	_wind_fade = create_tween()
	_wind_fade.tween_property(_wind, "volume_db", target_db, duration)
