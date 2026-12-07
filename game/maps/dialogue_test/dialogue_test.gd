# NPC conversation playtest with Arthur and Clara.
extends Node2D

const KEY_RECOVERY_CODES := ["api_key_missing", "api_key_unreadable", "api_key_rejected"]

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
	_interact_button.set_available(
		not GameAuth.access_token().is_empty() and not _dialogue_box.is_open()
		and _player.get_interact_target() != null
	)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and not event.is_echo() and not _dialogue_box.is_open():
		_interact()

func _interact() -> void:
	if _dialogue_box.is_open() or GameAuth.access_token().is_empty():
		return
	var target: Node = _player.get_interact_target()
	if target == null:
		return
	_npc_id = target.get_meta("npc_id")
	_player.set_controls_enabled(false)
	_touch_controls.set_enabled(false)
	_interact_button.set_shown(false)
	_dialogue_box.open(target.name)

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
