extends Node
## Local device tutorial preferences; independent of case saves/authentication.
signal step_completed(step: StringName)
signal study_lesson_finished
signal progress_reset

var _completed: Dictionary = {}
var _case_clue_reviews: Dictionary[StringName, bool] = {}
var _case_clue_discoveries: Dictionary[StringName, bool] = {}
var has_finished_intro := false
var tutorial_in_progress := false
var resume_study_lesson := false
var storage_path := "user://tutorial_progress.cfg"

func _ready() -> void:
	EvidenceState.discoveries_reset.connect(_reset_case_lessons)
	var config := ConfigFile.new()
	if config.load(storage_path) == OK:
		for step in config.get_value("tutorial", "completed_steps", []):
			_completed[StringName(step)] = true
		has_finished_intro = bool(config.get_value("tutorial", "finished_intro", false))
		tutorial_in_progress = bool(config.get_value("tutorial", "in_progress", false))
		if bool(config.get_value("tutorial", "current_intro_completed", has_finished_intro and not tutorial_in_progress)):
			_completed[&"investigation_intro"] = true

func begin_tutorial() -> void:
	tutorial_in_progress = true
	reset_progress()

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
	_reset_case_lessons()
	_save_preferences()
	progress_reset.emit()

func clear_step(step: StringName) -> void:
	_completed.erase(step)
	_save_preferences()

## Case-local teaching state survives rooms, independently of journal unread state.
func record_clue_discovery(clue_id: StringName) -> void:
	if _case_clue_discoveries.has(clue_id):
		return
	_case_clue_discoveries[clue_id] = true
	step_completed.emit(StringName("clue_discovery:" + String(clue_id)))

func has_acknowledged_clue(clue_id: StringName) -> bool:
	return _case_clue_reviews.has(clue_id)

func acknowledge_clue(clue_id: StringName) -> bool:
	if has_acknowledged_clue(clue_id) or not EvidenceState.is_discovered(clue_id) or EvidenceState.is_unread(clue_id):
		return false
	_case_clue_reviews[clue_id] = true
	step_completed.emit(StringName("clue_review:" + String(clue_id)))
	return true

func finish_study_lesson() -> void:
	resume_study_lesson = false
	study_lesson_finished.emit()


func _reset_case_lessons() -> void:
	resume_study_lesson = false
	_case_clue_reviews.clear()
	_case_clue_discoveries.clear()
