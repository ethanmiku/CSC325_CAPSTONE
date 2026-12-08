extends Node
# Checks the start screen layout, game account linking, Settings, and New Game routing.
#   godot --headless --path game res://tests/main_screen_test.tscn

const ORDER := ["New Game", "Continue", "Connect Account", "Manage API Keys", "Settings"]
const APPROVAL_PATH := "/accounts/game-link/test/approve/"
const STORY_INTRO := "res://maps/story_intro/story_intro.tscn"
const DAY_TWO_CLUE := preload("res://entities/evidence/blackwood_manor/torn_fabric.tres")

var _failures := 0

func _ready() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)

func _run() -> void:
	# Fail instead of hanging if New Game never starts a scene transition.
	get_tree().create_timer(15.0).timeout.connect(func() -> void:
		push_error("Main screen test timed out")
		get_tree().quit(1)
	)
	# Keep the test alive while the main screen replaces the current scene.
	get_tree().current_scene = null
	if get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		get_tree().quit(1)
		return
	await get_tree().scene_changed
	await get_tree().process_frame
	await get_tree().process_frame
	var screen: Control = get_tree().current_scene

	_check(screen.find_child("Subtitle", true, false) == null, "the murder mystery subtitle is still shown")
	_check(screen.get_node("Center").find_children("*", "LineEdit", true, false).is_empty(), "the main screen should have no text fields")

	var buttons: Array[Button] = []
	for child in screen.get_node("%Buttons").get_children():
		if child is Button:
			buttons.append(child)
	var labels := buttons.map(func(b: Button) -> String: return b.text)
	_check(labels == ORDER, "button order is %s" % [labels])

	var settings: Button = screen.get_node("%Settings")
	for locked in ["%NewGame", "%Continue", "%ManageApiKeys"]:
		var button: Button = screen.get_node(locked)
		_check(button.disabled and button.modulate.a < 1.0, "%s should start greyed out" % button.text)
	_check(not screen.get_node("%ConnectAccount").disabled, "Connect Account should be enabled")

	# The account status uses the existing teal style above New Game.
	var hint: Label = screen.get_node("%ConnectHint")
	_check(hint.is_visible_in_tree() and hint.text == "Not connected.", "the disconnected status is missing")
	_check(hint.get_theme_color("font_color").is_equal_approx(Color(0.2, 0.678, 0.62)), "the hint should be teal")
	var new_game_top: float = screen.get_node("%NewGame").global_position.y
	_check(hint.get_global_rect().end.y <= new_game_top and new_game_top - hint.get_global_rect().end.y <= 24.0,
		"the hint should sit just above New Game")
	_check(not settings.disabled, "Settings should be enabled")

	# The title and every button share the screen's vertical center line.
	var center_x: float = screen.get_viewport_rect().size.x / 2.0
	var title: Control = screen.find_child("Title", true, false)
	_check(absf(title.get_global_rect().get_center().x - center_x) <= 2.0, "the title is not centered")
	_check(absf(hint.get_global_rect().get_center().x - center_x) <= 2.0, "the hint is not centered")
	for button in buttons:
		var rect := button.get_global_rect()
		_check(absf(rect.get_center().x - center_x) <= 2.0, "%s is not centered" % button.text)
		_check(rect.size == buttons[0].size, "%s is a different size" % button.text)
		_check(rect.size.y >= 48.0, "%s is too small" % button.text)
	_check(buttons[0].global_position.y >= title.get_global_rect().end.y, "the buttons should sit below the title")

	# Settings opens the shared settings overlay and the overlay's button closes it.
	var overlay := screen.get_node("SettingsOverlay")
	var close_button: Button = overlay.get_node("SettingsButton")
	_check(not close_button.visible, "the overlay's Settings button should be hidden while closed")
	settings.pressed.emit()
	_check(overlay.is_open() and get_tree().paused, "Settings should open the menu and pause")
	_check(close_button.visible and close_button.text == "Close Settings", "the close button should show while open")
	close_button.pressed.emit()
	_check(not overlay.is_open() and not get_tree().paused, "Close Settings should close the menu")
	_check(not close_button.visible, "the overlay's button should hide again after closing")

	_check_account_link(screen, hint)
	# An earlier playthrough in this run reached Day 2 with three clues (PR #104 review).
	var old_session: String = ClaudeDialogue._game_session_id
	for clue in CaseProgression.CLUES.slice(0, 3):
		EvidenceState.discover(clue)
	_check(DayProgression.state.end_day(1), "the test playthrough should reach Day 2")
	GameAudio.play_new_day(2)
	_check(EvidenceState.discovered_count() == 3 and EvidenceState.is_available(DAY_TWO_CLUE),
		"the test playthrough should have three clues and Day 2 clues available")
	_check(DayProgression.state.event_history().has("story_day_2"), "the test playthrough should have reached the Day 2 event")

	# New Game opens the story intro, starts a fresh playthrough and keeps the game token.
	var token := GameAuth.access_token()
	var new_game: Button = screen.get_node("%NewGame")
	_check(not new_game.disabled, "New Game should be enabled while connected")
	var resets := [0]
	var count_reset := func() -> void: resets[0] += 1
	EvidenceState.discoveries_reset.connect(count_reset)
	new_game.pressed.emit()
	var new_session: String = ClaudeDialogue._game_session_id
	new_game.pressed.emit() # A second tap during the fade must not reset again or start another transition.
	_check(resets[0] == 1 and ClaudeDialogue._game_session_id == new_session,
		"a second New Game tap during the fade should not reset the playthrough again")
	await RoomTransition.transition_finished
	EvidenceState.discoveries_reset.disconnect(count_reset)
	var scene_path := get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	_check(scene_path == STORY_INTRO, "New Game should open the story intro, got %s" % scene_path)
	_check(CaseProgression.current_day() == 1, "New Game should return to Day 1, got Day %d" % CaseProgression.current_day())
	_check(DayProgression.day_label.text == "Day 1", "the day readout should show Day 1")
	_check(not DayProgression.state.can_end_day(), "a new Day 1 should not be ready to end")
	_check(EvidenceState.discovered_count() == 0, "New Game should clear discovered clues")
	_check(not EvidenceState.is_available(DAY_TWO_CLUE), "Day 2 clues should be locked again")
	_check(ClaudeDialogue._game_session_id != old_session, "New Game should start a new dialogue session")
	_check(DayProgression.state.event_history() == {"story_day_1": 1},
		"New Game should trigger the Day 1 event again and forget later events, got %s" % DayProgression.state.event_history())
	var notices = DayProgression.get_node("StoryEvents")
	_check(notices.pending == ["story_day_1"] and notices.active_event.is_empty(),
		"New Game discards old notices and queues only the new Day 1 banner")
	_check(GameAudio._last_day_cue == 0, "New Game should let the Day 1 cue play again")
	_check(not token.is_empty() and GameAuth.access_token() == token, "the connection should survive leaving the title screen")
	GameAuth.disconnect_account()
	await _check_continue()

	if _failures > 0:
		get_tree().quit(1)
		return
	print("Main screen checks passed")
	get_tree().quit(0)


