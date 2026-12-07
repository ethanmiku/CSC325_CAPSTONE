extends CanvasLayer
## Explains the production Guest Room sleep flow; never advances gameplay itself.

signal lesson_finished

var completed := false
var _active := false
var _message: Label
var _reset_version := 0
var _route_day := 0
var _route_marker
var _panel: PanelContainer
var _scene_links: Dictionary = {}
var _available_doors: Array[Door] = []
var _route_door: Door
const GUEST_ROOM := "res://maps/guest_room/guest_room.tscn"
const TIRED := "You're feeling tired. Sleep to begin the next investigation day and discover new clues. "


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 25
	var panel := PanelContainer.new()
	_panel = panel
	panel.name = "DayProgressionHint"
	var style := StyleBoxFlat.new()
	style.bg_color = Color("21191cf5")
	style.border_color = Color("f3d17c")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -260
	panel.offset_right = 260
	panel.offset_top = 70
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	_message = Label.new()
	_message.custom_minimum_size = Vector2(500, 0)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_color_override("font_color", Color("f3d17c"))
	_message.add_theme_font_size_override("font_size", 16)
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_message)
	CaseProgression.day_changed.connect(_on_day_changed)
	EvidenceState.evidence_discovered.connect(_on_evidence_discovered)
	EvidenceState.discoveries_reset.connect(_refresh)
	TutorialProgress.progress_reset.connect(_reset)
	TutorialProgress.study_lesson_finished.connect(begin)
	get_tree().scene_changed.connect(_refresh)
	hide()


func begin() -> void:
	if completed or _active:
		return
	_active = true
	if CaseProgression.current_day() >= 2:
		_on_day_changed(CaseProgression.current_day())
	else:
		_refresh()


func _on_evidence_discovered(_evidence: EvidenceData) -> void:
	if _ready_for_sleep():
		_route_day = CaseProgression.current_day()
		if not completed:
			_active = true
	_refresh()

func _ready_for_sleep() -> bool:
	return (not TutorialProgress.resume_study_lesson
		and DayProgression.requirements.REQUIRED_CLUES.has(CaseProgression.current_day())
		and DayProgression.requirements.missing_count() == 0)

func _refresh() -> void:
	if _ready_for_sleep():
		_route_day = CaseProgression.current_day()
	elif _route_day != 0:
		_clear_route()
	if _route_day > 0:
		_update_route()
		return
	visible = _active and get_tree().current_scene is Room
	if not _active or completed:
		return
	var remaining: int = DayProgression.requirements.missing_count()
	_message.text = "Day %d: %d required clue(s) remain. Find today's clues before sleeping. Trying Sleep early shows what remains. When ready, go to the ground-floor Guest Room bed." % [CaseProgression.current_day(), remaining]

func _process(_delta: float) -> void:
	var width := minf(560, get_viewport().get_visible_rect().size.x - 24)
	_panel.offset_left = -width * 0.5
	_panel.offset_right = width * 0.5
	_message.custom_minimum_size.x = maxf(100, width - 28)
	var story_panel: PanelContainer = DayProgression.get_node("StoryEvents").panel
	_panel.offset_top = story_panel.get_rect().end.y + 8.0 if story_panel.visible else 70.0
	if _route_day > 0:
		_update_route()

func _update_route() -> void:
	var room := get_tree().current_scene as Room
	if room == null or not _ready_for_sleep() or CaseProgression.current_day() != _route_day:
		if not _ready_for_sleep():
			_clear_route()
		visible = false
		return
	if not is_instance_valid(_route_marker) or _route_marker.get_parent() != room:
		if is_instance_valid(_route_marker):
			_route_marker.queue_free()
		_route_marker = preload("res://ui/tutorial/sleep_route_marker.gd").new()
		_route_marker.name = "SleepRouteMarker"
		_route_marker.player = room.get_node("Entities/Player")
		room.add_child(_route_marker)
	var blocked := get_tree().paused or RoomTransition.is_busy()
	var display := room.get_node_or_null("EvidenceDisplay") as EvidenceDisplay
	if display != null:
		blocked = blocked or display.journal.panel.visible
	visible = not blocked
	_route_marker.visible = not blocked
	if room.scene_file_path == GUEST_ROOM:
		var bed := room.get_node("Entities/BD/Body/Shape") as CollisionShape2D
		_route_marker.target_position = bed.global_position
		_route_marker.bed_target = true
		_message.text = TIRED + "Select Sleep at the Guest Room bed and confirm, or choose Keep investigating to stay on this day."
	else:
		var door := _next_door(room)
		_route_marker.visible = not blocked and door != null
		if door != null:
			_route_marker.target_position = door.global_position + door.trigger_size * 0.5
			_route_marker.bed_target = false
			_message.text = TIRED + "Follow the gold arrow to your bed in the Guest Room."
		else:
			_message.text = TIRED + "Go to your bed in the ground-floor Guest Room to rest."

func _next_door(room: Room) -> Door:
	var available: Array[Door] = []
	for node in room.get_node("Doors").get_children():
		if node is Door and not node.locked:
			available.append(node)
	if available == _available_doors:
		return _route_door

	_available_doors = available
	_route_door = null
	var distance := 100000
	for door in available:
		var steps := _distance_to_guest(door.target_scene)
		if steps >= 0 and steps < distance:
			distance = steps
			_route_door = door
	return _route_door

func _distance_to_guest(start: String) -> int:
	var queue: Array = [[start, 0]]
	var visited := {}
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		var path: String = item[0]
		var steps: int = item[1]
		if path == GUEST_ROOM:
			return steps
		if visited.has(path):
			continue
		visited[path] = true
		for neighbor in _links_for(path):
			queue.append([neighbor, steps + 1])
	return -1

func _links_for(path: String) -> Array:
	if _scene_links.has(path):
		return _scene_links[path]
	var links: Array = []
	var packed := load(path) as PackedScene
	if packed != null:
		var scene := packed.get_state()
		for i in scene.get_node_count():
			var target := ""
			var locked := false
			for j in scene.get_node_property_count(i):
				match scene.get_node_property_name(i, j):
					&"target_scene": target = scene.get_node_property_value(i, j)
					&"locked": locked = scene.get_node_property_value(i, j)
			if not target.is_empty() and not locked:
				links.append(target)
	_scene_links[path] = links
	return links

func _clear_route() -> void:
	_route_day = 0
	_available_doors.clear()
	_route_door = null
	hide()
	if is_instance_valid(_route_marker):
		_route_marker.queue_free()
	_route_marker = null


func _on_day_changed(day: int) -> void:
	_clear_route()
	if not _active or completed or day < 2:
		return
	completed = true
	_message.text = "Day %d has begun! Confirming Sleep at the Guest Room bed advanced the investigation. Watch the day counter and continue investigating for new evidence." % day
	visible = get_tree().current_scene is Room
	var version := _reset_version
	var timer := get_tree().create_timer(5.0)
	# Do not hide a newly started guide if the case was reset during this message.
	timer.timeout.connect(func():
		if completed and version == _reset_version:
			_active = false
			if _route_day == 0:
				hide()
			TutorialProgress.complete_step(&"day_progression")
			lesson_finished.emit())


## Explicit lesson reset for a coordinated new-game flow; clearing evidence alone does not rewind the day.
func _reset() -> void:
	_clear_route()
	_reset_version += 1
	_active = false
	completed = false
	hide()
