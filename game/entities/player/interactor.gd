class_name EvidenceInteractor
extends Node
## Completes an investigation on the evidence object selected by the player's ray.

signal investigation_completed(title: String, description: String, already_discovered: bool)
signal display_open_changed(is_open: bool)

@export var show_unavailable_button := false

var is_display_open: bool = false
var _player: CharacterBody2D
var _button: InteractionButton
var _touch_controls: TouchControls


func bind_controls(player: CharacterBody2D, button: InteractionButton, touch_controls: TouchControls = null) -> void:
	_player = player
	_button = button
	_touch_controls = touch_controls
	_button.pressed.connect(investigate)
	_update_button()


func _physics_process(_delta: float) -> void:
	_update_button()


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


func _update_button() -> void:
	if not is_instance_valid(_button):
		return
	var available := _evidence_target() != null
	_button.set_available(available)
	_button.set_shown(available or (show_unavailable_button and _can_use_controls()))


func investigate() -> bool:
	# Recheck the existing ray at press time in case the player just turned or moved.
	var selected := _evidence_target(true)
	if selected == null:
		return false
	# Signal listeners may immediately remove the world object. Keep the resource
	# and display text before notifying listeners, and don't read the node again.
	var evidence := selected.evidence
	var title := selected.object_name
	var description := "No useful evidence was found."
	if evidence != null:
		title = evidence.evidence_name
		description = evidence.description
	var already_discovered := false
	_set_display_open(true)
	if evidence != null:
		var state := get_node("/root/EvidenceState")
		already_discovered = not state.discover(evidence)
		if not already_discovered:
			GameAudio.play_evidence_discovery()
	investigation_completed.emit(title, description, already_discovered)
	return true


func dismiss() -> void:
	_set_display_open(false)


## Acquires the same display lock for the journal without selecting a clue.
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
