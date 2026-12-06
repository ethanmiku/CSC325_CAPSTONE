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
	# One solid silhouette keeps the head and shaft joined at every angle.
	var center := origin + direction * (24.0 + sin(_time * 3.0) * 1.0)
	draw_set_transform(center, direction.angle())
	var silhouette := PackedVector2Array([
		Vector2(-10, -2.5), Vector2(-1, -2.5), Vector2(-1, -6),
		Vector2(8, 0), Vector2(-1, 6), Vector2(-1, 2.5), Vector2(-10, 2.5),
	])
	var shadow := PackedVector2Array()
	for point in silhouette:
		shadow.append(point + Vector2(0, 1.5))
	draw_colored_polygon(shadow, Color("19121be0"))
	draw_colored_polygon(silhouette, Color("d5a640"))
	var edge := silhouette.duplicate()
	edge.append(silhouette[0])
	draw_polyline(edge, dark, 2.0, false)
	# Cream top edge and bronze underside give the small pointer a clear bevel.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8, -1.25), Vector2(0, -1.25), Vector2(0, -3.5),
		Vector2(5, 0), Vector2(-8, 0),
	]), Color("ffe6a0"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8, 0.75), Vector2(0, 0.75), Vector2(0, 3.5), Vector2(5, 0),
	]), Color("a46c29"))
	draw_set_transform(Vector2.ZERO)
