class_name TownMenu
extends Control
## The options for the town the party stands in, opened from the world map with Enter town.
## Save game works only in large towns (capitals, crowned on the map). Elsewhere it stays greyed
## out with the reason. Load game, Party, Return to title and Quit work in every town.

signal party_requested
signal loaded(journey: WorldTravel)
signal title_requested
signal quit_requested
signal closed

## Each way out of the game: the question, then the confirming button.
const LEAVE := {
	"title": ["Return to the title screen?", "Return to title"],
	"quit": ["Quit the game?", "Quit"],
}

var journey: WorldTravel
var art: CharacterArt
var save_button: Button
var load_button: Button
var party_button: Button
var reason := MenuStyle.label("", "Hint")
var slots: SaveMenu  # the open slot list
var _frame := PanelContainer.new()
var _main := VBoxContainer.new()
var _ask: VBoxContainer  # the Return to title or Quit confirmation
var _return_focus: Control


func _init(world: WorldTravel, character_art: CharacterArt) -> void:
	journey = world
	art = character_art


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("07101fa8")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.theme = PauseTheme.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.add_child(_frame)
	_frame.draw.connect(PauseTheme.draw_frame.bind(_frame))
	_frame.add_child(_main)
	_main.custom_minimum_size.x = 440
	var town := journey.db.get_record("settlements", journey.current)
	var kingdom: String = journey.db.get_record("kingdoms", town.kingdom).name
	PauseTheme.label(_main, town.name, "Heading", true)
	PauseTheme.label(_main, "%s   ·   %s" % [kingdom, "Large town" if town.major else "Town"], "Caption", true)
	PauseTheme.ornament(_main)
	save_button = PauseTheme.button(_main, "Save game", _open_slots.bind(true), "Choice")
	reason.text = journey.save_problem()
	if reason.text != "":
		reason.text += " Large towns have a crown on the map."
		save_button.disabled = true
		save_button.focus_mode = FOCUS_NONE
		save_button.tooltip_text = reason.text
	reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reason.visible = save_button.disabled
	_main.add_child(reason)
	load_button = PauseTheme.button(_main, "Load game", _open_slots.bind(false), "Choice")
	party_button = PauseTheme.button(_main, "Party", party_requested.emit, "Choice")
	PauseTheme.button(_main, "Return to title", _confirm.bind("title"), "Choice")
	PauseTheme.button(_main, "Quit", _confirm.bind("quit"), "Choice")
	PauseTheme.button(_main, "Leave town", closed.emit, "Choice")
	var choices: Array = []
	for b: Button in _main.find_children("*", "Button", false, false):
		b.custom_minimum_size.y = 54
		if not b.disabled:
			b.mouse_entered.connect(b.grab_focus)
			choices.append(b)
	MenuStyle.chain(choices)
	(choices[0] as Button).grab_focus()


## Esc, B or right-click: back out one step, then leave the town.
func back() -> void:
	if slots != null:
		slots.back()
	elif _ask != null:
		_close(_ask)
		_ask = null
	else:
		closed.emit()


## Gives focus back to Party after the party menu closes over the town.
func focus_party() -> void:
	party_button.grab_focus()


func _open_slots(saving: bool) -> void:
	if saving and journey.save_problem() != "":
		return
	slots = SaveMenu.new(journey.db, art, journey if saving else null, true)
	slots.closed.connect(func() -> void:
		_close(slots)
		slots = null)
	slots.loaded.connect(loaded.emit)
	_push(slots)


func _confirm(choice: String) -> void:
	_ask = VBoxContainer.new()
	_ask.add_theme_constant_override("separation", 18)
	_ask.custom_minimum_size.x = 520
	PauseTheme.label(_ask, LEAVE[choice][0], "Heading", true)
	PauseTheme.label(_ask, "Progress since your last save will be lost.", "", true)
	PauseTheme.ornament(_ask)
	var row := HBoxContainer.new()
	_ask.add_child(row)
	var cancel := PauseTheme.button(row, "Cancel", back)
	var leave: Signal = title_requested if choice == "title" else quit_requested
	PauseTheme.button(row, LEAVE[choice][1], leave.emit, "Primary")
	for b: Button in row.get_children():
		b.mouse_entered.connect(b.grab_focus)
	_push(_ask)
	cancel.grab_focus()


func _push(page: Control) -> void:
	_return_focus = get_viewport().gui_get_focus_owner()
	_main.hide()
	_frame.add_child(page)


func _close(page: Control) -> void:
	page.hide()
	page.queue_free()
	_main.show()
	if is_instance_valid(_return_focus):
		_return_focus.grab_focus()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var right_click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
	if right_click or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
