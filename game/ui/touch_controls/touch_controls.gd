# Shows on-screen touch controls when the left side of the screen is clicked/touched
extends CanvasLayer
class_name TouchControls

# This should be left set to true to show the joystick on desktop
@export var force_show_joystick := true

# Whether the joystick is always drawn or only appears while being touched
@export var joystick_visibility_mode: VirtualJoystick.VisibilityMode = VirtualJoystick.VISIBILITY_WHEN_TOUCHED:
	set(value):
		joystick_visibility_mode = value
		if is_node_ready():
			_joystick.visibility_mode = value

@onready var _joystick: VirtualJoystick = $VirtualJoystick
var _disabled_by: Dictionary[StringName, bool] = {}

func _ready() -> void:
	# RoomTransition looks the controls up by group to stop them driving input mid-fade
	add_to_group("touch_controls")
	_joystick.visibility_mode = joystick_visibility_mode
	visible = force_show_joystick or DisplayServer.is_touchscreen_available()

func set_enabled(enabled: bool, owner: StringName = &"gameplay") -> void:
	if enabled:
		_disabled_by.erase(owner)
	else:
		_disabled_by[owner] = true
	var show_controls := _disabled_by.is_empty() and (force_show_joystick or DisplayServer.is_touchscreen_available())
	if visible and not show_controls:
		# A release can be swallowed by an overlay. Start the next interaction
		# with a fresh joystick so it cannot retain the old touch index.
		var replacement := _joystick.duplicate() as VirtualJoystick
		remove_child(_joystick)
		_joystick.queue_free()
		_joystick = replacement
		add_child(_joystick)
	visible = show_controls
