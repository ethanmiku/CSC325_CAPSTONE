extends EvidenceObject
## A collectible clue and its sprite in a manor room.

@export var collision_shape: RectangleShape2D
@export var collision_offset := Vector2.ZERO
@export_node_path("CanvasItem") var scenery_path: NodePath
@export var show_sparkle := true

@onready var _available_collision_layer := collision_layer
@onready var _scenery := get_node_or_null(scenery_path) as CanvasItem
@onready var _sparkle: Polygon2D = $Sparkle
@onready var _sparkle_animation: AnimationPlayer = $Sparkle/AnimationPlayer


func _ready() -> void:
	super()
	if collision_shape != null:
		$CollisionShape2D.shape = collision_shape
	$CollisionShape2D.position = collision_offset
	var clue_art := get_node_or_null("ClueArt") as Sprite2D
	if clue_art != null:
		_sparkle.position += clue_art.position
		if clue_art.z_index == 0:
			_sparkle.z_index = 0
			# Keep room depth sorting and draw the sparkle after its own sprite.
			move_child(_sparkle, get_child_count() - 1)
	CaseProgression.day_changed.connect(_update_availability.unbind(1))
	EvidenceState.evidence_discovered.connect(_update_availability.unbind(1))
	EvidenceState.discoveries_reset.connect(_update_availability)
	_update_availability()


func _update_availability() -> void:
	var available := evidence != null and EvidenceState.is_available(evidence)
	var interactable := available and not EvidenceState.is_discovered(evidence.evidence_id)
	visible = interactable
	_sparkle.visible = interactable and enabled and show_sparkle
	if _sparkle.visible:
		_sparkle_animation.play(&"twinkle")
	else:
		_sparkle_animation.stop()
	if _scenery != null:
		_scenery.visible = available
	set_deferred("collision_layer", _available_collision_layer if interactable else 0)
