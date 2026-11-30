extends Node2D
## Acceptance-test fixture with the production player, ray, and interaction button.

@onready var player: CharacterBody2D = $Player
@onready var interactor: EvidenceInteractor = $Interactor
@onready var clue: EvidenceObject = $Clue
@onready var empty_object: EvidenceObject = $EmptyObject
@onready var scenario: OptionButton = %Scenario
@onready var count_label: Label = %CountLabel


func _ready() -> void:
	scenario.add_item("Evidence in front")
	scenario.add_item("Empty object in front")
	scenario.add_item("Evidence out of reach")
	scenario.add_item("Evidence behind player")
	scenario.item_selected.connect(_select_scenario)
	%ResetButton.pressed.connect(_reset_discoveries)
	get_node("/root/EvidenceState").evidence_discovered.connect(_on_discovered)
	interactor.bind_controls(player, $InteractionButton)
	_select_scenario(0)
	_update_count()


func _select_scenario(index: int) -> void:
	player.position = Vector2.ZERO
	player.face("right")
	clue.position = Vector2([12, -12, 24, -12][index], -3)
	empty_object.position = Vector2(12 if index == 1 else 0, -3 if index == 1 else 16)
	queue_redraw()


func _reset_discoveries() -> void:
	get_node("/root/EvidenceState").reset()
	_update_count()


func _on_discovered(_evidence: EvidenceData) -> void:
	_update_count()


func _update_count() -> void:
	count_label.text = "Discovered: %d" % get_node("/root/EvidenceState").discovered_count()


func _draw() -> void:
	for object: EvidenceObject in [clue, empty_object]:
		draw_rect(Rect2(object.position - Vector2(4, 4), Vector2(8, 8)), Color(1.0, 0.8, 0.4))
		draw_string(ThemeDB.fallback_font, object.position + Vector2(-4, 10), object.object_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
