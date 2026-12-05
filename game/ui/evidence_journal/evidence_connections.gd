extends VBoxContainer
## Selects a pair from the current playthrough's collected clues.
signal closed
signal acknowledged

var _practice_pair: Array[StringName]
var _first: OptionButton
var _second: OptionButton
var _feedback: Label
var _confirm: Button
var _continue: Button


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var back := Button.new()
	back.text = "Back to clues"
	back.pressed.connect(closed.emit)
	add_child(back)

	_feedback = Label.new()
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_feedback)

	_first = _add_picker("First clue")
	_second = _add_picker("Second clue")
	_confirm = Button.new()
	_confirm.text = "Try connection"
	_confirm.pressed.connect(_check_pair)
	add_child(_confirm)
	_continue = Button.new()
	_continue.text = "Continue investigating"
	_continue.pressed.connect(acknowledged.emit)
	add_child(_continue)
	hide()


func open(clues: Array[EvidenceData], practice_pair: Array[StringName]) -> void:
	_practice_pair = practice_pair
	for picker in [_first, _second]:
		picker.clear()
		picker.add_item("Select a clue")
		for clue in clues:
			picker.add_item(clue.evidence_name)
			picker.set_item_metadata(picker.item_count - 1, clue.evidence_id)
		picker.select(0)
		picker.disabled = false

	_feedback.text = "Select the Broken Pocket Watch and Bloodstained Letter Opener, then try the connection."
	_confirm.show()
	_continue.hide()
	_update_confirm()
	show()
	_first.grab_focus()


func _add_picker(accessible_label: String) -> OptionButton:
	var picker := OptionButton.new()
	picker.accessibility_name = accessible_label
	picker.clip_text = true
	picker.item_selected.connect(func(_index: int): _update_confirm())
	add_child(picker)
	return picker


func _update_confirm() -> void:
	_confirm.disabled = _first.selected <= 0 or _second.selected <= 0 or _first.selected == _second.selected


func _check_pair() -> void:
	if _confirm.disabled or not _confirm.visible:
		return
	var first: StringName = _first.get_selected_metadata()
	var second: StringName = _second.get_selected_metadata()
	if not (_practice_pair.has(first) and _practice_pair.has(second)):
		_feedback.text = "Try pairing the clue that suggests a struggle with the object that might have been used as a weapon."
		return
	_feedback.text = "The damaged watch suggests there may have been a struggle. The letter opener is a possible weapon. Look for more evidence to find out how it was involved."
	_first.disabled = true
	_second.disabled = true
	_confirm.hide()
	_continue.show()
	_continue.grab_focus()
