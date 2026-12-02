extends Node2D
## Acceptance-test fixture with the production player, ray, and interaction button.

enum Scenario { FIRST_CLUE, EMPTY_OBJECT, OUT_OF_REACH, BEHIND_PLAYER, SECOND_CLUE }

const IN_FRONT := Vector2(16, -3)

@onready var player: CharacterBody2D = $Player
@onready var interactor: EvidenceInteractor = $Interactor
@onready var clue: EvidenceObject = $Clue
@onready var empty_object: EvidenceObject = $EmptyObject
@onready var second_clue: EvidenceObject = $SecondClue
@onready var scenario: OptionButton = %Scenario
@onready var count_label: Label = %CountLabel
@onready var target_hint: Label = %TargetHint
@onready var prop_tiles: Node2D = $PropTiles

var _target: EvidenceObject


func _ready() -> void:
	scenario.add_item("Evidence in front")
	scenario.add_item("Empty object in front")
	scenario.add_item("Evidence out of reach")
	scenario.add_item("Evidence behind player")
	scenario.add_item("Second clue in front")
	scenario.item_selected.connect(_select_scenario)
	%ResetButton.pressed.connect(_reset_demo)
	get_node("/root/EvidenceState").evidence_discovered.connect(_on_discovered)
	interactor.bind_controls(player, $InteractionButton)
	prop_tiles.draw.connect(_draw_prop_tiles)
	_select_scenario(Scenario.FIRST_CLUE)
	_update_count()


func _physics_process(_delta: float) -> void:
	var target := player.get_interact_target() as EvidenceObject
	if target == _target:
		return
	_target = target
	if _target == null:
		target_hint.text = "Face a prop, or choose Evidence in front to line up the note."
	else:
		target_hint.text = "Press ! at the bottom right to inspect: %s." % _target.object_name
	prop_tiles.queue_redraw()


func _select_scenario(index: int) -> void:
	player.position = Vector2.ZERO
	player.face("right")
	clue.position = Vector2(-IN_FRONT.x, IN_FRONT.y)
	empty_object.position = Vector2(0, 16)
	second_clue.position = Vector2(-24, -16)
	match index:
		Scenario.FIRST_CLUE:
			clue.position = IN_FRONT
		Scenario.EMPTY_OBJECT:
			empty_object.position = IN_FRONT
		Scenario.OUT_OF_REACH:
			clue.position.x = 24
		Scenario.SECOND_CLUE:
			second_clue.position = IN_FRONT
	prop_tiles.queue_redraw()


func _reset_demo() -> void:
	get_node("/root/EvidenceState").reset()
	scenario.select(Scenario.FIRST_CLUE)
	_select_scenario(Scenario.FIRST_CLUE)
	_update_count()


func _on_discovered(_evidence: EvidenceData) -> void:
	_update_count()


func _update_count() -> void:
	count_label.text = "Discovered: %d" % get_node("/root/EvidenceState").discovered_count()


func _draw_prop_tiles() -> void:
	for object: EvidenceObject in [clue, empty_object, second_clue]:
		var bounds := Rect2(object.position - Vector2(7, 7), Vector2(14, 14))
		prop_tiles.draw_rect(bounds, Color("29201e"))
		if object == _target:
			prop_tiles.draw_rect(bounds, Color("f0c75e"), false, 1.0)
