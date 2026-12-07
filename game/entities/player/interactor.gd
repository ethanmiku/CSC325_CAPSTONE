class_name EvidenceInteractor
extends Node
## Handles room interactions selected by the player's ray.

signal clue_found(player: CharacterBody2D)
signal display_open_changed(is_open: bool)

const ARTHUR_ID := "butler"
const ARTHUR_NAME := "Arthur Graves"
const ARTHUR_DAY_DIALOGUE = preload("res://entities/arthur_graves/arthur_day_dialogue.gd")
const DIALOGUE_BOX = preload("res://ui/dialogue_box/dialogue_box.tscn")

@export var show_unavailable_button := false

var is_display_open: bool = false
var _player: CharacterBody2D
var _button: InteractionButton
var _touch_controls: TouchControls
var _dialogue: DialogueBox


func bind_controls(player: CharacterBody2D, button: InteractionButton, touch_controls: TouchControls = null) -> void:
	_player = player
	_button = button
	_touch_controls = touch_controls
	_button.pressed.connect(_interact)
	_update_button()


func _physics_process(_delta: float) -> void:
	_update_button()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_echo() and event.is_action_pressed("ui_accept") and _arthur_target(true) != null:
		get_viewport().set_input_as_handled()
		_open_arthur_dialogue()


func _exit_tree() -> void:
	if is_display_open:
		dismiss()


func _can_use_controls() -> bool:
	return not is_display_open and not RoomTransition.is_busy() and is_instance_valid(_player)


func _evidence_target(refresh: bool = false) -> EvidenceObject:
	if not _can_use_controls():
		return null
	var target := _player.get_interact_target(refresh) as EvidenceObject
	return target if target != null and target.can_investigate() else null


func _arthur_target(refresh: bool = false) -> Node:
	if not _can_use_controls():
		return null
	var target: Node = _player.get_interact_target(refresh)
	return target if target != null and target.get_meta("npc_id", "") == ARTHUR_ID else null


func _update_button() -> void:
	if not is_instance_valid(_button):
		return
	var available := _evidence_target() != null or _arthur_target() != null
	_button.set_available(available)
	_button.set_shown(available or (show_unavailable_button and _can_use_controls()))


func _interact() -> void:
	if _arthur_target(true) != null:
		_open_arthur_dialogue()
	else:
		investigate()


func _open_arthur_dialogue() -> void:
	if not try_open_display():
		return
	if not is_instance_valid(_dialogue):
		_dialogue = DIALOGUE_BOX.instantiate()
		add_child(_dialogue)
		_dialogue.scripted_line_finished.connect(_finish_arthur_greeting)
		_dialogue.question_submitted.connect(_ask_arthur)
		_dialogue.closed.connect(dismiss)
	var greeting := ARTHUR_DAY_DIALOGUE.greeting_for_day(
		CaseProgression.current_day(),
		EvidenceState.is_discovered(ARTHUR_DAY_DIALOGUE.POCKET_WATCH_ID),
	)
	_dialogue.show_scripted_line(ARTHUR_NAME, greeting)


func _finish_arthur_greeting() -> void:
	if GameAuth.access_token().is_empty():
		_dialogue.close()
	else:
		_dialogue.open(ARTHUR_NAME)


func _ask_arthur(question: String) -> void:
	_dialogue.show_loading()
	var result := await ClaudeDialogue.send_message(ARTHUR_ID, question)
	if result.ok:
		_dialogue.show_reply(result.reply)
	else:
		_dialogue.show_error(result.message)


func investigate() -> bool:
	# Recheck the existing ray at press time in case the player just turned or moved.
	var selected := _evidence_target(true)
	if selected == null:
		return false
	# Discovery listeners may immediately remove the world object.
	var evidence := selected.evidence
	if evidence != null and EvidenceState.discover(evidence) and is_instance_valid(_player):
		GameAudio.play_evidence_discovery()
		clue_found.emit(_player)
	return true


func dismiss() -> void:
	_set_display_open(false)


## Acquires the display lock for the journal or a conversation.
func try_open_display() -> bool:
	if not _can_use_controls():
		return false
	_set_display_open(true)
	return true


func _set_display_open(value: bool) -> void:
	if is_display_open == value:
		return
	is_display_open = value
	var controls_enabled := not value and not RoomTransition.is_busy()
	if is_instance_valid(_player) and _player.is_inside_tree():
		_player.set_controls_enabled(controls_enabled)
	if is_instance_valid(_touch_controls) and _touch_controls.is_inside_tree():
		_touch_controls.set_enabled(controls_enabled)
	_update_button()
	display_open_changed.emit(value)
