class_name SaveMenu
extends VBoxContainer
## The five save slots, shown inside the town menu or on the title screen. Saving writes the given
## journey (only possible in a large town, see WorldTravel.save_problem). Loading picks any slot
## that reads back. Overwriting a slot, and loading over a journey in progress, ask first.
## SaveGame holds the files; this only shows them. Place it under a PauseTheme.

signal loaded(journey: WorldTravel)
signal closed

var db: GameData
var art: CharacterArt
var journey: WorldTravel  # what Save writes; null when the menu loads
var discard_warning := false  # loading replaces a journey in progress
var rows: Array[Button] = []
var status := MenuStyle.label("", "Hint")
var _list := VBoxContainer.new()
var _back: Button
var _ask: VBoxContainer  # an open confirmation, which replaces the list
var _ask_slot := 1
var _slots: Array[Dictionary] = []


func _init(data: GameData, character_art: CharacterArt, to_save: WorldTravel = null, warn: bool = false) -> void:
	db = data
	art = character_art
	journey = to_save
	discard_warning = warn


func _ready() -> void:
	custom_minimum_size.x = 820
	add_theme_constant_override("separation", 8)
	PauseTheme.label(self, "Save game" if journey != null else "Load game", "Heading", true)
	var note := "Saving in %s" % db.get_record("settlements", journey.current).name if journey != null else "Choose a journey to continue"
	PauseTheme.label(self, note, "Caption", true)
	PauseTheme.ornament(self)
	_list.add_theme_constant_override("separation", 6)
	add_child(_list)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(status)
	_back = PauseTheme.button(self, "Back", back)
	_back.size_flags_horizontal = SIZE_SHRINK_CENTER
	_back.custom_minimum_size.x = 220
	_back.mouse_entered.connect(_back.grab_focus)
	refresh()
	_focus(0)


## Rereads every slot and rebuilds the rows.
func refresh() -> void:
	_slots = SaveGame.slots(db)
	MenuStyle.clear(_list)
	rows.clear()
	for info in _slots:
		var row := MenuStyle.row_button(_summary(info), 92)
		row.pressed.connect(_choose.bind(info.slot))
		if journey == null and info.status != "ok":
			row.disabled = true
			row.focus_mode = FOCUS_NONE
			row.mouse_entered.disconnect(row.grab_focus)
			row.modulate.a = 0.55
		_list.add_child(row)
		rows.append(row)
	var usable: Array = rows.filter(func(b: Button) -> bool: return not b.disabled)
	usable.append(_back)
	MenuStyle.chain(usable)
	if journey == null and usable.size() == 1:
		status.text = "No saved journeys yet. Save in a large town on the world map."


## Esc, B or right-click: closes a confirmation, else the slot list.
func back() -> void:
	if _ask != null:
		_close_ask()
	else:
		closed.emit()


func _focus(slot_index: int) -> void:
	for i in range(slot_index, rows.size()):
		if not rows[i].disabled:
			rows[i].grab_focus()
			return
	_back.grab_focus()


## Slot number, the leader's face, chapter and place, party, play time and when it was saved.
func _summary(info: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var number := PauseTheme.label(row, str(info.slot), "Heading")
	number.custom_minimum_size.x = 34
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var face := MenuStyle.Face.new(72)
	row.add_child(face)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 2)
	row.add_child(text)
	if info.status != "ok":
		PauseTheme.label(text, "Empty slot" if info.status == "empty" else "Damaged save", "")
		PauseTheme.label(text, "Nothing saved here yet." if info.status == "empty" else "This file can't be read. Saving here replaces it.", "Hint")
		return row
	var w: WorldTravel = info.journey
	var town := db.get_record("settlements", w.current)
	var chapter: String = ["I", "II", "III", "IV"][w.kingdoms().size() - 1]
	PauseTheme.label(text, "Chapter %s   ·   %s, %s" % [chapter, town.name, db.get_record("kingdoms", town.kingdom).name])
	var people := "%d member%s" % [w.party.members.size(), "" if w.party.members.size() == 1 else "s"]
	var leader := w.party.member("lincs")
	if leader == null and not w.party.members.is_empty():
		leader = w.party.members[0]
	if leader != null:
		people = "%s  Lv %d   ·   %s" % [Party.display_name(db, leader), leader.level, people]
		var look := art.dressed(db, leader.unit_id, leader.job, leader.equipment(), false)
		face.show_face(art.dressed_face(look, "neutral", "portraits"), Party.display_name(db, leader))
	PauseTheme.label(text, "%s   ·   %s GP" % [people, MenuStyle.thousands(w.party.gp)], "Hint")
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(right)
	PauseTheme.label(right, "Played  " + SaveGame.clock(w.playtime), "Caption").horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	PauseTheme.label(right, SaveGame.when(info.saved_at), "Hint").horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return row


func _choose(slot: int) -> void:
	var info: Dictionary = _slots[slot - 1]
	if journey != null:
		if info.status == "empty":
			_save(slot)
		else:
			var what := "the save in Slot %d" % slot if info.status == "ok" else "the damaged file in Slot %d" % slot
			_confirm("Overwrite Slot %d?" % slot, "This journey replaces %s." % what, "Overwrite", _save.bind(slot), slot)
	elif info.status == "ok":
		if discard_warning:
			_confirm("Load Slot %d?" % slot, "Progress since your last save will be lost.", "Load", _load.bind(slot), slot)
		else:
			_load(slot)


func _save(slot: int) -> void:
	_close_ask()
	var err := SaveGame.write(db, slot, journey)
	refresh()
	_focus(slot - 1)
	if err != OK:
		status.text = "Couldn't save to Slot %d. %s" % [slot, error_string(err)]
		return
	status.text = "Journey saved to Slot %d." % slot


func _load(slot: int) -> void:
	var info := SaveGame.read(db, slot)
	if info.status != "ok":
		_close_ask()
		refresh()
		status.text = "Slot %d can't be loaded any more." % slot
		return
	loaded.emit(info.journey)


func _confirm(question: String, detail: String, action_text: String, action: Callable, slot: int) -> void:
	_list.hide()
	status.hide()
	_back.hide()
	_ask = VBoxContainer.new()
	_ask.add_theme_constant_override("separation", 18)
	add_child(_ask)
	PauseTheme.label(_ask, question, "Heading", true)
	PauseTheme.label(_ask, detail, "", true)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_ask.add_child(buttons)
	var cancel := PauseTheme.button(buttons, "Cancel", _close_ask)
	var ok := PauseTheme.button(buttons, action_text, action, "Primary")
	for b: Button in [cancel, ok]:
		b.size_flags_horizontal = SIZE_FILL
		b.custom_minimum_size.x = 220
		b.mouse_entered.connect(b.grab_focus)
	_ask_slot = slot
	cancel.grab_focus()


func _close_ask() -> void:
	if _ask == null:
		return
	_ask.hide()
	_ask.queue_free()
	_ask = null
	_list.show()
	status.show()
	_back.show()
	_focus(_ask_slot - 1)
