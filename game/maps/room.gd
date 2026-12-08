# Base script for every room scene. When the room loads it puts the player on the spawn point
# the last door asked for (or default_spawn on a fresh start), and keeps the camera at the same
# pixel scale in the rooms it follows the player through. In static_camera rooms the camera
# stays centred on the room and shows all of it.
#
# Expects: the room size in tiles as the "size_tiles" metadata on the root node, Marker2D spawn
# points under SpawnPoints (with optional "facing" metadata), and a Player instance somewhere
# in the scene.
extends Node2D
class_name Room

### Variables ###
const TILE_PX = 16
# How many world pixels tall the view is, whatever the screen size
const VIEW_HEIGHT_PX = 180.0
const SETTINGS_OVERLAY = preload("res://ui/settings_menu/settings_overlay.tscn")
const EVIDENCE_INTERACTOR = preload("res://entities/player/interactor.tscn")
const EVIDENCE_DISPLAY = preload("res://ui/evidence_display/evidence_display.tscn")
const INTERACTION_BUTTON = preload("res://ui/interaction_button/interaction_button.tscn")
const ARTHUR = preload("res://entities/arthur_graves/arthur.tscn")
const ARTHUR_LATER_LOCATIONS := {
	2: {"room": "res://maps/kitchen/kitchen.tscn", "position": Vector2(120, 75)},
	3: {"room": "res://maps/grand_study/grand_study.tscn", "position": Vector2(240, 239)},
}
const CLARA = preload("res://entities/clara_blackwood/clara.tscn")
const CLARA_BEDROOM := "res://maps/clara_bedroom/clara_bedroom.tscn"
const CLARA_BEDROOM_POSITION := Vector2(88, 111)
const LIBRARY_STUDY := "res://maps/library_study/library_study.tscn"
const CLARA_LIBRARY_POSITION := Vector2(280, 119)
const BENEDICT = preload("res://entities/benedict_saintclair/benedict.tscn")
const VICTOR = preload("res://entities/victor_cain/victor.tscn")
const MAIN_HALL := "res://maps/main_hall/main_hall.tscn"
const EVE = preload("res://entities/eve_appleton/eve.tscn")
const EVE_ROOM := "res://maps/dining_room/dining_room.tscn"
const EVE_POSITION := Vector2(56, 127)

@export var default_spawn := "start"
# True in rooms small enough to show whole: the camera sits on the room's centre instead of
# following the player
@export var static_camera := false

var _player: Node2D
var _camera: Camera2D

### Functions ###
func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		push_warning("%s: no player in the scene" % name)
		return
	_camera = _player.get_node_or_null("Camera2D")
	var settings_overlay := SETTINGS_OVERLAY.instantiate()
	settings_overlay.dev_console_enabled = true
	settings_overlay.in_game = true
	add_child(settings_overlay)
	_place_player()
	if _camera:
		get_viewport().size_changed.connect(_fit_camera)
		_fit_camera()
		_camera.reset_smoothing()
	_setup_evidence_interaction(settings_overlay.get_node("SettingsButton") as Control)
	_place_arthur()
	_place_clara()
	_place_visiting_suspect()
	_place_eve()
	var location := preload("res://ui/current_location/current_location.gd").new()
	location.name = "CurrentLocationDisplay"
	location.room = self
	add_child(location)
	if get_meta("room_key", "") == "grand_study" and TutorialProgress.resume_study_lesson:
		var lesson := preload("res://maps/first_clue_tutorial/first_clue_tutorial.gd").new()
		lesson.name = "FirstClueTutorial"
		add_child(lesson)

func _place_eve() -> void:
	if scene_file_path != EVE_ROOM or $Entities.has_node("Eve"):
		return
	var eve := EVE.instantiate() as Node2D
	eve.position = EVE_POSITION
	$Entities.add_child(eve)


