extends Control

## Yes on the leave prompt. The overlay returns to the title screen, disconnecting first if log_out.
signal leave_requested(log_out: bool)

const LEAVE_QUESTION := "Return to the title screen? Unsaved progress will be lost."
const LOG_OUT_QUESTION := "Log out and return to the title screen? Unsaved progress will be lost."

@onready var master_slider: HSlider = %MasterVolumeSlider
@onready var sfx_slider: HSlider = %SFXVolumeSlider
@onready var restore_button: Button = %RestoreDefaultsButton
@onready var dev_console_button: Button = %DevConsoleButton
@onready var dialogue_speed_option: OptionButton = %DialogueSpeedOption
@onready var sfx_toggle: CheckBox = %SFXToggle
@onready var _master_percent: Label = %MasterPercent
@onready var _sfx_percent: Label = %SFXPercent
@onready var _scroll: ScrollContainer = %Scroll
@onready var _panel: PanelContainer = %Panel
@onready var _save_button: Button = %SaveGameButton
@onready var _save_confirmation: PanelContainer = %SaveConfirmation
@onready var _confirm_save: Button = %ConfirmSave
@onready var _cancel_save: Button = %CancelSave
@onready var _save_feedback: Label = %SaveFeedback
@onready var _log_out_button: Button = %LogOutButton
@onready var _quit_button: Button = %QuitGameButton
@onready var _leave_confirmation: PanelContainer = %LeaveConfirmation
@onready var _leave_question: Label = %LeaveQuestion
@onready var _confirm_leave: Button = %ConfirmLeave
@onready var _cancel_leave: Button = %CancelLeave

# Rooms show Save Game, Log Out and Quit to Title; the title screen only shows Quit Game.
var _in_game := false
var _leaving_to_log_out := false

func _ready() -> void:
	_save_button.pressed.connect(_request_save)
	_confirm_save.pressed.connect(_save_game)
	_cancel_save.pressed.connect(_dismiss_save_prompt)
	_log_out_button.pressed.connect(_request_leave.bind(true))
	_quit_button.pressed.connect(_quit_pressed)
	_confirm_leave.pressed.connect(func() -> void: leave_requested.emit(_leaving_to_log_out))
	_cancel_leave.pressed.connect(_dismiss_leave_prompt)
	visibility_changed.connect(_reset_save_controls)
	master_slider.value_changed.connect(func(_value: float) -> void: _apply_controls())
	sfx_slider.value_changed.connect(func(_value: float) -> void: _apply_controls())
	dialogue_speed_option.item_selected.connect(func(_index: int) -> void: _apply_controls())
	sfx_toggle.toggled.connect(func(_enabled: bool) -> void: _apply_controls())
	restore_button.pressed.connect(GameSettings.restore_defaults)
	GameSettings.changed.connect(_refresh_controls)
	_scroll.resized.connect(_fit_panel)
	_fit_panel()
	_refresh_controls()
	set_in_game(_in_game)


## Rooms pass true. Hides game-only controls on the title screen.
func set_in_game(in_game: bool) -> void:
	_in_game = in_game
	if not is_node_ready():
		return
	for control: Control in [_save_button, _log_out_button]:
		control.visible = in_game
	_quit_button.text = "Quit to Title" if in_game else "Quit Game"
	_reset_save_controls(true)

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

func _request_save() -> void:
	var reason := SaveGame.save_block_reason()
	if not reason.is_empty():
		_show_save_feedback(reason)
		return
	_save_feedback.hide()
	_save_button.disabled = true
	_save_confirmation.show()
	_cancel_save.grab_focus()
	_scroll.ensure_control_visible.call_deferred(_cancel_save)

func _dismiss_save_prompt() -> void:
	_save_confirmation.hide()
	_save_button.disabled = false
	_save_button.grab_focus()

func _save_game() -> void:
	var error := SaveGame.save_current_game()
	_dismiss_save_prompt()
	_show_save_feedback("Game saved." if error.is_empty() else error)

func _show_save_feedback(message: String) -> void:
	_save_feedback.text = message
	_save_feedback.show()
	_scroll.ensure_control_visible.call_deferred(_save_feedback)

func _quit_pressed() -> void:
	if _in_game:
		_request_leave(false)
	else:
		get_tree().quit()


func _request_leave(log_out: bool) -> void:
	_leaving_to_log_out = log_out
	_leave_question.text = LOG_OUT_QUESTION if log_out else LEAVE_QUESTION
	_leave_confirmation.show()
	_cancel_leave.grab_focus()
	_scroll.ensure_control_visible.call_deferred(_cancel_leave)


func _dismiss_leave_prompt() -> void:
	_leave_confirmation.hide()
	(_log_out_button if _leaving_to_log_out else _quit_button).grab_focus()


func _reset_save_controls(force := false) -> void:
	if force or not is_visible_in_tree():
		_save_confirmation.hide()
		_leave_confirmation.hide()
	var in_study_lesson := _in_game and is_visible_in_tree() and SaveGame.is_in_study_lesson()
	_save_button.disabled = in_study_lesson
	_save_feedback.visible = in_study_lesson
	if in_study_lesson:
		_save_feedback.text = SaveGame.save_block_reason()
