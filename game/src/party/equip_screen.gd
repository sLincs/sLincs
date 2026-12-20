class_name EquipScreen
extends Control
## Equipment for one party member: the gear slots, the owned items that fit the chosen slot
## (rarity-colored, greyed out with the reason when the member can't wear them yet), a before and
## after stat comparison, and a live preview that CharacterArt draws for the gear being tried.
## PartyScreen opens it. It reads the Party and sends equip and unequip intents.
##
## Up and down choose. Enter, A or the right arrow opens a slot's items. Enter or A on an item wears
## it. Esc, B, the left arrow or right-click backs out one step. Q/E, PageUp/PageDown or LB/RB move
## to the previous or next member whose gear isn't story-locked.

signal closed(member_index: int)

const NOTHING := "-"  # the placeholder row when nothing in the stash fits

var db: GameData
var art: CharacterArt
var party: Party
var banner := ""
var index := 0  # party.members[index] is on screen

var _slot_buttons: Array[Button] = []
var _slot := "weapon"
var _rows: Array[Button] = []  # item list for _slot: "Remove" first when the slot holds something
var _items := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _list_title := MenuStyle.label("", "Heading")
var _candidate := {}  # {"slot", "item", "reason"} while an item row has focus; item "" takes it off
var _portrait := MenuStyle.Face.new(112)
var _figure := MenuStyle.Figure.new()
var _name := MenuStyle.label("", "Name")
var _job := MenuStyle.label("", "Small")
var _look := MenuStyle.label("", "Small")
var _vitals := MenuStyle.label("", "Small")
var _switcher := MenuStyle.label("", "Small")
var _stats_title := MenuStyle.label("", "Heading")
var _stat_cells := {}  # stat -> [before, arrow, after, change] labels
var _info := VBoxContainer.new()
var _hints := MenuStyle.label("", "Small")


## Call before adding the screen to the tree.
func setup(data: GameData, character_art: CharacterArt, p: Party, member_index: int, banner_text: String = "") -> EquipScreen:
	db = data
	art = character_art
	party = p
	index = member_index
	banner = banner_text
	return self


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = MenuStyle.make_theme()
	_build()
	_show_member()
	_slot_buttons[0].grab_focus()


func member() -> Party.Member:
	return party.members[index]


# --- layout ----------------------------------------------------------------

func _build() -> void:
	var column := MenuStyle.page(self)
	var header := HBoxContainer.new()
	column.add_child(header)
	header.add_child(MenuStyle.label("Equipment", "Title"))
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(gap)
	header.add_child(_switcher)
	if banner != "":
		header.add_child(MenuStyle.badge("%s · not story content" % banner.to_upper(), MenuStyle.DEV))

	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	column.add_child(body)

	var who := MenuStyle.panel(body, 350)
	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 14)
	who.add_child(id_row)
	id_row.add_child(_portrait)
	var id_col := VBoxContainer.new()
	id_col.alignment = BoxContainer.ALIGNMENT_CENTER
	id_row.add_child(id_col)
	id_col.add_child(_name)
	id_col.add_child(_job)
	_figure.custom_minimum_size = Vector2(300, 280)
	_figure.size_flags_vertical = SIZE_EXPAND_FILL
	who.add_child(_figure)
	for l in [_look, _vitals]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 300
		who.add_child(l)

	var gear := MenuStyle.panel(body, 500)
	gear.add_theme_constant_override("separation", 7)
	gear.add_child(MenuStyle.heading("Gear"))
	for slot in Party.GEAR_SLOTS:
		var b := MenuStyle.row_button(HBoxContainer.new(), 44)
		b.focus_entered.connect(_show_slot.bind(slot))
		b.pressed.connect(_enter_items)
		b.gui_input.connect(_on_slot_input.bind(b))
		gear.add_child(b)
		_slot_buttons.append(b)
	MenuStyle.chain(_slot_buttons)
	for b in _slot_buttons:
		b.focus_neighbor_left = ^"."
		b.focus_neighbor_right = ^"."
	var gap2 := Control.new()
	gap2.custom_minimum_size.y = 6
	gear.add_child(gap2)
	gear.add_child(_stats_title)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	gear.add_child(grid)
	for stat in BattleUnit.STATS:
		var cells := []
		grid.add_child(MenuStyle.label(stat.to_upper(), "Small"))
		for i in 4:
			var cell := MenuStyle.label("")
			cell.custom_minimum_size.x = [40, 24, 40, 56][i]
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if i != 1 else HORIZONTAL_ALIGNMENT_CENTER
			grid.add_child(cell)
			cells.append(cell)
		_stat_cells[stat] = cells

	var items := MenuStyle.panel(body)
	items.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	items.add_child(_list_title)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	items.add_child(_scroll)
	_items.size_flags_horizontal = SIZE_EXPAND_FILL
	_items.add_theme_constant_override("separation", 4)
	_scroll.add_child(_items)
	_items.sort_children.connect(_keep_selection_visible)
	items.add_child(HSeparator.new())
	_info.custom_minimum_size.y = 188
	_info.add_theme_constant_override("separation", 6)
	items.add_child(_info)
	column.add_child(_hints)


