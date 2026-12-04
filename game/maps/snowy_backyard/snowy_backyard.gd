extends Room
## Teaches movement when the playthrough opens in the backyard.

const INTRO_STEP: StringName = &"investigation_intro"
const INTRO = preload("res://ui/tutorial/investigation_intro.tscn")
const HUD = preload("res://ui/tutorial/movement_guide.tscn")
const APPROACH_DISTANCE := 10.0
const DIRECTION_KEYS := {
	&"left": "← / A",
	&"up": "↑ / W",
	&"down": "↓ / S",
	&"right": "→ / D",
}

@onready var _kitchen_door: Door = $Doors/Door_D2
var _hud: CanvasLayer
var _marker: Node2D
var _key_guide: Label
var _title: Label
var _hint: Label
var _locked_doors: Array[Door] = []
var _use_touch_instructions := false
var _practicing_movement := false
var _ready_for_direction := true
var _practiced_directions: Array[StringName] = []
var _searching := false
var _pulse := 0.0

func _ready() -> void:
	super._ready()
	# Door arrivals are ordinary exploration. A direct load starts the opening lesson.
	if _player == null or RoomTransition.is_busy():
		return
	TutorialProgress.begin_tutorial()
	_player.set_controls_enabled(false)
	if has_node("TouchControls"):
		$TouchControls.set_enabled(false, &"movement_tutorial")
	for door: Door in $Doors.get_children():
		if not door.locked:
			door.locked = true
			_locked_doors.append(door)
	var intro := INTRO.instantiate()
	intro.layer = 30
	_use_touch_instructions = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if OS.is_debug_build() and "--preview-touch-tutorial" in OS.get_cmdline_user_args():
		_use_touch_instructions = true
	if _use_touch_instructions:
		intro.pages[1] = PackedStringArray(["How to walk", "Drag the on-screen joystick to walk. Release it to stop."])
	intro.completed.connect(_on_intro_completed)
	add_child(intro)

func _on_intro_completed() -> void:
	_hud = HUD.instantiate()
	add_child(_hud)
	_key_guide = _hud.get_node("Margin/Content/MoveCue")
	_title = _hud.get_node("Margin/Content/Title")
	_hint = _hud.get_node("Margin/Content/Hint")
	if _use_touch_instructions:
		_hint.text = "Drag the joystick left, up, down, and right, one direction at a time. Release it between directions."
	_marker = Node2D.new()
	_marker.position = _door_marker()
	_marker.z_index = 25
	_marker.draw.connect(_draw_door_marker)
	add_child(_marker)
	_update_key_guide()
	_practicing_movement = true
	_player.set_controls_enabled(true)

func _update_key_guide() -> void:
	var labels := PackedStringArray()
	for direction: StringName in DIRECTION_KEYS:
		var check := "  ✓" if _practiced_directions.has(direction) else ""
		var label: String = String(direction).capitalize() if _use_touch_instructions else DIRECTION_KEYS[direction]
		labels.append("[ %s%s ]" % [label, check])
	_key_guide.text = "    ".join(labels)

func _check_direction_practice() -> void:
	var pressed: StringName = &""
	for direction: StringName in DIRECTION_KEYS:
		if not Input.is_action_pressed(direction):
			continue
		if pressed != &"":
			_ready_for_direction = false
			return
		pressed = direction
	if pressed == &"":
		_ready_for_direction = true
		return
	if not _ready_for_direction:
		return
	_ready_for_direction = false
	if _practiced_directions.has(pressed):
		return
	_practiced_directions.append(pressed)
	_update_key_guide()
	if _practiced_directions.size() == DIRECTION_KEYS.size():
		_practicing_movement = false
		_searching = true
		_key_guide.hide()
		_title.text = "Walk to the kitchen door"
		_hint.text = "Follow the gold arrow near you to the ring by the kitchen door. Walk through the door to enter the manor."

func _physics_process(delta: float) -> void:
	if _practicing_movement:
		_check_direction_practice()
	if not _searching:
		return
	_pulse += delta
	_marker.queue_redraw()
	# Give the marker its own step, even if key practice ended next to the door.
	if not _ready_for_direction:
		_ready_for_direction = not Input.is_action_pressed("left")
		return
	if Input.is_action_pressed("left") and _player.position.distance_to(_door_marker()) <= APPROACH_DISTANCE:
		_searching = false
		for door in _locked_doors:
			door.locked = false
		_locked_doors.clear()
		_hud.queue_free()
		_marker.queue_free()
		if has_node("TouchControls"):
			$TouchControls.set_enabled(true, &"movement_tutorial")
		TutorialProgress.complete_step(INTRO_STEP)
		TutorialProgress.leave_tutorial()

func _door_marker() -> Vector2:
	# Stand just outside the kitchen doorway, on the same path used to enter it.
	return _kitchen_door.position + Vector2(_kitchen_door.trigger_size.x + 8.0, _kitchen_door.trigger_size.y / 2.0)

func _draw_door_marker() -> void:
	if not _searching:
		return
	var color := Color("f3d17c")
	var radius := 10.0 + 1.5 * sin(_pulse * 4.0)
	_marker.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, color, 1.0, true)
	var player_center := _marker.to_local(_player.global_position) + Vector2(0, -10)
	var direction := -player_center.normalized()
	if direction.is_zero_approx():
		direction = Vector2.LEFT
	var center := player_center + direction * 18.0
	var side := direction.orthogonal()
	var tip := center + direction * 8.0
	var base := center + direction * 2.0
	var tail := center - direction * 7.0
	var outline := Color("302631")
	var head := PackedVector2Array([tip, base + side * 4.0, base - side * 4.0])
	_marker.draw_line(tail, base, outline, 4.0, true)
	_marker.draw_line(tail, base, color, 2.0, true)
	_marker.draw_colored_polygon(head, color)
	head.append(tip)
	_marker.draw_polyline(head, outline, 1.0, true)