## Continue needs a connected account with a slot, then loads the saved room and day.
func _check_continue() -> void:
	get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await get_tree().scene_changed
	var screen: Control = get_tree().current_scene
	var continue_button: Button = screen.get_node("%Continue")
	var account := "main-screen-test-" + Crypto.new().generate_random_bytes(8).hex_encode()
	var path := "user://saves/" + account.sha256_text() + ".json"
	DirAccess.make_dir_recursive_absolute("user://saves")
	var slot := FileAccess.open(path, FileAccess.WRITE)
	slot.store_string(JSON.stringify({
		"version": 1, "account": account.sha256_text(), "day": 2, "room": "main_hall",
		"evidence_ids": [String(CaseProgression.CLUES[0].evidence_id)],
		"playthrough_id": "8c1a3b5e-2f4d-4a6b-9c8d-0e1f2a3b4c5d", "checkpoint": "investigation",
	}))
	slot.close()
	_check(continue_button.disabled, "Continue should be disabled while disconnected")

	var token_response := {"access_token": "c".repeat(43), "expires_in_seconds": 3600, "account_id": account}
	if OS.has_feature("windows"):
		var store := GameAuth.WindowsSessionStore.new("user://main-screen-session-%s.dat" % account)
		GameAuth._session_store = store
		store.save_session({
			"access_token": token_response.access_token,
			"account_id": account,
			"backend_url": GameAuth.backend_url(),
			"expires_unix_ms": GameAuth._unix_time_ms() + 3_600_000,
		})
		GameAuth._restore_session()
		_check(GameAuth.account_id() == account, "restoring the session should restore the saved account")
		_check(not screen.get_node("%NewGame").disabled, "restoring a session should enable New Game")
	else:
		_check(GameAuth._receive_token(token_response), "the account token should be accepted")
	_check(not continue_button.disabled and is_equal_approx(continue_button.modulate.a, 1.0),
		"Continue should light up for a connected account with a save")
	continue_button.pressed.emit()
	continue_button.pressed.emit() # A second tap while loading must be ignored.
	await get_tree().scene_changed
	await get_tree().process_frame
	var scene_path := get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	_check(scene_path == "res://maps/main_hall/main_hall.tscn", "Continue should open the saved room, got %s" % scene_path)
	_check(CaseProgression.current_day() == 2 and EvidenceState.discovered_count() == 1,
		"Continue should restore the saved day and clue")
	_check(ClaudeDialogue.get_playthrough_id() == "8c1a3b5e-2f4d-4a6b-9c8d-0e1f2a3b4c5d",
		"Continue should restore the saved dialogue session")
	GameAuth.disconnect_account()
	GameAuth._session_store = null
	GameAudio.end_investigation()
	DirAccess.remove_absolute(path)
	get_tree().unload_current_scene()
	await get_tree().create_timer(0.15).timeout


