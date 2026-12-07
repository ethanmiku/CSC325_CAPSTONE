extends Node

const DIALOGUE = preload("res://ui/dialogue_box/dialogue_box.tscn")

var _failures := 0

func _ready() -> void:
	# Keep the test alive while the gameplay overlay pauses or replaces the room.
	get_tree().current_scene = null
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://maps/main_hall/main_hall.tscn")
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
	_check_leave_prompt(menu)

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
	_check_dev_console(overlay, touch_controls)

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
	_check_title_menu()

	# Log Out confirms, then disconnects and returns to the title screen with gameplay unpaused.
	GameAuth._receive_token({"access_token": "s".repeat(43), "expires_in_seconds": 60, "account_id": "settings-test"})
	next_menu.get_node("%LogOutButton").pressed.emit()
	next_menu.get_node("%ConfirmLeave").pressed.emit()
	_check(GameAuth.access_token().is_empty() and GameAuth.account_id().is_empty() and not get_tree().paused,
		"Log Out disconnects and unpauses before leaving")
	await RoomTransition.transition_finished
	var title_path: String = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	_check(title_path == "res://ui/main_screen/main_screen_preview.tscn", "Log Out returns to the title screen, got %s" % title_path)
	GameAudio.end_investigation()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(1 if _failures else 0)


## In a room: Quit to Title and Log Out ask first, and No keeps the player in Settings.
func _check_leave_prompt(menu: Control) -> void:
	var quit_button: Button = menu.get_node("%QuitGameButton")
	var log_out: Button = menu.get_node("%LogOutButton")
	var prompt: Control = menu.get_node("%LeaveConfirmation")
	var question: Label = menu.get_node("%LeaveQuestion")
	_check(quit_button.text == "Quit to Title" and not quit_button.disabled
		and log_out.visible and not log_out.disabled and menu.get_node("%SaveGameButton").visible,
		"Room Settings shows Save Game, Log Out and Quit to Title")
	quit_button.pressed.emit()
	_check(prompt.is_visible_in_tree() and question.text.begins_with("Return to the title screen?"),
		"Quit to Title asks before leaving")
	menu.get_node("%CancelLeave").pressed.emit()
	_check(not prompt.visible and get_tree().paused, "No stays in Settings")
	log_out.pressed.emit()
	_check(prompt.is_visible_in_tree() and question.text.begins_with("Log out"), "Log Out asks before leaving")
	menu.get_node("%CancelLeave").pressed.emit()
	_check(not prompt.visible and get_tree().paused and get_tree().current_scene is Room,
		"No on Log Out keeps Settings open in the room")


## The title screen's overlay hides game-only controls and quits the app instead.
func _check_title_menu() -> void:
	var overlay: CanvasLayer = load("res://ui/settings_menu/settings_overlay.tscn").instantiate()
	add_child(overlay)
	var menu = overlay.get_node("SettingsMenu")
	_check(not menu.get_node("%SaveGameButton").visible and not menu.get_node("%LogOutButton").visible
		and menu.get_node("%QuitGameButton").text == "Quit Game",
		"Title Settings hides Save Game and Log Out and offers Quit Game")
	overlay.free()

func _check_dev_console(overlay: CanvasLayer, touch_controls: TouchControls) -> void:
	var original_url := GameAuth.backend_url()
	# Exercise the UI with simulated responses and keep any request on loopback.
	GameAuth._base_url = "http://127.0.0.1:1"
	GameAuth._receive_token({"access_token": "a".repeat(43), "expires_in_seconds": 30})
	var settings_button: Button = overlay.get_node("SettingsButton")
	var menu = overlay.get_node("SettingsMenu")
	var console: PanelContainer = overlay.get_node("DevConsolePanel")
	settings_button.pressed.emit()
	_check(not menu.dev_console_button.visible, "Settings keeps the console hidden before access is confirmed")
	DevConsole._capability_http.cancel_request()
	DevConsole._capability_completed(
		HTTPRequest.RESULT_SUCCESS, 200, [], '{"dev_console":true}'.to_utf8_buffer()
	)
	_check(menu.dev_console_button.visible, "The developer sees the console entry in room Settings")
	menu.dev_console_button.pressed.emit()
	_check(console.visible and overlay.is_open() and get_tree().paused and not touch_controls.visible,
		"The console keeps gameplay paused and touch controls hidden")

	var input: LineEdit = console.get_node("%Message")
	input.text = "Draft a clue."
	input.text_submitted.emit(input.text)
	_check(DevConsole.pending and not input.editable, "Submitting a prompt waits for Claude")
	DevConsole._chat_http.cancel_request()
	DevConsole._chat_completed(
		HTTPRequest.RESULT_SUCCESS, 200, [], '{"reply":"Try the letter."}'.to_utf8_buffer()
	)
	_check(console.get_node("%Transcript").text.contains("Try the letter.") and input.text.is_empty(),
		"The response is added to the transcript and the input is cleared")
	console.get_node("%NewChat").pressed.emit()
	_check(DevConsole.history.is_empty() and console.get_node("%Transcript").text.is_empty(),
		"New Chat clears the conversation")

	var back := InputEventAction.new()
	back.action = "ui_cancel"
	back.pressed = true
	overlay._unhandled_input(back)
	_check(menu.visible and not console.visible and get_tree().paused,
		"Escape returns to Settings while the room stays paused")
	menu.dev_console_button.pressed.emit()
	input.text = "Draft another clue."
	input.text_submitted.emit(input.text)
	DevConsole._chat_http.cancel_request()
	DevConsole._chat_completed(HTTPRequest.RESULT_SUCCESS, 403, [], PackedByteArray())
	_check(menu.visible and not console.visible and not menu.dev_console_button.visible
		and input.text.is_empty() and not GameAuth.access_token().is_empty(),
		"Removing developer access closes the console and keeps the player signed in")
	settings_button.pressed.emit()
	_check(not get_tree().paused and touch_controls.visible, "Closing Settings resumes exploration")
	GameAuth.disconnect_account()
	GameAuth._base_url = original_url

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
