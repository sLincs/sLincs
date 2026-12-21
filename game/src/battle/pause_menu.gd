class_name PauseMenu
extends CanvasLayer
## One modal layer above the frozen board. The battle keeps its current phase, including
## dialogue, ability previews, AI timers and in-flight movement.

signal settings_applied(settings: GameSettings)
signal resumed
signal restart_requested

## Each way out of the battle: the question, then the confirming button.
const LEAVE := {
	"restart": ["Restart battle?", "Restart"],
	"title": ["Return to the title screen?", "Return to title"],
	"quit": ["Quit to desktop?", "Quit to desktop"],
}

var _settings: GameSettings
var _hud: BattleHud
var _previous_focus: Control
var _frame := PanelContainer.new()
var _main := HBoxContainer.new()
var _submenu: Control
var _return_to: Control


func open(hud: BattleHud, settings: GameSettings, state: BattleState, art: CharacterArt, turn: int) -> void:
	layer = hud.layer + 1
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_hud = hud
	_settings = settings
	_previous_focus = get_viewport().gui_get_focus_owner()
	hud.hide()
	get_tree().paused = true
	settings.install_menu_inputs()

	var shade := ColorRect.new()
	shade.color = Color("07101fc2")
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.theme = PauseTheme.new()
	add_child(center)
	center.add_child(_frame)
	_frame.draw.connect(PauseTheme.draw_frame.bind(_frame))
	_frame.add_child(_main)
	_main.add_theme_constant_override("separation", 36)
	var menu := VBoxContainer.new()
	menu.custom_minimum_size = Vector2(286, 358)
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	_main.add_child(menu)
	PauseTheme.label(menu, "Paused", "Title", true)
	PauseTheme.ornament(menu)
	var resume := PauseTheme.button(menu, "Resume", _resume, "Choice")
	PauseTheme.button(menu, "Settings", _show_settings, "Choice")
	PauseTheme.button(menu, "Restart battle", _confirm.bind("restart"), "Choice")
	PauseTheme.button(menu, "Return to title", _confirm.bind("title"), "Choice")
	PauseTheme.button(menu, "Quit to desktop", _confirm.bind("quit"), "Choice")
	var choices := menu.find_children("*", "Button", false, false)
	for choice: Button in choices:
		choice.custom_minimum_size.y = 54
		choice.mouse_entered.connect(choice.grab_focus)
	MenuStyle.chain(choices)
	_main.add_child(VSeparator.new())
	_build_summary(state, art, turn)
	resume.grab_focus()


func _build_summary(state: BattleState, art: CharacterArt, turn: int) -> void:
	var summary := VBoxContainer.new()
	summary.custom_minimum_size.x = 504
	summary.alignment = BoxContainer.ALIGNMENT_CENTER
	_main.add_child(summary)
	var location := state.map.name.to_upper() if state.map.name != state.name else "SKIRMISH"
	if turn > 0:
		location += "     ·     TURN %d" % turn
	PauseTheme.label(summary, location, "Caption", true)
	PauseTheme.label(summary, state.name, "Heading", true)
	if not state.objective.is_empty():
		PauseTheme.label(summary, "◆   " + state.objective, "", true)
	PauseTheme.ornament(summary)
	var party := HBoxContainer.new()
	party.alignment = BoxContainer.ALIGNMENT_CENTER
	summary.add_child(party)
	for unit in state.units:
		if unit.team != "player" or not unit.on_field():
			continue
		var member := VBoxContainer.new()
		member.add_theme_constant_override("separation", 4)
		party.add_child(member)
		var portrait := MenuStyle.Face.new(90)
		var gear := art.dressed(state.db, unit.data_id, unit.job, unit.equipment, false)
		var face := art.dressed_face(gear, "worry" if unit.is_down() else "neutral", "portraits", true)
		portrait.show_face(face, unit.display_name)
		member.add_child(portrait)
		PauseTheme.label(member, unit.display_name, "", true)
		var bar := ProgressBar.new()
		bar.max_value = unit.max_hp
		bar.value = unit.hp
		bar.show_percentage = false
		bar.custom_minimum_size.y = 5
		member.add_child(bar)
		var hp := "KO %d" % unit.ko_turns if unit.is_down() else "%d / %d" % [unit.hp, unit.max_hp]
		PauseTheme.label(member, hp, "Health", true)


func _push(page: Control) -> void:
	_return_to = get_viewport().gui_get_focus_owner()
	_main.hide()
	_submenu = page
	_frame.add_child(page)


func _back() -> void:
	if _submenu == null:
		_resume()
		return
	_submenu.hide()
	_submenu.queue_free()
	_submenu = null
	_main.show()
	_return_to.grab_focus()


func _show_settings() -> void:
	var page := SettingsMenu.new(_settings)
	page.cancelled.connect(_back)
	page.applied.connect(func(saved: GameSettings) -> void:
		_settings = saved
		_settings.install_menu_inputs()
		settings_applied.emit(saved)
		_back())
	_push(page)


func _confirm(choice: String) -> void:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 18)
	PauseTheme.label(page, LEAVE[choice][0], "Heading", true)
	PauseTheme.label(page, "All progress in this battle will be lost." if choice == "restart" else "Unsaved progress will be lost.", "", true)
	PauseTheme.ornament(page)
	var row := HBoxContainer.new()
	row.custom_minimum_size.x = 450
	page.add_child(row)
	var cancel := PauseTheme.button(row, "Cancel", _back)
	PauseTheme.button(row, LEAVE[choice][1], _leave.bind(choice))
	_push(page)
	cancel.grab_focus()


func _leave(choice: String) -> void:
	_resume()
	match choice:
		"quit":
			get_tree().quit()
		"title":
			get_tree().change_scene_to_file(TitleScreen.SCENE)
		_:
			restart_requested.emit()


func _resume() -> void:
	hide()
	get_tree().paused = false
	resumed.emit()
	_hud.show()
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	queue_free()


func _input(event: InputEvent) -> void:
	if _submenu is SettingsMenu and _submenu.capturing(event):
		get_viewport().set_input_as_handled()
		return
	var right_click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
	if right_click or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()


func _unhandled_input(event: InputEvent) -> void:
	# Give focused buttons priority if Pause was rebound to a standard menu key.
	if event.is_action_pressed("pause_game"):
		get_viewport().set_input_as_handled()
		_back()