# --- what's on screen ------------------------------------------------------

func _show_member() -> void:
	var m := member()
	_name.text = Party.display_name(db, m)
	_job.text = "%s · Lv %d" % [db.get_record("jobs", m.job).get("name", m.job), m.level]
	var s := party.stats(db, m)
	_vitals.text = "HP %d    MP %d    Move %d    Jump %d" % [s.hp, s.mp, s.move, s.jump]
	var order := _switchable()
	_switcher.text = "Q ◀   %d / %d   ▶ E" % [order.find(index) + 1, order.size()] if order.size() > 1 else ""
	_refresh_slots()
	_show_slot(_slot)


func _refresh_slots() -> void:
	var m := member()
	for i in Party.GEAR_SLOTS.size():
		var slot := Party.GEAR_SLOTS[i]
		var row := HBoxContainer.new()
		var caption := MenuStyle.label(Items.slot_name(slot), "Small")
		caption.custom_minimum_size.x = 104
		row.add_child(caption)
		var item := db.get_record("items", m.gear.get(slot, ""))
		var item_name := MenuStyle.item_name(art, item, "— empty")
		item_name.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(item_name)
		if not item.is_empty():
			row.add_child(MenuStyle.label("Lv %d" % int(item.get("level", 1)), "Small"))
		_set_content(_slot_buttons[i], row)


## Opens a slot: its owned items on the right, the current numbers and look.
func _show_slot(slot: String) -> void:
	_slot = slot
	_candidate = {}
	for i in _slot_buttons.size():
		MenuStyle.mark(_slot_buttons[i], Party.GEAR_SLOTS[i] == slot)
	_fill_items()
	_refresh_try()


func _fill_items() -> void:
	MenuStyle.clear(_items)
	_scroll.scroll_vertical = 0
	_rows.clear()
	var m := member()
	var worn: String = m.gear.get(_slot, "")
	if worn != "":
		var row := HBoxContainer.new()
		row.add_child(MenuStyle.label("Remove"))
		row.add_child(MenuStyle.label("puts %s back in the stash" % db.get_record("items", worn).get("name", worn), "Small"))
		_add_row(row, "", "")
	var options := party.slot_options(db, m, _slot)
	for o in options:
		_add_row(_item_row(o), o.id, o.reason)
	if _rows.is_empty():
		_add_row(MenuStyle.label("Nothing in the stash fits this slot.", "", MenuStyle.MUTED), NOTHING, "Nothing in the stash fits this slot.")
	MenuStyle.chain(_rows)
	_list_title.text = "%s · %d owned" % [Items.slot_name(_slot).to_upper(), options.size()]


## Focus can move onto a newly opened list before the rows have their final positions.
func _keep_selection_visible() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused in _rows:
		_scroll.ensure_control_visible(focused)


func _item_row(o: Dictionary) -> HBoxContainer:
	var item := db.get_record("items", o.id)
	var row := HBoxContainer.new()
	var item_name := MenuStyle.item_name(art, item)
	if not o.enabled:
		item_name.get_child(0).add_theme_color_override("font_color", MenuStyle.COMMON)
	item_name.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(item_name)
	if int(o.count) > 1:
		row.add_child(MenuStyle.label("×%d" % o.count, "Small"))
	var too_high := int(item.get("level", 1)) > member().level
	if not o.enabled and not too_high:
		row.add_child(MenuStyle.label("Locked", "Small", MenuStyle.BAD))
	var level := MenuStyle.label("Lv %d" % int(item.get("level", 1)), "Small", MenuStyle.BAD if too_high else Color.TRANSPARENT)
	level.custom_minimum_size.x = 56
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(level)
	return row


