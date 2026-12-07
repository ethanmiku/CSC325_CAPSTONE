extends Control

@onready var master_slider: HSlider = %MasterVolumeSlider
@onready var sfx_slider: HSlider = %SFXVolumeSlider
@onready var test_button: Button = %TestSoundButton
@onready var test_sfx_player: AudioStreamPlayer = $TestSFXPlayer
@onready var restore_button: Button = %RestoreDefaultsButton
@onready var dev_console_button: Button = %DevConsoleButton
@onready var dialogue_speed_option: OptionButton = %DialogueSpeedOption
@onready var sfx_toggle: CheckBox = %SFXToggle
@onready var _master_percent: Label = %MasterPercent
@onready var _sfx_percent: Label = %SFXPercent
@onready var _scroll: ScrollContainer = %Scroll
@onready var _panel: PanelContainer = %Panel

func _ready() -> void:
	master_slider.value_changed.connect(func(_value: float) -> void: _apply_controls())
	sfx_slider.value_changed.connect(func(_value: float) -> void: _apply_controls())
	dialogue_speed_option.item_selected.connect(func(_index: int) -> void: _apply_controls())
	sfx_toggle.toggled.connect(func(_enabled: bool) -> void: _apply_controls())
	test_button.pressed.connect(func() -> void: test_sfx_player.play())
	restore_button.pressed.connect(GameSettings.restore_defaults)
	GameSettings.changed.connect(_refresh_controls)
	_scroll.resized.connect(_fit_panel)
	_fit_panel()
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
	_master_percent.text = "%d%%" % roundi(GameSettings.master_volume)
	_sfx_percent.text = "%d%%" % roundi(GameSettings.sfx_volume)

func _fit_panel() -> void:
	# Reserve room for the scrollbar and keep the frame at a readable desktop width.
	_panel.custom_minimum_size.x = clampf(_scroll.size.x - 20.0, 0.0, 520.0)
