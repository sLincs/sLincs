extends TestCase
## Exercise real keyboard and controller events without touching the player's preferences.

const Battle := preload("res://src/battle/battle.gd")


class Defaults extends GameSettings:
	func read(_path: String = PATH) -> bool:
		return false


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _mount() -> Battle:
	var battle := Battle.new()
	battle.settings = Defaults.new()
	_root().add_child(battle)
	battle._start()  # Tests finish before the deferred start.
	return battle


func _press(code: int, pad: bool = false) -> void:
	for down: bool in [true, false]:
		if pad:
			var button := InputEventJoypadButton.new()
			button.device = 1
			button.button_index = code
			button.pressed = down
			_root().push_input(button)
		else:
			var key := InputEventKey.new()
			key.keycode = code
			key.physical_keycode = code
			key.pressed = down
			_root().push_input(key)


func _focused() -> String:
	var button := _root().gui_get_focus_owner() as Button
	return button.text if button != null else ""


func test_pause_preserves_dialogue_and_returns_to_the_focused_command() -> void:
	var battle := _mount()
	var text := battle.hud._dialog_text.text
	_press(KEY_ESCAPE)
	check(_root().get_tree().paused and not battle.hud.visible)
	check_eq(_focused(), "Resume")
	_press(KEY_DOWN)
	_press(KEY_ENTER)
	check_eq(_focused(), "Controls")
	_press(JOY_BUTTON_RIGHT_SHOULDER, true)
	check_eq(_focused(), "Gameplay")
	_press(JOY_BUTTON_B, true)
	check_eq(_focused(), "Settings")
	check(_root().get_tree().paused)
	_press(KEY_ESCAPE)
	check(not _root().get_tree().paused and battle.hud.is_dialog_open())
	check_eq(battle.hud._dialog_text.text, text, "the menu did not advance dialogue")
	_press(KEY_BACKSPACE)
	check_eq(battle.phase, Battle.Phase.MENU)
	var command := _root().gui_get_focus_owner()
	_press(KEY_P)
	_press(KEY_UP)
	check_eq(_focused(), "Quit to desktop")
	_press(KEY_ENTER)
	check_eq(_focused(), "Cancel", "quitting requires confirmation")
	_press(KEY_ESCAPE)
	_press(KEY_UP)
	check_eq(_focused(), "Return to title")
	_press(KEY_ENTER)
	check_eq(_focused(), "Cancel", "leaving for the title requires confirmation")
	_press(KEY_ESCAPE)
	_press(KEY_UP)
	_press(KEY_ENTER)
	check_eq(_focused(), "Cancel", "restarting requires confirmation")
	_press(KEY_ESCAPE)
	_press(KEY_P)
	check_eq(_root().gui_get_focus_owner(), command)
	check(not _root().get_tree().paused)
	battle.free()


func test_pause_keeps_the_tile_and_escape_first_cancels_aiming() -> void:
	var battle := _mount()
	_press(KEY_BACKSPACE)
	_press(KEY_ENTER)
	check_eq(battle.phase, Battle.Phase.MOVE)
	_press(KEY_UP)
	var tile := battle._cursor
	check(tile != battle.actor.cell)
	var turns := battle.cam_turns
	_press(KEY_P)
	_press(KEY_Q)
	_press(KEY_P)
	check_eq(battle.cam_turns, turns, "no camera input leaks through the menu")
	check_eq(battle.phase, Battle.Phase.MOVE)
	check_eq(battle._cursor, tile)
	_press(KEY_ESCAPE)
	check_eq(battle.phase, Battle.Phase.MENU)
	check(not _root().get_tree().paused)
	battle._enter_target(battle.actor.attack)
	_press(KEY_ESCAPE)
	check_eq(battle.phase, Battle.Phase.MENU)
	check_eq(battle.hud._commands.get_child(2).focus_mode, Control.FOCUS_NONE, "skip disabled Swap")
	battle.actor = BattleUnit.from_data(battle.db, "practice_chemist")
	battle._enter_menu()
	for command in ["item", "throw"]:
		var label := "Item" if command == "item" else "Throw Item"
		battle._on_command(command)
		check_eq(battle.hud._options_title.text, label)
		_press(KEY_ESCAPE)
		check(not battle.hud.options_open() and not _root().get_tree().paused)
		check_eq(_focused(), label)
	battle.free()


func test_settings_capture_swap_cancel_and_defaults_are_staged() -> void:
	var battle := _mount()
	_press(KEY_P)
	_press(KEY_DOWN)
	_press(KEY_ENTER)
	var pause := battle.get_child(-1) as PauseMenu
	var page := pause._submenu as SettingsMenu
	page._key_labels.rotate_left.pressed.emit()
	_press(KEY_E)
	check_eq(page.draft.keys.rotate_left, KEY_E)
	check_eq(page.draft.keys.rotate_right, KEY_Q)
	page._key_labels.ui_accept.pressed.emit()
	_press(KEY_TAB)
	check_eq(page._capture, "ui_accept", "navigation keys stay reserved")
	_press(KEY_ESCAPE)
	check_eq(page._capture, "")
	check_eq(page.draft.keys.ui_accept, KEY_ENTER)
	page._pad_labels.ui_accept.pressed.emit()
	_press(JOY_BUTTON_B, true)
	check_eq(page.draft.buttons.ui_cancel, JOY_BUTTON_A)
	check_eq(page.draft.buttons.ui_accept, JOY_BUTTON_B)
	check_eq(battle.settings.buttons.ui_accept, JOY_BUTTON_A)
	page._reset()
	check_eq(page.draft.keys, GameSettings.new().keys)
	page._values.device.pressed.emit()
	check_eq(page.draft.options.device, GameSettings.CONTROLLER)
	_press(KEY_ESCAPE)
	_press(KEY_ESCAPE)
	check_eq(battle.settings.options.device, GameSettings.KEYBOARD)
	battle.free()


