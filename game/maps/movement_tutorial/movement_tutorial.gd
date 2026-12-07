extends Room
## Main Hall movement lesson; ordinary room scenes remain exploration-only.

const INTRO_LOCK: StringName = &"movement_tutorial"
const INTRO_STEP: StringName = &"investigation_intro"
const INTRO = preload("res://ui/tutorial/investigation_intro.tscn")
const HUD = preload("res://ui/tutorial/movement_guide.tscn")
const DIRECTION_KEYS := {
	&"left": "← / A",
	&"up": "↑ / W",
	&"down": "↓ / S",
	&"right": "→ / D",
}

var _settings_button: Button
var _clues: EvidenceDisplay
@onready var _destination_door: Door = $Doors/Door_D2
var _hud: CanvasLayer
var _marker: Node2D
var _key_guide: Label
var _title: Label
var _hint: Label
var _locked_doors: Array[Door] = []
var _use_touch_instructions := false
var _practicing_movement := false
var _ready_for_door := true
var _practiced_directions: Array[StringName] = []
var _searching := false
var _pulse := 0.0
var _touch_hint: Panel
var _touch_hint_pulse: Tween

func _ready() -> void:
	super._ready()
	# Door arrivals are ordinary exploration. A direct load starts the opening lesson.
	if _player == null or RoomTransition.is_busy():
		return
	TutorialProgress.begin_tutorial()
	_clues = $EvidenceDisplay
	_settings_button = $SettingsOverlay/SettingsButton
	_clues.journal.hide()
	_settings_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 12)
	_player.set_controls_enabled(false, INTRO_LOCK)
	if has_node("TouchControls"):
		$TouchControls.set_enabled(false, INTRO_LOCK)
	for door: Door in $Doors.get_children():
		if not door.locked:
			door.locked = true
			_locked_doors.append(door)
	var intro := INTRO.instantiate()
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
		_hint.text = "Drag the joystick to try all four directions. Moving diagonally checks off both directions."
	_marker = Node2D.new()
	_marker.position = _door_marker()
	_marker.z_index = 25
	_marker.draw.connect(_draw_door_marker)
	add_child(_marker)
	_update_key_guide()
	_practicing_movement = true
	_player.set_controls_enabled(true, INTRO_LOCK)
	if has_node("TouchControls"):
		$TouchControls.set_enabled(true, INTRO_LOCK)
		if _use_touch_instructions:
			_show_touch_hint()

func _show_touch_hint() -> void:
	_touch_hint = Panel.new()
	_touch_hint.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_touch_hint.name = "TouchHint"
	_touch_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.78, 0.32, 0.12)
	style.border_color = Color("d5af69")
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	_touch_hint.add_theme_stylebox_override("panel", style)
	_hud.add_child(_touch_hint)
	_hud.move_child(_touch_hint, 0)

	var label := Label.new()
	label.text = "Drag here to move"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", Color("ffebc6"))
	label.add_theme_color_override("font_outline_color", Color("302631"))
	label.add_theme_constant_override("outline_size", 6)
	_touch_hint.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	get_viewport().size_changed.connect(_layout_touch_hint)
	_hud.get_node("Margin").resized.connect(_layout_touch_hint)
	_layout_touch_hint()
	_touch_hint_pulse = _touch_hint.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_touch_hint_pulse.tween_property(_touch_hint, "modulate:a", 0.45, 0.8)
	_touch_hint_pulse.tween_property(_touch_hint, "modulate:a", 1.0, 0.8)

func _layout_touch_hint() -> void:
	if not is_instance_valid(_touch_hint):
		return
	var joystick: Control = $TouchControls/VirtualJoystick
	var guide: Control = _hud.get_node("Margin")
	var available := get_viewport().get_visible_rect()
	var top := guide.get_global_rect().end.y + 12.0
	available.size.y = maxf(0.0, available.end.y - top)
	available.position.y = top
	var bounds := available.intersection(joystick.get_global_rect()).grow(-8.0)
	_touch_hint.visible = bounds.size.x > 0.0 and bounds.size.y > 0.0
	_touch_hint.position = bounds.position
	_touch_hint.size = bounds.size.max(Vector2.ZERO)

func _fade_touch_hint() -> void:
	if not is_instance_valid(_touch_hint) or not _touch_hint_pulse.is_running():
		return
	_touch_hint_pulse.kill()
	var fade := _touch_hint.create_tween()
	fade.tween_property(_touch_hint, "modulate:a", 0.0, 0.35)
	fade.tween_callback(_touch_hint.queue_free)

