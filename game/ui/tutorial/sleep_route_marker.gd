extends Node2D
## A tutorial-only world marker. It never moves the player or activates doors.
var player: Node2D
var target_position := Vector2.ZERO
var bed_target := false
var _time := 0.0

func _ready() -> void:
	z_index = 95
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(player):
		return
	var gold := Color("f3d17c")
	var dark := Color("302631")
	var target := to_local(target_position)
	var radius := (20.0 if bed_target else 10.0) + sin(_time * 4) * 1.5
	draw_arc(target, radius, 0, TAU, 48, dark, 3.5, true)
	draw_arc(target, radius, 0, TAU, 48, gold, 1.5, true)
	var origin := to_local(player.global_position) + Vector2(0, -12)
	if origin.distance_to(target) < 15:
		return
	var direction := (target - origin).normalized()
	var side := direction.orthogonal()
	var tail := origin + direction * 13
	var tip := origin + direction * 29
	draw_line(tail, tip - direction * 5, dark, 5, true)
	draw_line(tail, tip - direction * 5, gold, 2, true)
	draw_colored_polygon(PackedVector2Array([tip, tip - direction * 9 + side * 5, tip - direction * 9 - side * 5]), gold)
