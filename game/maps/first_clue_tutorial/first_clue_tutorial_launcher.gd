extends Node
## Keeps the direct Godot playtest entry point while loading the actual room.

func _ready() -> void:
	_open_study.call_deferred()


func _open_study() -> void:
	TutorialProgress.resume_study_lesson = true
	get_tree().change_scene_to_file(RoomTransition.GRAND_STUDY)