func _check_account_link(screen: Control, hint: Label) -> void:
	var connect_button: Button = screen.get_node("%ConnectAccount")
	var manage_keys: Button = screen.get_node("%ManageApiKeys")
	var code: Label = screen.get_node("%ConfirmationCode")
	var browser: LinkButton = screen.get_node("%OpenBrowser")
	var opened: Array[String] = []
	screen.open_url = func(url: String) -> int:
		opened.append(url)
		return ERR_CANT_OPEN if opened.size() == 1 else OK

	# A rejected local configuration proves the button starts GameAuth without making a request.
	var base_url := GameAuth.backend_url()
	GameAuth._base_url = "http://invalid.example"
	connect_button.pressed.emit()
	_check(hint.text.begins_with("Configure an HTTPS backend URL"), "Connect Account did not start linking")
	GameAuth._base_url = base_url
	manage_keys.pressed.emit()
	_check(opened.is_empty(), "Manage API Keys should wait for a linked account")

	var link := {
		"confirmation_code": "01234567", "approval_path": APPROVAL_PATH,
		"poll_path": "/accounts/game-link/test/poll/", "poll_secret": "p".repeat(43),
		"poll_interval_seconds": 5, "expires_in_seconds": 600,
	}
	_check(GameAuth._receive_link(link), "the test link should be accepted")
	_check(code.is_visible_in_tree() and code.text == "01234567", "the pending state should show all eight code digits")
	_check(manage_keys.disabled and connect_button.text == "Cancel", "the pending state should offer cancellation")
	_check(browser.is_visible_in_tree() and hint.text.begins_with("Could not open the browser"), "the browser can be reopened after a failed launch")
	browser.pressed.emit()
	var approval_url := base_url + APPROVAL_PATH
	_check(opened == [approval_url, approval_url], "the browser should open the specific approval URL")
	_check(hint.text == GameAuth.APPROVAL_INSTRUCTIONS, "a successful browser retry should restore the instructions")
	connect_button.pressed.emit()
	_check(not GameAuth.is_connecting() and not code.visible and not browser.visible, "cancelling should clear the pending link")

	_check(GameAuth._receive_link(link), "the second test link should be accepted")
	var token := "t".repeat(43)
	var token_response := {"access_token": token, "expires_in_seconds": 3600}
	_check(GameAuth._receive_token(token_response), "the test token should be accepted")
	_check(hint.text == "Account connected." and not code.visible and not browser.visible, "approval should clear the code and show connection status")
	_check(not manage_keys.disabled and is_equal_approx(manage_keys.modulate.a, 1.0), "approval should enable Manage API Keys")
	manage_keys.pressed.emit()
	_check(opened.size() == 4 and opened.back() == base_url + "/accounts/", "Manage API Keys should open the account page")
	var new_game: Button = screen.get_node("%NewGame")
	_check(not new_game.disabled and is_equal_approx(new_game.modulate.a, 1.0), "approval should enable New Game")
	_check(screen.get_node("%Continue").disabled, "Continue should stay disabled until saves exist")
	connect_button.pressed.emit()
	_check(GameAuth.access_token().is_empty() and manage_keys.disabled and connect_button.text == "Connect Account", "disconnecting should reset the title screen")
	_check(new_game.disabled and new_game.modulate.a < 1.0, "disconnecting should grey out New Game")
	new_game.pressed.emit()
	_check(not RoomTransition.is_busy() and get_tree().current_scene == screen, "New Game should do nothing while disconnected")
	_check(GameAuth._receive_token(token_response), "the token should be accepted again")
	_check(GameAuth._token_expires_unix_ms > GameAuth._unix_time_ms(), "approval should set a future absolute expiration")
	GameAuth._token_expires_unix_ms = GameAuth._unix_time_ms() - 1
	_check(GameAuth.access_token().is_empty(), "absolute expiration should reject the token even if the process timer has time left")
	GameAuth._process(0.0)
	_check(GameAuth._token_expires_unix_ms == 0, "expiry should clear the absolute expiration")
	_check(GameAuth._receive_token(token_response), "the token should be available for the scene transition check")
