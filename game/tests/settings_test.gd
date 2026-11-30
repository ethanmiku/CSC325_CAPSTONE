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
	var overlay := room.get_node("SettingsOverlay")
	var button: Button = overlay.get_node("SettingsButton")
	var menu = overlay.get_node("SettingsMenu")
	var sfx_bus := AudioServer.get_bus_index("SFX")
	if sfx_bus == -1:
		_check(false, "The project has an SFX bus")
		get_tree().quit(1)
		return

	button.pressed.emit()
	_check(menu.visible and get_tree().paused, "Settings opens and pauses gameplay")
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
	button.pressed.emit()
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
	button.pressed.emit()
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
	dialogue.open("Suspect")
	await dialogue.show_reply("The letter was on the desk.")
	dialogue._process(0.2)
	var body: Label = dialogue.get_node("Panel/Margin/VBox/Body")
	_check(body.visible_characters == 6, "Dialogue reveals text at 30 characters per second after reset")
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
	get_tree().quit(1 if _failures else 0)

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
	else:
		_failures += 1
		print("FAIL ", message)
