class_name SettingsMenu
extends VBoxContainer
## Edit a copy. Cancel leaves the live game and the file untouched.

signal applied(settings: GameSettings)
signal cancelled

var draft: GameSettings
var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _values := {}
var _sliders := {}
var _key_labels := {}
var _pad_labels := {}
var _status := Label.new()
var _capture := ""
var _pad := false
var _saved_skin := ""  # the menu theme to restore if this closes without applying


func _init(current: GameSettings) -> void:
	draft = current.copy()
	_saved_skin = MenuStyle.skin


func _ready() -> void:
	custom_minimum_size = Vector2(854, 662)
	var header := HBoxContainer.new()
	add_child(header)
	PauseTheme.label(header, "Settings", "Heading").custom_minimum_size.x = 244
	for title: String in ["Controls", "Gameplay", "Display & audio"]:
		var tab := PauseTheme.button(header, title, _show_page.bind(_tabs.size()), "Tab")
		tab.toggle_mode = true
		_tabs.append(tab)
	add_child(HSeparator.new())
	_build_controls(_page())
	for group: Dictionary in [GameSettings.GAME, GameSettings.DISPLAY]:
		var page := _page()
		for id in group:
			_build_option(page, id, group[id])
	add_child(HSeparator.new())
	_status.theme_type_variation = "Hint"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_status)
	var footer := HBoxContainer.new()
	add_child(footer)
	PauseTheme.button(footer, "Restore defaults", _reset)
	PauseTheme.button(footer, "Cancel", cancelled.emit)
	PauseTheme.button(footer, "Apply settings", _apply, "Primary")
	Input.joy_connection_changed.connect(func(_device: int, _connected: bool) -> void:
		if _capture == "":
			_status.text = _help())
	_refresh()
	_show_page(0)


## Closing without Apply puts back the menu theme the preview changed.
func _exit_tree() -> void:
	if _saved_skin != "":
		MenuStyle.use_skin(_saved_skin, get_tree().root)


func _page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(page)
	_pages.append(page)
	return page


func _show_page(index: int) -> void:
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == index)
		_pages[i].visible = i == index
	_tabs[index].grab_focus()
	_status.text = _help()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event.is_action_pressed("menu_prev") or event.is_action_pressed("menu_next")):
		return
	get_viewport().set_input_as_handled()
	var current := _tabs.find_custom(func(tab: Button) -> bool: return tab.button_pressed)
	_show_page(posmod(current + (-1 if event.is_action_pressed("menu_prev") else 1), _tabs.size()))


func _help() -> String:
	if _pages[0].visible:
		if draft.options.device == GameSettings.CONTROLLER and Input.get_connected_joypads().is_empty():
			return "No controller detected. Keyboard & mouse will work until one connects."
		return "Select a binding to change it.   ·   Q/E or LB/RB switch tabs."
	return "Use the arrows to adjust a setting.   ·   Q/E or LB/RB switch tabs."


func _build_controls(page: VBoxContainer) -> void:
	_build_option(page, "device", GameSettings.DEVICE)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 4)
	page.add_child(grid)
	PauseTheme.label(grid, "BATTLE ACTION", "Caption").custom_minimum_size.x = 328
	PauseTheme.label(grid, "KEYBOARD", "Caption", true)
	PauseTheme.label(grid, "CONTROLLER", "Caption", true)
	for action: String in GameSettings.ACTIONS:
		PauseTheme.label(grid, GameSettings.ACTIONS[action][0])
		for pad: bool in [false, true]:
			var button := PauseTheme.button(grid, "", _listen.bind(action, pad), "Binding")
			button.custom_minimum_size = Vector2(230, 32)
			var labels := _pad_labels if pad else _key_labels
			labels[action] = button


