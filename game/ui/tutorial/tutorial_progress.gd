extends Node
## Local device tutorial preferences; independent of case saves/authentication.
signal step_completed(step: StringName)

var _completed: Dictionary = {}
var has_finished_intro := false
var tutorial_in_progress := false
var storage_path := "user://tutorial_progress.cfg"

func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(storage_path) == OK:
		for step in config.get_value("tutorial", "completed_steps", []):
			_completed[StringName(step)] = true
		has_finished_intro = bool(config.get_value("tutorial", "finished_intro", false))
		tutorial_in_progress = bool(config.get_value("tutorial", "in_progress", false))
		if bool(config.get_value("tutorial", "current_intro_completed", has_finished_intro and not tutorial_in_progress)):
			_completed[&"investigation_intro"] = true

func begin_tutorial() -> void:
	reset_progress()
	tutorial_in_progress = true
	_save_preferences()

func leave_tutorial() -> void:
	tutorial_in_progress = false
	_save_preferences()

func _save_preferences() -> void:
	var config := ConfigFile.new()
	config.set_value("tutorial", "completed_steps", _completed.keys())
	config.set_value("tutorial", "finished_intro", has_finished_intro)
	config.set_value("tutorial", "in_progress", tutorial_in_progress)
	config.set_value("tutorial", "current_intro_completed", is_completed(&"investigation_intro"))
	var result := config.save(storage_path)
	if result != OK:
		push_warning("Tutorial preferences could not be saved: %s" % error_string(result))

func is_completed(step: StringName) -> bool:
	return _completed.has(step)

func complete_step(step: StringName) -> void:
	if is_completed(step):
		return
	_completed[step] = true
	if step == &"investigation_intro":
		has_finished_intro = true
	_save_preferences()
	step_completed.emit(step)

func reset_progress() -> void:
	_completed.clear()

func clear_step(step: StringName) -> void:
	_completed.erase(step)
	_save_preferences()
