# NPC conversation playtest with Arthur and Clara.
extends Node2D

const KEY_RECOVERY_CODES := ["api_key_missing", "api_key_unreadable", "api_key_rejected"]
const ARTHUR_ID := "butler"
const ArthurDayDialogue = preload("res://entities/arthur_graves/arthur_day_dialogue.gd")

@onready var _player = $Player
@onready var _touch_controls: TouchControls = $TouchControls
@onready var _interact_button: InteractionButton = $InteractionButton
@onready var _dialogue_box: DialogueBox = $DialogueBox
@onready var _account_status: Label = %AccountStatus
@onready var _account_code: Label = %AccountCode
@onready var _account_action: Button = %AccountAction
@onready var _open_browser: Button = %OpenBrowser
@onready var _manage_api_keys: Button = %ManageAPIKeys

var _npc_id := ""

func _ready() -> void:
	_interact_button.pressed.connect(_interact)
	_dialogue_box.question_submitted.connect(_ask_question)
	_dialogue_box.closed.connect(_close_conversation)
	_dialogue_box.scripted_line_finished.connect(_finish_arthur_greeting)
	GameAuth.status_changed.connect(_update_account_panel)
	GameAuth.approval_ready.connect(_open_link_in_browser)
	_account_action.pressed.connect(_account_action_pressed)
	_open_browser.pressed.connect(GameAuth.open_approval_page)
	_manage_api_keys.pressed.connect(_open_account_page)
	_update_account_panel()

func _open_link_in_browser() -> void:
	GameAuth.open_approval_page()

func _open_account_page() -> void:
	if OS.shell_open(GameAuth.account_page_url()) != OK:
		_dialogue_box.show_error("Could not open the account page. Select Manage API keys to try again.")

func _physics_process(_delta: float) -> void:
	_interact_button.set_available(_conversation_target() != null)

func _unhandled_input(event: InputEvent) -> void:
	if _dialogue_box.is_open() or event.is_echo():
		return
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_N:
		_advance_demo_day()
	elif event.is_action_pressed("ui_accept"):
		_interact()

func _advance_demo_day() -> void:
	if CaseProgression.current_day() != 1:
		return
	for clue in CaseProgression.CLUES:
		if clue.available_from_day == 1:
			EvidenceState.discover(clue)
	if DayProgression.state.end_day(1):
		print("Dialogue playtest advanced to Day 2.")

func _conversation_target(refresh: bool = false) -> Node:
	if _dialogue_box.is_open():
		return null
	var target: Node = _player.get_interact_target(refresh)
	if target != null and (target.get_meta("npc_id", "") == ARTHUR_ID or not GameAuth.access_token().is_empty()):
		return target
	return null

func _interact() -> void:
	var target := _conversation_target(true)
	if target == null:
		return
	_npc_id = target.get_meta("npc_id")
	_player.set_controls_enabled(false)
	_touch_controls.set_enabled(false)
	_interact_button.set_shown(false)
	if _npc_id == ARTHUR_ID:
		_dialogue_box.show_scripted_line(target.name, _arthur_greeting())
		return
	_dialogue_box.open(target.name)

func _finish_arthur_greeting() -> void:
	if GameAuth.access_token().is_empty():
		_dialogue_box.close()
	else:
		_dialogue_box.open($Arthur.name)

func _arthur_greeting() -> String:
	return ArthurDayDialogue.greeting_for_day(
		CaseProgression.current_day(),
		EvidenceState.is_discovered(ArthurDayDialogue.POCKET_WATCH_ID),
	)

func _ask_question(question: String) -> void:
	_dialogue_box.show_loading()
	_manage_api_keys.hide()
	_account_action.disabled = true
	var result := await ClaudeDialogue.send_message(_npc_id, question)
	_account_action.disabled = false
	if result.ok:
		_dialogue_box.show_reply(result.reply)
	elif result.code in KEY_RECOVERY_CODES:
		_manage_api_keys.show()
		_dialogue_box.show_error("Use Manage API keys to save a working key, then press Send again.")
	else:
		_dialogue_box.show_error(result.message)

func _update_account_panel() -> void:
	_account_status.text = GameAuth.status_message
	_account_code.visible = not GameAuth.confirmation_code.is_empty()
	_account_code.text = GameAuth.confirmation_code
	_open_browser.visible = _account_code.visible
	if GameAuth.is_connecting():
		_account_action.text = "Cancel"
	elif not GameAuth.access_token().is_empty():
		_account_action.text = "Disconnect"
	else:
		_account_action.text = "Connect account"
		_manage_api_keys.hide()

func _account_action_pressed() -> void:
	if _dialogue_box.is_open():
		_dialogue_box.close()
	if GameAuth.is_connecting() or not GameAuth.access_token().is_empty():
		GameAuth.disconnect_account()
	else:
		GameAuth.start_link()

func _close_conversation() -> void:
	_npc_id = ""
	_manage_api_keys.hide()
	_player.set_controls_enabled(true)
	_touch_controls.set_enabled(true)
	_interact_button.set_shown(true)
