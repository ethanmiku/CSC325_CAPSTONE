extends Node
## US-20 and US-21: collection and review checks without room transitions or network requests.

var _checks := 0
var _failures := 0
var _notifications := 0


func _ready() -> void:
	_test_collection()
	await _test_discovery_and_journal()
	await _test_room_hud()
	EvidenceState.reset()
	print("Evidence collection tests: %d checks, %d failures" % [_checks, _failures])
	GameAudio.end_investigation()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(1 if _failures else 0)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


func _clue(id: StringName, title: String, location: String = "") -> EvidenceData:
	var clue := EvidenceData.new()
	clue.evidence_id = id
	clue.evidence_name = title
	clue.description = "Description of " + title
	clue.location = location
	return clue


func _on_discovered(evidence: EvidenceData) -> void:
	_notifications += 1
	_check(EvidenceState.is_discovered(evidence.evidence_id), "Record exists before discovery notification")
	_check(EvidenceState.get_discovered().size() == _notifications, "Observers see all collected records immediately")


func _test_collection() -> void:
	EvidenceState.reset()
	EvidenceState.evidence_discovered.connect(_on_discovered)
	_check(EvidenceState.get_discovered().is_empty(), "A new session starts empty")
	var first := _clue(&"clue_001", "Bloody Knife", "Kitchen")
	_check(EvidenceState.discover(first), "Collect the first clue")
	var saved := EvidenceState.get_discovered()[0]
	_check(saved.evidence_id == &"clue_001" and saved.evidence_name == "Bloody Knife", "Keep the discovered clue ID and name")
	_check(saved.description == "Description of Bloody Knife" and saved.location == "Kitchen", "Keep the discovered clue description and location")
	# Repeated IDs must neither append nor overwrite the original content.
	var duplicate := _clue(&"clue_001", "Changed title", "Changed location")
	_check(not EvidenceState.discover(duplicate), "A different resource with the same ID is a duplicate")
	_check(EvidenceState.get_discovered() == [first], "Duplicate collection preserves the original record")
	var second := _clue(&"clue_002", "Bloody Knife")
	_check(EvidenceState.discover(second), "Distinct IDs can share a name and omit location")
	_check(EvidenceState.get_discovered() == [first, second], "Collection appends in discovery order")
	_check(_notifications == 2, "Only new records emit discovery notifications")
	var records := EvidenceState.get_discovered()
	records.clear()
	_check(EvidenceState.get_discovered() == [first, second], "Editing the returned list leaves the discovery state intact")
	_check(not EvidenceState.discover(null), "Null evidence cannot enter the journal")
	for field in ["evidence_id", "evidence_name", "description"]:
		var invalid := _clue(&"invalid", "Invalid")
		invalid.set(field, "   ")
		_check(not EvidenceState.discover(invalid), "Blank %s cannot enter the journal" % field)
	_check(EvidenceState.discovered_count() == 2, "Invalid submissions preserve existing clues")
	EvidenceState.evidence_discovered.disconnect(_on_discovered)
	EvidenceState.reset()
	_check(EvidenceState.get_discovered().is_empty(), "New-game reset clears clue content")
	_check(not EvidenceState.is_discovered(&"clue_001"), "Reset clears membership too")
	_check(EvidenceState.discover(_clue(&"clue_001", "Fresh clue")), "Reset permits collecting the same ID in a new game")
	EvidenceState.reset()


