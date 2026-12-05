extends Room
## Entry point for the first investigation after the murder reveal.

const WATCH = preload("res://entities/evidence/blackwood_manor/broken_pocket_watch.tres")
const GOLD := Color("f3d17c")

@onready var _watch: EvidenceObject = $PracticeWatch
@onready var _prompt_panel: PanelContainer = $Tutorial/Prompt
@onready var _prompt: Label = $Tutorial/Prompt/Margin/Label

var _collected := false
var _can_inspect_watch := false
var _marker_time := 0.0


func _ready() -> void:
	super._ready()
	_watch.draw.connect(_draw_watch)
	EvidenceState.evidence_discovered.connect(_on_evidence_discovered)
	_collected = EvidenceState.is_discovered(WATCH.evidence_id)
	_prompt_panel.visible = not _collected


func _on_evidence_discovered(evidence: EvidenceData) -> void:
	if _collected or evidence.evidence_id != WATCH.evidence_id:
		return
	_collected = true
	_prompt.text = "Watch collected. It has been added to Clues."
	_watch.queue_redraw()



func _physics_process(delta: float) -> void:
	if _collected:
		return
	var player := _player as CharacterBody2D
	_can_inspect_watch = player.get_interact_target() == _watch
	_prompt.text = "Select ! (Interact) to inspect the watch." if _can_inspect_watch else "Follow the gold arrow to the broken watch on the study floor."
	_marker_time += delta
	_watch.queue_redraw()


func _draw_watch() -> void:
	_watch.draw_circle(Vector2.ZERO, 4.0, Color("302631"))
	_watch.draw_arc(Vector2.ZERO, 3.0, 0.0, TAU, 16, GOLD, 1.0, true)
	_watch.draw_line(Vector2.ZERO, Vector2(1, -2), GOLD, 1.0, true)
	if not _collected:
		var radius := 9.0 + 1.5 * sin(_marker_time * 4.0)
		_watch.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, GOLD, 1.0, true)
		if not _can_inspect_watch:
			_draw_direction_arrow()


func _draw_direction_arrow() -> void:
	var player_center := _watch.to_local(_player.global_position) + Vector2(0, -10)
	var direction := -player_center.normalized()
	if direction.is_zero_approx():
		return
	var center := player_center + direction * 18.0
	var side := direction.orthogonal()
	var tip := center + direction * 8.0
	var base := center + direction * 2.0
	var tail := center - direction * 7.0
	var outline := Color("302631")
	var head := PackedVector2Array([tip, base + side * 4.0, base - side * 4.0])
	_watch.draw_line(tail, base, outline, 4.0, true)
	_watch.draw_line(tail, base, GOLD, 2.0, true)
	_watch.draw_colored_polygon(head, GOLD)
	head.append(tip)
	_watch.draw_polyline(head, outline, 1.0, true)