func _build_option(page: Control, id: String, spec: Array) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 44 if id == "device" else 56
	page.add_child(row)
	PauseTheme.label(row, spec[0]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if id in ["volume", "scale"]:
		var slider := HSlider.new()
		slider.custom_minimum_size = Vector2(310, 36)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.min_value = spec[2].front()
		slider.max_value = spec[2].back()
		slider.step = spec[2][1] - spec[2][0]
		slider.value_changed.connect(func(value: float) -> void:
			draft.options[id] = int(value)
			_refresh())
		row.add_child(slider)
		_sliders[id] = slider
		var number := PauseTheme.label(row, "", "", true)
		number.custom_minimum_size.x = 72
		_values[id] = number
		return
	var previous := PauseTheme.button(row, "◀", _step.bind(id, spec[2], -1))
	var value := PauseTheme.button(row, "", _step.bind(id, spec[2], 1))
	var next := PauseTheme.button(row, "▶", _step.bind(id, spec[2], 1))
	for arrow: Button in [previous, next]:
		arrow.focus_mode = Control.FOCUS_NONE
		arrow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		arrow.custom_minimum_size.x = 48
	value.custom_minimum_size.x = 274
	value.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	value.gui_input.connect(func(event: InputEvent) -> void:
		if GameSettings.step_pressed(event, "ui_left") or GameSettings.step_pressed(event, "ui_right"):
			value.accept_event()
			_step(id, spec[2], -1 if event.is_action_pressed("ui_left", true) else 1))
	_values[id] = value


func _step(id: String, choices: Array, dir: int) -> void:
	var index := choices.find(draft.options[id])
	draft.options[id] = choices[posmod(index + dir, choices.size())]
	if id == "theme":
		MenuStyle.use_skin(draft.options.theme, get_tree().root)  # preview it on every open panel
	_values[id].grab_focus()
	_refresh()


func _refresh() -> void:
	for id in _sliders:
		_sliders[id].set_value_no_signal(draft.options[id])
	for id in _values:
		var value: Variant = draft.options[id]
		var text := str(value)
		if value is bool:
			text = "On" if value else "Off"
		elif id in ["scale", "volume", "speed"]:
			text += "%"
		elif id == "fps":
			text = "Unlimited" if value == 0 else "%d FPS" % value
		_values[id].text = text
	_values.size.get_parent().visible = draft.options.window == "Windowed"
	for action in GameSettings.ACTIONS:
		_key_labels[action].text = draft.binding(action, false)
		_pad_labels[action].text = draft.binding(action, true)
	_status.text = _help()


func _listen(action: String, pad: bool) -> void:
	_capture = action
	_pad = pad
	var labels := _pad_labels if pad else _key_labels
	labels[action].text = "Waiting…"
	_status.text = "Press %s. Used inputs swap places. Esc or right-click cancels." % ("a button" if pad else "a key")


## Called before Godot handles focus or button shortcuts. Swallow releases and stick drift too.
func capturing(event: InputEvent) -> bool:
	if _capture == "":
		return false
	var right_click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
	if right_click or (event.is_action_pressed("ui_cancel") and (event is InputEventKey or not _pad)):
		_capture = ""
		_refresh()
		return true
	var code: int
	if _pad and event is InputEventJoypadButton and event.pressed:
		code = event.button_index
	elif not _pad and event is InputEventKey and event.pressed and not event.echo:
		if event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
			return true
		code = event.keycode
	else:
		return true
	if not GameSettings.valid_binding(code, _pad):
		_status.text = "That input is reserved. Try another, or press Esc to cancel."
		return true
	var message := draft.rebind(_capture, code, _pad)
	_capture = ""
	_refresh()
	if message != "":
		_status.text = message
	return true


func _reset() -> void:
	draft = GameSettings.new()
	MenuStyle.use_skin(draft.options.theme, get_tree().root)
	_refresh()
	_status.text = "All settings and bindings reset. Apply to keep the defaults."


func _apply() -> void:
	var err := draft.save()
	if err != OK:
		_status.text = "Could not save settings. %s" % error_string(err)
		return
	_saved_skin = ""
	applied.emit(draft)