## One row in the item list. item_id "" is Remove; NOTHING is the empty-stash placeholder.
func _add_row(content: Control, item_id: String, reason: String) -> void:
	var b := MenuStyle.row_button(content, 40)
	b.disabled = reason != ""
	if b.disabled:
		content.modulate.a = 0.6
	b.set_meta("item", item_id)
	b.focus_neighbor_left = ^"."
	b.focus_neighbor_right = ^"."
	b.focus_entered.connect(_try.bind(item_id, reason))
	b.pressed.connect(_commit.bind(item_id))
	b.gui_input.connect(_on_row_input.bind(b))
	_items.add_child(b)
	_rows.append(b)


## The gear being looked at: the focused item in its slot, else what the member wears.
func worn_preview() -> PackedStringArray:
	if _candidate.is_empty() or _candidate.reason != "":
		return member().equipment()
	return party.equipment_with(db, member(), _candidate.slot, _candidate.item)


func _try(item_id: String, reason: String) -> void:
	_candidate = {} if item_id == NOTHING else {"slot": _slot, "item": item_id, "reason": reason}
	_refresh_try()
	if item_id == NOTHING:
		_show_info("", reason)


func _refresh_try() -> void:
	var m := member()
	var cmp := {} if _candidate.is_empty() or _candidate.reason != "" else party.compare(db, m, _candidate.slot, _candidate.item)
	var worn := worn_preview()
	var look := art.dressed(db, m.unit_id, m.job, worn)
	_figure.show_frames(look.frames, art.scale_of(m.unit_id))
	_look.text = look.title
	_portrait.show_face(art.dressed_face(look, "neutral", "portraits"), Party.display_name(db, m))
	_refresh_stats(cmp)
	if _candidate.is_empty():
		_show_info(m.gear.get(_slot, ""), "", "Empty slot.")
	elif _candidate.item == "":
		_show_info(m.gear.get(_slot, ""), "", "", "Take this off and put it back in the stash.")
	else:
		_show_info(_candidate.item, _candidate.reason)
	_refresh_hints()


func _refresh_stats(cmp: Dictionary) -> void:
	var now := party.stats(db, member())
	if cmp.is_empty():
		_stats_title.text = "STATS"
	else:
		var item := db.get_record("items", _candidate.item if _candidate.item != "" else member().gear.get(_slot, ""))
		_stats_title.text = "STATS %s %s" % ["WITHOUT" if _candidate.item == "" else "WITH", str(item.get("name", "")).to_upper()]
	for stat in BattleUnit.STATS:
		var cells: Array = _stat_cells[stat]
		cells[0].text = str(now[stat])
		if cmp.is_empty():
			for i in [1, 2, 3]:
				cells[i].text = ""
			continue
		var change := int(cmp.change[stat])
		cells[1].text = "→"
		cells[2].text = str(cmp.after[stat])
		cells[3].text = "" if change == 0 else ("+%d" % change if change > 0 else "-%d" % -change)
		var tint := MenuStyle.GOOD if change > 0 else (MenuStyle.BAD if change < 0 else MenuStyle.MUTED)
		for i in [1, 2, 3]:
			cells[i].add_theme_color_override("font_color", tint)


