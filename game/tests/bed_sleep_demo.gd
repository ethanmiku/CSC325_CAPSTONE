extends Node
## Isolated manual test. No simulated completion is wired into production.
func _ready() -> void:
    get_tree().current_scene = null
    var layer := CanvasLayer.new()
    layer.layer = 30
    add_child(layer)
    var panel := VBoxContainer.new()
    panel.position = Vector2(20, 20)
    layer.add_child(panel)
    var label := Label.new()
    label.text = "DEVELOPMENT TEST — simulated activities only"
    panel.add_child(label)
    var complete := Button.new()
    complete.text = "Simulate today's activities complete"
    panel.add_child(complete)
    complete.pressed.connect(_simulate_discoveries)
    get_tree().change_scene_to_file.call_deferred("res://maps/guest_room/guest_room.tscn")
    await get_tree().scene_changed
    get_tree().get_first_node_in_group("player").position = Vector2(48, 91)


func _simulate_discoveries() -> void:
    for id in DayProgression.requirements.REQUIRED_CLUES.get(DayProgression.state.current_day, []):
        var filename: String = String(id).trim_prefix("blackwood_")
        EvidenceState.discover(load("res://entities/evidence/blackwood_manor/%s.tres" % filename))