func _test_discovery_and_journal() -> void:
	var demo := preload("res://maps/evidence_demo/evidence_demo.tscn").instantiate()
	add_child(demo)
	var display: EvidenceDisplay = demo.get_node("EvidenceDisplay")
	var journal := display.journal
	var tab := journal.tab_button
	var action_button: Button = demo.get_node("InteractionButton/Button")
	var interactor: EvidenceInteractor = demo.get_node("Interactor")
	var scenario: OptionButton = demo.get_node("DemoControls/Margin/Content/Scenario")
	var original_size := get_tree().root.size
	await _settle_physics()
	_check(action_button.is_visible_in_tree() and not action_button.disabled, "The demo starts with the shared action ready")
	var target_hint: Label = demo.get_node("DemoControls/Margin/Content/TargetHint")
	_check(target_hint.text.contains("inspect: Note"), "The demo points out the starting note")
	await _click(tab)
	_check(journal.panel.visible and _journal_text(journal).contains("No clues discovered yet."), "Journal opens with an empty state")
	_check(journal.missing_entries.get_child_count() == 8, "The empty prototype shows eight unknown slots")
	_check(not journal.detail.is_visible_in_tree(), "An empty journal has no active clue detail")
	_check(journal.missing_entries.find_children("*", "Button", true, false).is_empty(), "Undiscovered clues cannot be selected")
	_check(action_button.disabled and not interactor.investigate(), "An open journal blocks the shared evidence action")
	await _click(tab)
	_check(not interactor.is_display_open, "Closing the journal releases the interaction lock")
	await _select(scenario, 2)
	_check(action_button.is_visible_in_tree() and action_button.disabled, "The demo explains an unavailable action without hiding the button")
	_check(not interactor.investigate(), "Out-of-range investigation fails")
	_check(EvidenceState.get_discovered().is_empty(), "Failed discovery adds nothing")
	await _select(scenario, 1)
	await _click(action_button)
	_check(not display.clue_notice.visible, "Empty objects do not show a new clue notice")
	_check(EvidenceState.get_discovered().is_empty(), "Empty objects add nothing")
	await _select(scenario, 0)
	await _click(action_button)
	_check(EvidenceState.discovered_count() == 1, "The shared ! button collects immediately on completed discovery")
	_check(tab.text == "CLUES  1 / 8", "Closed tab updates immediately after collection")
	_check(display.clue_notice.visible and not tab.disabled, "A discovery notice leaves the journal available")
	await _click(tab)
	_check(journal.panel.visible and not display.clue_notice.visible, "Opening the journal clears the notice")
	await _click(tab)
	await _click(action_button)
	_check(not display.clue_notice.visible, "Repeat investigations do not show a new clue notice")
	_check(EvidenceState.get_discovered().size() == 1, "Repeat interactions create no duplicate")
	await _select(scenario, 4)
	await _click(action_button)
	_check(EvidenceState.discovered_count() == 2, "Collecting another clue retains the first")
	for viewport_size: Vector2i in [Vector2i(390, 844), Vector2i(844, 390)]:
		get_tree().root.size = viewport_size
		await _click(tab)
		_check(journal.panel.visible and tab.text == "CLUES  2 / 8", "Journal displays the total at %s" % viewport_size)
		_check(journal.found_entries.get_child_count() == 2 and journal.missing_entries.get_child_count() == 6, "Found and missing rows match the collected count")
		_check(journal.scroll.is_visible_in_tree() and not journal.detail.is_visible_in_tree(), "Journal opens to the list of clues")
		var clues := EvidenceState.get_discovered()
		var note: Button = journal.found_entries.get_child(0)
		var watch: Button = journal.found_entries.get_child(1)
		_check(note.text == clues[0].evidence_name and watch.text == clues[1].evidence_name, "Journal lists both selectable clues in discovery order")
		await _click(note)
		_check(journal.detail.is_visible_in_tree() and not journal.scroll.is_visible_in_tree(), "Selecting the note opens its detail view")
		_check(journal.detail_title.text == clues[0].evidence_name and journal.detail_description.text == clues[0].description, "The note detail shows the selected name and description")
		_check(journal.detail_location.visible and journal.detail_location.text == "Location: Study", "The note detail shows its authored location")
		await _click(journal.back_button)
		_check(journal.scroll.is_visible_in_tree() and note.has_focus() and interactor.is_display_open, "Back restores the clue list and focus while the journal stays open")
		await _tap(watch)
		_check(journal.detail.is_visible_in_tree() and journal.detail_title.text == clues[1].evidence_name, "Touch selects the watch independently")
		_check(journal.detail_description.text == clues[1].description and not journal.detail_location.visible, "The watch shows its own description and omits the empty location")
		_check(EvidenceState.discovered_count() == 2, "Reviewing either clue leaves the collection intact")
		_check(Rect2(Vector2.ZERO, Vector2(viewport_size)).encloses(_screen_rect(journal.panel)), "Journal panel fits %s" % viewport_size)
		await _tap(tab)
		_check(not journal.panel.visible and not interactor.is_display_open, "Touch closes the journal and unlocks interaction")
		_check(Rect2(Vector2.ZERO, Vector2(viewport_size)).encloses(_screen_rect(tab)), "Journal button fits %s" % viewport_size)
	# Keep the last entry and a long description accessible through scrolling.
	for index in range(12):
		var extra := _clue(StringName("extra_%d" % index), "Extra clue %d" % index)
		extra.description = "A long description of the collected evidence. ".repeat(30)
		EvidenceState.discover(extra)
	await _click(tab)
	var list_bar := journal.scroll.get_v_scroll_bar()
	_check(list_bar.max_value > list_bar.page, "A long journal scrolls")
	var last_entry: Button = journal.found_entries.get_child(13)
	_check(last_entry.text == "Extra clue 11", "The final record is present in a long journal")
	_check(journal.missing_entries.get_child_count() == 0 and tab.text == "CLUES  14 / 14", "The prototype total never caps collection or produces negative missing counts")
	journal.scroll.ensure_control_visible(last_entry)
	await _click(last_entry)
	_check(journal.detail.is_visible_in_tree() and journal.detail_title.text == "Extra clue 11", "A scrolled entry opens its detail view")
	var detail_bar := journal.detail_scroll.get_v_scroll_bar()
	_check(detail_bar.max_value > detail_bar.page, "Long evidence descriptions scroll inside the detail view")
	journal.detail_scroll.scroll_vertical = 50
	_check(journal.detail_scroll.scroll_vertical > 0, "The description can scroll without moving the back button")
	await _click(journal.back_button)
	_check(journal.scroll.scroll_vertical > 0 and last_entry.has_focus(), "Returning from review keeps the entry in view")
	await _click(last_entry)
	_check(journal.detail.is_visible_in_tree() and journal.detail_scroll.scroll_vertical == 0, "Reopening a clue starts its description at the top")
	EvidenceState.reset()
	_check(journal.scroll.is_visible_in_tree() and not journal.detail.is_visible_in_tree(), "Reset exits an active clue review")
	_check(_journal_text(journal).contains("No clues discovered yet."), "An open journal refreshes after reset")
	await _click(tab)
	await _click(action_button)
	_check(EvidenceState.discovered_count() == 1, "Discovery still works after closing and resetting the journal")
	await _select(scenario, 3)
	var reset_button: Button = demo.get_node("DemoControls/Margin/Content/Status/ResetButton")
	await _click(reset_button)
	await _settle_physics()
	_check(scenario.selected == 0 and not action_button.disabled, "Reset returns the player to the first reachable clue")
	_check(tab.text == "CLUES  0 / 8", "Reset clears the demo journal")
	await _click(tab)
	display.free()
	_check(not interactor.is_display_open, "Removing an open journal releases the existing display lock")
	demo.free()
	get_tree().root.size = original_size