func _update_key_guide() -> void:
	var labels := PackedStringArray()
	for direction: StringName in DIRECTION_KEYS:
		var check := "  ✓" if _practiced_directions.has(direction) else ""
		var label: String = String(direction).capitalize() if _use_touch_instructions else DIRECTION_KEYS[direction]
		labels.append("[ %s%s ]" % [label, check])
	_key_guide.text = "    ".join(labels)

func _check_direction_practice() -> void:
	var movement := Input.get_vector("left", "right", "up", "down")
	var directions: Array[StringName] = []
	if not is_zero_approx(movement.x):
		directions.append(&"left" if movement.x < 0.0 else &"right")
	if not is_zero_approx(movement.y):
		directions.append(&"up" if movement.y < 0.0 else &"down")

	var previous_count := _practiced_directions.size()
	for direction in directions:
		if not _practiced_directions.has(direction):
			_practiced_directions.append(direction)
	if _practiced_directions.size() == previous_count:
		return
	_fade_touch_hint()
	_update_key_guide()
	if _practiced_directions.size() == DIRECTION_KEYS.size():
		_practicing_movement = false
		_ready_for_door = not Input.is_action_pressed(_destination_door.enter_direction)
		_searching = true
		_key_guide.hide()
		_title.text = "Walk to the Guest Room door"
		_hint.text = "Follow the gold arrow near you to the ring by the Guest Room door on the left. Walk through it to finish movement practice."

func _physics_process(delta: float) -> void:
	if _practicing_movement:
		_check_direction_practice()
	if not _searching:
		return
	_pulse += delta
	_marker.queue_redraw()
	# Give the marker its own step, even if direction practice ended next to the door.
	if not _ready_for_door:
		_ready_for_door = not Input.is_action_pressed(_destination_door.enter_direction)
		return
	if Input.get_vector("left", "right", "up", "down").dot(Door.DIRECTIONS[_destination_door.enter_direction]) > 0.5 and _at_destination():
		_searching = false
		for door in _locked_doors:
			door.locked = false
		_locked_doors.clear()
		_hud.queue_free()
		_clues.journal.show()
		_settings_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 12)
		_marker.queue_free()
		TutorialProgress.complete_step(INTRO_STEP)
		TutorialProgress.leave_tutorial()

func _at_destination() -> bool:
	# Use the same doorway width and collision overlap as the production door.
	var approach := _destination_door.get_node("Approach") as Area2D
	return approach.overlaps_body(_player)

func _door_marker() -> Vector2:
	# Mark the room side of the actual doorway, using its authored orientation.
	var into: Vector2 = Door.DIRECTIONS[_destination_door.enter_direction]
	var half_depth := _destination_door.trigger_size.dot(into.abs()) * 0.5
	return _destination_door.position + _destination_door.trigger_size * 0.5 - into * (half_depth + 8.0)

func _draw_door_marker() -> void:
	if not _searching:
		return
	var color := Color("d5af69")
	var radius := 10.0 + 1.5 * sin(_pulse * 4.0)
	_marker.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color("302631"), 3.5, true)
	_marker.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, color, 1.5, true)
	var player_position := _marker.to_local(_player.global_position)
	# The pointer is 32px long including its offset; do not draw it past the goal.
	if _at_destination() or player_position.length() <= 34.0:
		return
	var player_center := player_position + Vector2(0, -12)
	var direction := -player_position.normalized()
	# One solid silhouette keeps the head and shaft joined at every angle.
	var center := player_center + direction * (24.0 + sin(_pulse * 3.0) * 1.0)
	_marker.draw_set_transform(center, direction.angle())
	var silhouette := PackedVector2Array([
		Vector2(-10, -2.5), Vector2(-1, -2.5), Vector2(-1, -6),
		Vector2(8, 0), Vector2(-1, 6), Vector2(-1, 2.5), Vector2(-10, 2.5),
	])
	_marker.draw_colored_polygon(silhouette, Color("d5af69"))
	var edge := silhouette.duplicate()
	edge.append(silhouette[0])
	_marker.draw_polyline(edge, Color("302631"), 2.0, false)
	# Cream top edge and bronze underside give the small pointer a clear bevel.
	_marker.draw_colored_polygon(PackedVector2Array([
		Vector2(-8, -1.25), Vector2(0, -1.25), Vector2(0, -3.5),
		Vector2(5, 0), Vector2(-8, 0),
	]), Color("ffe6a0"))
	_marker.draw_colored_polygon(PackedVector2Array([
		Vector2(-8, 0.75), Vector2(0, 0.75), Vector2(0, 3.5), Vector2(5, 0),
	]), Color("a46c29"))
	_marker.draw_set_transform(Vector2.ZERO)
