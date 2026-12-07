extends PanelContainer

signal back_pressed

@onready var _back: Button = %Back
@onready var _new_chat: Button = %NewChat
@onready var _input: LineEdit = %Message
@onready var _send: Button = %Send
@onready var _status: Label = %Status
@onready var _transcript: RichTextLabel = %Transcript


func _ready() -> void:
	_input.max_length = DevConsole.MESSAGE_LIMIT
	_input.text_submitted.connect(_submit)
	_input.text_changed.connect(_update_send)
	_send.pressed.connect(func() -> void: _submit(_input.text))
	_back.pressed.connect(back_pressed.emit)
	_new_chat.pressed.connect(_start_new_chat)
	DevConsole.chat_changed.connect(_refresh)
	DevConsole.reply_received.connect(clear_input)
	_refresh()


func open() -> void:
	show()
	_back.grab_focus()


func clear_input() -> void:
	_input.clear()
	_update_send("")


func _submit(text: String) -> void:
	DevConsole.send_message(text)
	if DevConsole.pending:
		_input.release_focus()


func _start_new_chat() -> void:
	clear_input()
	DevConsole.new_chat()


func _refresh() -> void:
	var entries := PackedStringArray()
	for exchange in DevConsole.history:
		entries.append("You\n%s\n\nClaude\n%s" % [exchange["message"], exchange["reply"]])
	_transcript.text = "\n\n".join(entries)
	_status.text = DevConsole.status
	_status.visible = not _status.text.is_empty()
	_input.editable = not DevConsole.pending
	_update_send(_input.text)


func _update_send(text: String) -> void:
	_send.disabled = DevConsole.pending or text.strip_edges().is_empty()