func test_controller_actions_and_keyboard_fallback() -> void:
	var battle := _mount()
	var settings := battle.settings
	settings.options.device = GameSettings.CONTROLLER
	settings.rebind("ui_up", KEY_W, false)
	settings.rebind("ui_right", JOY_BUTTON_RIGHT_STICK, true)
	settings.install_battle_inputs(true)
	_press(KEY_BACKSPACE)
	check_eq(battle.phase, Battle.Phase.DIALOG, "inactive device")
	_press(JOY_BUTTON_B, true)
	_press(JOY_BUTTON_A, true)
	check_eq(battle.phase, Battle.Phase.MOVE)
	_press(JOY_BUTTON_RIGHT_STICK, true)
	var tile := battle._cursor
	check(tile != battle.actor.cell)
	settings.install_battle_inputs(false)
	check(not settings.controller)
	_press(JOY_BUTTON_DPAD_UP, true)
	check_eq(battle._cursor, tile)
	_press(KEY_W)
	check(battle._cursor != tile, "keyboard works after disconnect")
	_press(KEY_ESCAPE)
	battle.free()
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	check(InputMap.event_is_action(accept, "ui_accept"), "restore party navigation on exit")


func test_hud_reflects_bindings_and_first_confirm_reveals_a_slow_line() -> void:
	var hud := BattleHud.new()
	_root().add_child(hud)
	var settings := GameSettings.new()
	settings.options.timeline = false
	settings.options.text = "Slow"
	settings.rebind("pause_game", KEY_F6, false)
	settings.rebind("ui_cancel", KEY_Z, false)
	hud.configure(settings)
	check(not hud._timeline.visible)
	check("F6" in hud._pause_button.text and "Z skip" in hud._dialog_hint.text)
	var advances := PackedStringArray()
	hud.dialog_advanced.connect(func() -> void: advances.append("next"))
	hud.show_dialog("Pip", "Wait for me!", Color.WHITE)
	check_eq(hud._dialog_text.visible_ratio, 0.0)
	hud.advance_dialog()
	check_eq(hud._dialog_text.visible_ratio, 1.0)
	check(advances.is_empty())
	hud.advance_dialog()
	check_eq(advances.size(), 1)
	hud.end_combat()
	hud.configure(GameSettings.new())
	check(not hud._order_panel.visible, "resuming after combat cannot restart the timeline")
	hud.free()


func test_settings_round_trip_and_last_good_copy() -> void:
	var path := "user://test-pause-%d.json" % OS.get_process_id()
	var settings := GameSettings.new()
	settings.options.scale = 110
	settings.options.device = GameSettings.CONTROLLER
	settings.options.vsync = false
	settings.rebind("pause_game", KEY_F6, false)
	settings.rebind("zoom_in", JOY_BUTTON_LEFT_STICK, true)
	check_eq(settings.save(path), OK)
	var loaded := GameSettings.new()
	check(loaded.read(path))
	check_eq(loaded.options, settings.options)
	check_eq(loaded.keys, settings.keys)
	check_eq(loaded.buttons, settings.buttons)
	settings.options.volume = 0
	check_eq(settings.save(path), OK)
	check(loaded.read(path + ".bak"))
	check_eq(loaded.options.volume, 100)
	var text := FileAccess.get_file_as_string(path)
	var bad := settings.copy()
	bad.options.volume = 200
	check(bad.save(path) != OK, "an invalid write cannot replace the last good settings")
	check_eq(FileAccess.get_file_as_string(path), text)
	var data: Dictionary = JSON.parse_string(text)
	var wrong_version := data.duplicate(true)
	wrong_version.version = GameSettings.VERSION + 1
	var wrong_type := data.duplicate(true)
	wrong_type.options.scale = "small"
	var duplicate := data.duplicate(true)
	duplicate.keys.rotate_left = duplicate.keys.rotate_right
	for broken: String in [text.left(20), JSON.stringify(wrong_version), JSON.stringify(wrong_type), JSON.stringify(duplicate)]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(broken)
		f.close()
		check(not loaded.read(path))
		check_eq(loaded.options.volume, 100, "bad file left the active settings untouched")
	for suffix: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(path + suffix)


func test_menu_theme_saves_older_files_get_the_default_and_unknown_names_fall_back() -> void:
	var path := "user://test-theme-%d.json" % OS.get_process_id()
	var settings := GameSettings.new()
	check_eq(settings.options.theme, MenuStyle.SKIN_NAMES[0], "Saddle Leather is the default")
	check_eq(MenuStyle.SKIN_NAMES.size(), 6)
	settings.options.theme = "Twilight"
	check_eq(settings.save(path), OK)
	var loaded := GameSettings.new()
	check(loaded.read(path))
	check_eq(loaded.options.theme, "Twilight")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	data.options.erase("theme")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	check(loaded.read(path), "a file from before menu themes still loads")
	check_eq(loaded.options.theme, MenuStyle.SKIN_NAMES[0])
	var before := MenuStyle.skin
	MenuStyle.use_skin("Tidewater")
	check_eq(MenuStyle.skin_color(MenuStyle.CARD), MenuStyle.SKINS["Tidewater"][1])
	MenuStyle.use_skin("No Such Theme")
	check_eq(MenuStyle.skin, MenuStyle.SKIN_NAMES[0])
	MenuStyle.use_skin(before)
	for suffix: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(path + suffix)
