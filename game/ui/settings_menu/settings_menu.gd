extends Control

@onready var master_slider: HSlider = $VBoxContainer/MasterVolumeSlider
@onready var sfx_slider: HSlider = $VBoxContainer/SFXVolumeSlider
@onready var test_button: Button = $VBoxContainer/TestSoundButton
@onready var test_sfx_player: AudioStreamPlayer = $TestSFXPlayer
@onready var restore_button: Button = $VBoxContainer/RestoreDefaultsButton
@onready var dialogue_speed_option: OptionButton = $VBoxContainer/DialogueSpeedOption
@onready var sfx_toggle: CheckBox = $VBoxContainer/SFXToggle

func _ready() -> void:
	master_slider.value_changed.connect(func(_value: float) -> void: _apply_controls())
	sfx_slider.value_changed.connect(func(_value: float) -> void: _apply_controls())
	dialogue_speed_option.item_selected.connect(func(_index: int) -> void: _apply_controls())
	sfx_toggle.toggled.connect(func(_enabled: bool) -> void: _apply_controls())
	test_button.pressed.connect(func() -> void: test_sfx_player.play())
	restore_button.pressed.connect(GameSettings.restore_defaults)
	GameSettings.changed.connect(_refresh_controls)
	_refresh_controls()

func _apply_controls() -> void:
	GameSettings.apply_settings(
		master_slider.value, sfx_slider.value, sfx_toggle.button_pressed, dialogue_speed_option.selected
	)

func _refresh_controls() -> void:
	master_slider.set_value_no_signal(GameSettings.master_volume)
	sfx_slider.set_value_no_signal(GameSettings.sfx_volume)
	sfx_toggle.set_pressed_no_signal(GameSettings.sfx_enabled)
	dialogue_speed_option.select(GameSettings.dialogue_speed)
