extends CanvasLayer
## Reusable instructional overlay; gameplay owns control locking.
signal completed

@export var section_title := "DETECTIVE PRACTICE"
@export var finish_text := "Start walking"
@export var pages: Array[PackedStringArray] = [
	["You are the detective", "Can you solve the mystery at Blackwood Manor? A clue is something that helps you figure out what happened. First, learn to walk around the snowy backyard."],
	["How to walk", "Use your arrow keys or WASD to walk. A goes left, W goes up, S goes down, and D goes right. Hold a key to walk. Let go to stop."]
]

var _page := 0
var _finished := false
@onready var _heading: Label = $Backdrop/Center/Panel/Margin/Content/Heading
@onready var _body: Label = $Backdrop/Center/Panel/Margin/Content/Body
@onready var _counter: Label = $Backdrop/Center/Panel/Margin/Content/Counter
@onready var _next: Button = $Backdrop/Center/Panel/Margin/Content/Next

func _ready() -> void:
	_next.pressed.connect(_advance)
	_show_page()

func _show_page() -> void:
	_heading.text = pages[_page][0]
	_body.text = pages[_page][1]
	_counter.text = "%s  ·  %d / %d" % [section_title, _page + 1, pages.size()]
	_next.text = finish_text if _page == pages.size() - 1 else "Next"
	_next.grab_focus()

func _advance() -> void:
	if _finished:
		return
	if _page < pages.size() - 1:
		_page += 1
		_show_page()
		return
	_finished = true
	hide()
	completed.emit()
	queue_free()