func _place_visiting_suspect() -> void:
	var suspect: Node2D
	match scene_file_path:
		LIBRARY_STUDY:
			suspect = BENEDICT.instantiate()
			suspect.position = Vector2(168, 85)
		MAIN_HALL:
			suspect = VICTOR.instantiate()
			suspect.position = Vector2(64, 80)
		_:
			return
	$Entities.add_child(suspect)


func _place_clara() -> void:
	var in_library := CaseProgression.current_day() == 2
	var room_path := LIBRARY_STUDY if in_library else CLARA_BEDROOM
	if scene_file_path != room_path:
		return
	var clara := CLARA.instantiate() as Node2D
	clara.position = CLARA_LIBRARY_POSITION if in_library else CLARA_BEDROOM_POSITION
	$Entities.add_child(clara)

func _place_arthur() -> void:
	var day := CaseProgression.current_day()
	if day > 1:
		var location: Dictionary = ARTHUR_LATER_LOCATIONS.get(day, {})
		if scene_file_path == location.get("room", ""):
			var arthur := ARTHUR.instantiate() as Node2D
			arthur.position = location["position"]
			$Entities.add_child(arthur)
		return
	var slots := get_node_or_null("NpcSlots")
	if slots == null:
		return
	for slot in slots.get_children():
		if slot is Marker2D and slot.get_meta("who", "") == "Arthur Graves":
			var entities := $Entities as Node2D
			var arthur := ARTHUR.instantiate() as Node2D
			arthur.position = entities.to_local(slot.global_position)
			entities.add_child(arthur)
			return

func _setup_evidence_interaction(settings_button: Control) -> void:
	var button := get_node_or_null("InteractionButton") as InteractionButton
	if button == null:
		button = INTERACTION_BUTTON.instantiate()
		add_child(button)
	var interactor: EvidenceInteractor = EVIDENCE_INTERACTOR.instantiate()
	add_child(interactor)
	var display: EvidenceDisplay = EVIDENCE_DISPLAY.instantiate()
	display.interactor = interactor
	display.journal_header = settings_button
	add_child(display)
	interactor.bind_controls(_player as CharacterBody2D, button, get_node_or_null("TouchControls") as TouchControls)

# The room's size in pixels, walls included
func get_room_size() -> Vector2:
	var tiles: Vector2i = get_meta("size_tiles", Vector2i(20, 16))
	return Vector2(tiles * TILE_PX)

# Returns the spawn marker the player should start on: the one the last door named,
# otherwise default_spawn
func get_spawn_marker() -> Marker2D:
	var spawn_name := RoomTransition.take_pending_spawn()
	if spawn_name.is_empty():
		spawn_name = default_spawn
	var marker := get_node_or_null("SpawnPoints/" + spawn_name) as Marker2D
	if marker == null:
		push_warning("%s: no spawn point named '%s', using '%s'" % [name, spawn_name, default_spawn])
		marker = get_node_or_null("SpawnPoints/" + default_spawn) as Marker2D
	return marker

func _place_player() -> void:
	var marker := get_spawn_marker()
	if marker == null:
		return
	_player.global_position = marker.global_position
	_player.face(str(marker.get_meta("facing", "down")).to_lower())

# Follow rooms: zooms so the view is VIEW_HEIGHT_PX world pixels tall and leaves the camera on
# the player. Static rooms: zooms out just enough to show the whole room and holds the camera
# on the room's centre
func _fit_camera() -> void:
	var view_size := get_viewport().get_visible_rect().size
	# A top-level camera ignores the player it is a child of, so it stays where it is put
	_camera.top_level = static_camera
	if not static_camera:
		var zoom := maxf(1.0, view_size.y / VIEW_HEIGHT_PX)
		_camera.zoom = Vector2(zoom, zoom)
		_camera.position = Vector2.ZERO
		return

	var room := get_room_size()
	var fit := minf(view_size.y / maxf(VIEW_HEIGHT_PX, room.y), view_size.x / room.x)
	_camera.zoom = Vector2(fit, fit)
	_camera.global_position = to_global(room / 2.0)
