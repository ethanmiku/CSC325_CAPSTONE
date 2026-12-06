extends Node

const DIALOGUE = preload("res://ui/dialogue_box/dialogue_box.tscn")

var _failures := 0

func _ready() -> void:
	# Keep the test alive while the gameplay overlay pauses or replaces the room.
	get_tree().current_scene = null
	await get_tree().process_frame
	get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await get_tree().scene_changed
	var room := get_tree().current_scene
	var touch_controls: TouchControls = room.get_node("TouchControls")
	var overlay := room.get_node("SettingsOverlay")
	var button: Button = overlay.get_node("SettingsButton")
	var menu = overlay.get_node("SettingsMenu")
	var sfx_bus := AudioServer.get_bus_index("SFX")
	if sfx_bus == -1:
		_check(false, "The project has an SFX bus")
		get_tree().quit(1)
		return

	_check(touch_controls.visible, "Touch controls are visible during gameplay")
	var joystick: Control = touch_controls.get_node("VirtualJoystick")
	var touch_area := joystick.get_global_rect().intersection(get_viewport().get_visible_rect())
	var touch_start := touch_area.position + touch_area.size * 0.25
	_drag_joystick(touch_start)
	_check(Input.is_action_pressed("right"), "A joystick drag starts movement")
	button.pressed.emit()
	_check(menu.visible and get_tree().paused, "Settings opens and pauses gameplay")
	_check(not touch_controls.visible, "Settings hides the touch controls")
	_check(not Input.is_action_pressed("right"), "Opening Settings clears held movement")
	_send_touch(0, touch_start + Vector2(100, 0), false)
	menu.master_slider.value = 40
	menu.sfx_slider.value = 25
	menu.sfx_toggle.button_pressed = false
	menu.dialogue_speed_option.select(2)
	menu.dialogue_speed_option.item_selected.emit(2)
	_check(
		menu.get_node("%MasterPercent").text == "40%" and menu.get_node("%SFXPercent").text == "25%",
		"Volume percentages follow the sliders"
	)
	_check(
		is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.4)
		and is_equal_approx(AudioServer.get_bus_volume_linear(sfx_bus), 0.25)
		and AudioServer.is_bus_mute(sfx_bus)
		and GameSettings.dialogue_characters_per_second() > 30.0,
		"Changing the controls applies non-default settings"
	)
	button.pressed.emit()
	_check(touch_controls.visible, "Closing Settings restores touch controls")
	_drag_joystick(touch_start, 1)
	_check(Input.is_action_pressed("right"), "A new touch can move after Settings closes")
	_send_touch(1, touch_start + Vector2(100, 0), false)
	_check(not Input.is_action_pressed("right"), "Releasing the new touch stops movement")
	touch_controls.set_enabled(false)
	button.pressed.emit()
	touch_controls.set_enabled(true)
	_check(not touch_controls.visible, "Gameplay cannot show touch controls while Settings is open")
	_check(
		menu.master_slider.value == 40 and menu.sfx_slider.value == 25
		and not menu.sfx_toggle.button_pressed and menu.dialogue_speed_option.selected == 2,
		"Reopening the overlay still shows the changes"
	)
	_check(
		menu.test_button.text == "Preview Sound" and menu.test_sfx_player.bus == &"SFX",
		"Preview Sound keeps its existing SFX routing"
	)
	menu.test_button.pressed.emit()
	_check(menu.test_sfx_player.playing, "Preview Sound starts the existing clip")

	menu.restore_button.pressed.emit()
	_check(
		GameSettings.master_volume == 100 and GameSettings.sfx_volume == 100
		and GameSettings.sfx_enabled and GameSettings.dialogue_speed == 1,
		"Restore Defaults resets all four shared settings"
	)
	_check(
		menu.master_slider.value == 100 and menu.sfx_slider.value == 100
		and menu.sfx_toggle.button_pressed and menu.dialogue_speed_option.selected == 1,
		"Settings immediately displays all four default values"
	)
	_check(
		menu.get_node("%MasterPercent").text == "100%" and menu.get_node("%SFXPercent").text == "100%",
		"Restore Defaults refreshes both volume percentages"
	)

	# A second reset must repair the mixer even when the controls already show defaults.
	AudioServer.set_bus_volume_linear(0, 0.4)
	AudioServer.set_bus_volume_linear(sfx_bus, 0.25)
	AudioServer.set_bus_mute(sfx_bus, true)
	menu.restore_button.pressed.emit()
	touch_controls.set_enabled(false)
	button.pressed.emit()
	_check(not touch_controls.visible, "Closing Settings preserves an existing gameplay disable")
	touch_controls.set_enabled(true)
	_check(touch_controls.visible, "Touch controls return when gameplay enables them")
	_check(
		not menu.visible and not get_tree().paused
		and is_equal_approx(AudioServer.get_bus_volume_linear(0), 1.0)
		and is_equal_approx(AudioServer.get_bus_volume_linear(sfx_bus), 1.0)
		and not AudioServer.is_bus_mute(sfx_bus),
		"Returning to gameplay resumes the room with the default audio settings"
	)

	var dialogue: DialogueBox = DIALOGUE.instantiate()
	add_child(dialogue)
	dialogue.set_process(false)
	await dialogue.show_scripted_line("", "A scripted line.")
	dialogue.advance()
	dialogue.advance()
	dialogue.open("Suspect")
	var question: LineEdit = dialogue.get_node("Panel/Margin/VBox/QuestionRow/Question")
	var close_button: Button = dialogue.get_node("Panel/Margin/VBox/Actions/Close")
	var speaker: Label = dialogue.get_node("Panel/Margin/VBox/Speaker")
	_check(question.has_focus() and close_button.visible and speaker.visible
		and speaker.text == "Suspect", "NPC dialogue restores the interview controls")
	dialogue.question_submitted.connect(func(text: String) -> void:
		_check(text == "Where were you?", "NPC dialogue submits a trimmed question")
		dialogue.show_loading()
	)
	question.text_submitted.emit("  Where were you?  ")
	_check(not question.is_visible_in_tree() and close_button.disabled,
		"NPC dialogue hides input and disables Close while awaiting a reply")
	await dialogue.show_reply("The letter was on the desk.")
	dialogue._process(0.2)
	var body: Label = dialogue.get_node("Panel/Margin/VBox/Body")
	_check(body.visible_characters == 6, "Dialogue reveals text at 30 characters per second after reset")
	dialogue.advance()
	dialogue.advance()
	_check(question.has_focus() and not close_button.disabled,
		"NPC dialogue returns to question input after the reply")
	dialogue.show_error("The reply could not be loaded.")
	_check(question.has_focus() and body.text == "The reply could not be loaded.",
		"NPC dialogue shows a provider error and allows another question")
	close_button.pressed.emit()
	_check(not dialogue.is_open(), "NPC dialogue can close normally")
	dialogue.queue_free()

	RoomTransition.go_to("res://maps/upstairs_hallway/upstairs_hallway.tscn", "from_main_hall")
	await RoomTransition.transition_finished
	var next_overlay := get_tree().current_scene.get_node("SettingsOverlay")
	next_overlay.get_node("SettingsButton").pressed.emit()
	var next_menu = next_overlay.get_node("SettingsMenu")
	_check(
		next_menu.master_slider.value == 100 and next_menu.sfx_slider.value == 100
		and next_menu.sfx_toggle.button_pressed and next_menu.dialogue_speed_option.selected == 1,
		"A new room and menu instance show the restored defaults"
	)
	next_overlay.get_node("SettingsButton").pressed.emit()
	GameAudio.end_investigation()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(1 if _failures else 0)

func _drag_joystick(start: Vector2, index: int = 0) -> void:
	_send_touch(index, start, true)
	var drag := InputEventScreenDrag.new()
	drag.index = index
	drag.position = start + Vector2(100, 0)
	drag.relative = Vector2(100, 0)
	get_viewport().push_input(drag, true)

func _send_touch(index: int, position: Vector2, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.position = position
	touch.pressed = pressed
	get_viewport().push_input(touch, true)

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
	else:
		_failures += 1
		print("FAIL ", message)
