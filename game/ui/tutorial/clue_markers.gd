extends Node2D
## Tutorial-only guidance. Discovery state controls first-time visibility.

const GOLD := Color("f3d17c")
var clues: Array[EvidenceObject] = []
var player: CharacterBody2D
var _time := 0.0

func _ready() -> void:
    z_index = 90

func _process(delta: float) -> void:
    _time += delta
    queue_redraw()

func pending_clues() -> Array[EvidenceObject]:
    var pending: Array[EvidenceObject] = []
    for clue in clues:
        if is_instance_valid(clue) and clue.is_visible_in_tree() and clue.evidence != null and not EvidenceState.is_discovered(clue.evidence.evidence_id):
            pending.append(clue)
    return pending

func _draw() -> void:
    var pending := pending_clues()
    var nearest: EvidenceObject
    var distance := INF
    for clue in pending:
        var art := clue.get_node_or_null("ClueArt") as Sprite2D
        var center := to_local(clue.global_position)
        var radius := 10.0
        if art != null and art.texture != null:
            center = to_local(art.to_global(art.get_rect().get_center()))
            var art_size := art.get_rect().size * art.scale.abs()
            radius = maxf(art_size.x, art_size.y) * 0.5 + 3.0
        radius += 1.5 * sin(_time * 4.0)
        draw_arc(center, radius, 0.0, TAU, 48, Color("302631"), 3.5, true)
        draw_arc(center, radius, 0.0, TAU, 48, GOLD, 1.5, true)
        if is_instance_valid(player):
            var candidate := player.global_position.distance_squared_to(clue.global_position)
            if candidate < distance:
                distance = candidate
                nearest = clue
    if nearest == null or not is_instance_valid(player) or player.get_interact_target() == nearest:
        return
    var origin := to_local(player.global_position) + Vector2(0, -12)
    var direction := (to_local(nearest.global_position) - origin).normalized()
    # One solid silhouette keeps the head and shaft joined at every angle.
    var center := origin + direction * (24.0 + sin(_time * 3.0) * 1.0)
    draw_set_transform(center, direction.angle())
    var silhouette := PackedVector2Array([
        Vector2(-10, -2.5), Vector2(-1, -2.5), Vector2(-1, -6),
        Vector2(8, 0), Vector2(-1, 6), Vector2(-1, 2.5), Vector2(-10, 2.5),
    ])
    draw_colored_polygon(silhouette, Color("d5a640"))
    var edge := silhouette.duplicate()
    edge.append(silhouette[0])
    draw_polyline(edge, Color("302631"), 2.0, false)
    # Cream top edge and bronze underside give the small pointer a clear bevel.
    draw_colored_polygon(PackedVector2Array([
        Vector2(-8, -1.25), Vector2(0, -1.25), Vector2(0, -3.5),
        Vector2(5, 0), Vector2(-8, 0),
    ]), Color("ffe6a0"))
    draw_colored_polygon(PackedVector2Array([
        Vector2(-8, 0.75), Vector2(0, 0.75), Vector2(0, 3.5), Vector2(5, 0),
    ]), Color("a46c29"))
    draw_set_transform(Vector2.ZERO)