func _test_room_hud() -> void:
	EvidenceState.reset()
	var room := preload("res://maps/main_hall/main_hall.tscn").instantiate()
	add_child(room)
	var display: EvidenceDisplay = room.get_node("EvidenceDisplay")
	var journal := display.journal
	var settings: Button = room.get_node("SettingsOverlay/SettingsButton")
	var serif := preload("res://ui/story_serif.tres")
	_check(
		journal.tab_button.get_theme_font("font") == serif
			and settings.get_theme_font("font") == serif
			and display.clue_notice.get_theme_font("font") == serif
			and DayProgression.get_node("StoryEvents").title_label.get_theme_font("font") == serif,
		"The day banner, Settings, CLUES, and discovery notice use the same serif",
	)
	var original_size := get_tree().root.size
	for viewport_size: Vector2i in [Vector2i(390, 844), Vector2i(844, 390)]:
		get_tree().root.size = viewport_size
		await get_tree().process_frame
		await get_tree().process_frame
		var screen := Rect2(Vector2.ZERO, Vector2(viewport_size))
		var tab_rect := _screen_rect(journal.tab_button)
		var settings_rect := _screen_rect(settings)
		_check(screen.encloses(tab_rect), "The room journal tab fits %s" % viewport_size)
		_check(is_equal_approx(tab_rect.position.y, settings_rect.position.y) and is_equal_approx(tab_rect.size.y, settings_rect.size.y), "CLUES matches the Settings row and height at %s" % viewport_size)
		var tab_gap := settings_rect.position.x - tab_rect.end.x
		_check(tab_gap > 0.0 and tab_gap < settings_rect.size.y / 3.0, "CLUES sits just to the left of Settings at %s" % viewport_size)
		await _click(journal.tab_button)
		var panel_rect := _screen_rect(journal.panel)
		_check(journal.panel.visible and screen.encloses(panel_rect) and panel_rect.position.y > tab_rect.end.y, "The room journal opens below its tab and fits %s" % viewport_size)
		var last_slot: Control = journal.missing_entries.get_child(7)
		_check(_screen_rect(journal.scroll).encloses(_screen_rect(last_slot))
			and not journal.scroll.get_v_scroll_bar().is_visible_in_tree(),
			"All eight empty slots fit without scrolling at %s" % viewport_size)
		await _click(journal.tab_button)
	room.free()
	get_tree().root.size = original_size


func _journal_text(journal: Control) -> String:
	var lines := PackedStringArray()
	for label: Node in journal.find_children("*", "Label", true, false):
		lines.append(label.text)
	return "\n".join(lines)


func _tap(button: Button) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = _screen_rect(button).get_center()
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame
	await get_tree().process_frame


func _select(scenario: OptionButton, index: int) -> void:
	scenario.select(index)
	scenario.item_selected.emit(index)
	await _settle_physics()


func _settle_physics() -> void:
	# Give the physics server time to sync the moved clue bodies and the action button.
	for _frame in range(3):
		await get_tree().physics_frame


func _screen_rect(control: Control) -> Rect2:
	return get_tree().root.get_final_transform() * control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


func _click(button: Button) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var location := button.get_global_transform_with_canvas() * (button.size / 2.0)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = location
		event.global_position = location
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	await get_tree().process_frame