## The item under consideration: name and rarity, slot and level, text, bonuses, and why it can't be
## worn yet. `fallback` shows instead when there is no item; `note` adds a line.
func _show_info(item_id: String, reason: String, fallback: String = "", note: String = "") -> void:
	MenuStyle.clear(_info)
	var item := db.get_record("items", item_id)
	if item.is_empty():
		_info.add_child(MenuStyle.label(fallback if fallback != "" else reason, "", MenuStyle.MUTED))
		return
	var title := MenuStyle.item_name(art, item)
	title.get_child(0).add_theme_font_size_override("font_size", 24)
	_info.add_child(title)
	var rarity := str(item.get("rarity", "common")).capitalize()
	_info.add_child(MenuStyle.label("%s %s · Lv %d" % [rarity, Items.slot_name(str(item.get("slot", ""))).to_lower(), int(item.get("level", 1))], "Small"))
	var gear_set := db.equipment_set_for(item_id)
	if not gear_set.is_empty():
		var count := 0
		var preview_count := 0
		var worn := member().equipment()
		var preview := worn_preview()
		for id in gear_set.pieces:
			if id in worn:
				count += 1
			if id in preview:
				preview_count += 1
		var job_name := str(db.get_record("jobs", gear_set.job).name)
		var line := "%s  ·  %s  ·  %d/%d worn" % [gear_set.name, job_name, count, gear_set.pieces.size()]
		if preview_count != count:
			line += " → %d/%d" % [preview_count, gear_set.pieces.size()]
		_info.add_child(MenuStyle.label(line, "Small", MenuStyle.GOLD))
	var text := MenuStyle.label(str(item.get("description", "")))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_child(text)
	var bonuses := PackedStringArray()
	for stat in BattleUnit.STATS:
		var v := int(item.get(stat, 0))
		if v != 0:
			bonuses.append("%s %s%d" % [stat.to_upper(), "+" if v > 0 else "-", absi(v)])
	if not bonuses.is_empty():
		_info.add_child(MenuStyle.label("   ".join(bonuses), "", MenuStyle.GOLD))
	if note != "":
		_info.add_child(MenuStyle.label(note, "Small"))
	if reason != "":
		_info.add_child(MenuStyle.label(reason, "", MenuStyle.BAD))


func _refresh_hints() -> void:
	if not is_inside_tree():
		return
	if get_viewport().gui_get_focus_owner() in _rows:
		_hints.text = "↑↓ Choose item   ·   Enter / A  Wear   ·   Esc / B  Back to slots"
	else:
		_hints.text = "↑↓ Choose slot   ·   Enter / A  Items   ·   Esc / B  Back   ·   Q/E  Member"


static func _set_content(b: Button, content: Control) -> void:
	var holder := b.get_child(0)
	MenuStyle.clear(holder)
	holder.add_child(content)
	MenuStyle.pass_mouse(holder)


# --- intents ---------------------------------------------------------------

## Into the item list: the first item that can be worn, else the first row (Remove or a greyed
## item, which still explains itself).
func _enter_items() -> void:
	for b in _rows:
		if not b.disabled and str(b.get_meta("item")) != "":
			b.grab_focus()
			return
	_rows[0].grab_focus()


func _commit(item_id: String) -> void:
	var m := member()
	var done := party.unequip(m, _slot) if item_id == "" else party.equip(db, m, _slot, item_id)
	if not done:
		return
	_refresh_slots()
	_slot_buttons[Party.GEAR_SLOTS.find(_slot)].grab_focus()
	_show_slot(_slot)


## Members whose gear the player may change, in roster order.
func _switchable() -> Array[int]:
	var out: Array[int] = []
	for i in party.members.size():
		if not party.members[i].gear_locked:
			out.append(i)
	return out


func switch_member(delta: int) -> void:
	var order := _switchable()
	if order.size() < 2:
		return
	index = order[posmod(order.find(index) + delta, order.size())]
	_show_member()
	_slot_buttons[Party.GEAR_SLOTS.find(_slot)].grab_focus()


## Backs out one step: from the items to the slots, from the slots to the party screen.
func back() -> void:
	if get_viewport().gui_get_focus_owner() in _rows:
		_slot_buttons[Party.GEAR_SLOTS.find(_slot)].grab_focus()
	else:
		closed.emit(index)


func _on_slot_input(event: InputEvent, b: Button) -> void:
	if event.is_action_pressed("ui_right"):
		b.accept_event()
		_enter_items()


func _on_row_input(event: InputEvent, b: Button) -> void:
	if event.is_action_pressed("ui_left"):
		b.accept_event()
		back()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
	elif event.is_action_pressed("menu_prev") or event.is_action_pressed("menu_next"):
		get_viewport().set_input_as_handled()
		switch_member(-1 if event.is_action_pressed("menu_prev") else 1)


## Right-click backs out from anywhere on the page, even over a button.
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		back()
