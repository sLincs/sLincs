class_name ItemsScreen
extends VBoxContainer
## The party's shared stash: every item with what it can do (Use, Throw, Equip), filters for each
## kind, and the way to drop, empty or destroy what the party no longer wants. PartyScreen opens
## it. It reads the Party and sends discard intents; Party and Items hold the rules.
##
## PartyScreen supplies the tab bar, backdrop, shared totals and theme.
##
## Q/E, PageUp/PageDown or LB/RB change the filter, and the filter tabs take clicks. Up and down
## choose an item. Enter or A starts its discard (Drop, Empty or Destroy), which asks before
## anything leaves the stash. Esc, B or right-click backs out one step.

signal closed
signal stash_changed

const NOTHING := "-"  # the placeholder row when nothing matches the filter
## List order: potions, miscellaneous items, quest items, throwing items, then gear.
const SLOT_ORDER: PackedStringArray = ["consumable", "misc", "quest", "throwing", "weapon", "shield", "head", "armor", "hands", "legs", "feet", "amulet", "ring", "belt"]

var db: GameData
var art: CharacterArt
var party: Party
var filter := "all"

var _tabs := {}  # filter id -> Button
var _rows: Array[Button] = []
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _list_title := MenuStyle.label("", "Heading")
var _info := VBoxContainer.new()
var _action := Button.new()  # Drop, Empty or Destroy for the item on show
var _reason := MenuStyle.label("", "Small", MenuStyle.BAD)
var _confirm := VBoxContainer.new()
var _confirm_text := MenuStyle.label("")
var _confirm_buttons: Array[Button] = []  # one, all, cancel
var _hints := MenuStyle.label("", "Small")
var _item := ""  # the item on show
var _shown_inventory: Dictionary[String, int] = {}


## Call before adding the screen to the tree.
func setup(data: GameData, character_art: CharacterArt, p: Party) -> ItemsScreen:
	db = data
	art = character_art
	party = p
	return self


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build()
	show_filter(filter)


# --- layout ----------------------------------------------------------------

func _build() -> void:
	add_theme_constant_override("separation", 14)
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 8)
	add_child(tabs)
	for id: String in Items.FILTERS:
		var b := Button.new()
		b.focus_mode = FOCUS_NONE  # Q/E and clicks change the filter; arrows stay in the list
		b.custom_minimum_size = Vector2(96, 40)
		b.set_meta("filter", id)
		b.pressed.connect(show_filter.bind(id))
		tabs.add_child(b)
		_tabs[id] = b

	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)
	var left := MenuStyle.panel(body)
	left.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	left.add_child(_list_title)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	# The filter bar can wrap while a tab is being shown. Restore focus after layout settles.
	_scroll.resized.connect(_reveal_selection, CONNECT_DEFERRED)
	_list.sort_children.connect(_reveal_selection, CONNECT_DEFERRED)
	left.add_child(_scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	_scroll.add_child(_list)

	var right := MenuStyle.panel(body, 560)
	_info.size_flags_vertical = SIZE_EXPAND_FILL
	_info.add_theme_constant_override("separation", 8)
	right.add_child(_info)
	right.add_child(HSeparator.new())
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 14)
	right.add_child(action_row)
	_action.custom_minimum_size = Vector2(176, 50)
	_action.focus_mode = FOCUS_NONE
	_action.pressed.connect(_ask)
	action_row.add_child(_action)
	_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reason.size_flags_horizontal = SIZE_EXPAND_FILL
	action_row.add_child(_reason)
	_confirm.visible = false
	_confirm.add_theme_constant_override("separation", 10)
	right.add_child(_confirm)
	_confirm_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm.add_child(_confirm_text)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	_confirm.add_child(buttons)
	for i in 3:
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 46)
		b.mouse_entered.connect(b.grab_focus)
		buttons.add_child(b)
		_confirm_buttons.append(b)
	_confirm_buttons[0].pressed.connect(_discard.bind(false))
	_confirm_buttons[1].pressed.connect(_discard.bind(true))
	_confirm_buttons[2].pressed.connect(_cancel_confirm)
	for i in 3:
		var b := _confirm_buttons[i]
		b.focus_neighbor_top = ^"."
		b.focus_neighbor_bottom = ^"."
	add_child(_hints)


# --- what's on screen ------------------------------------------------------

## Items in the stash under a filter, in list order.
func items_in(filter_id: String) -> PackedStringArray:
	var ids: Array = party.inventory.keys().filter(func(id: String) -> bool:
		return party.owned(id) > 0 and Items.in_filter(db.get_record("items", id), filter_id))
	ids.sort_custom(_lists_before)
	return PackedStringArray(ids)


## Potions and throwing items first, then gear in slot order; rarer, then higher level, then name.
func _lists_before(a: String, b: String) -> bool:
	var ia := db.get_record("items", a)
	var ib := db.get_record("items", b)
	var sa := SLOT_ORDER.find(str(ia.get("slot", "")))
	var sb := SLOT_ORDER.find(str(ib.get("slot", "")))
	if sa != sb:
		return sa < sb
	if Party.rarity_rank(ia) != Party.rarity_rank(ib):
		return Party.rarity_rank(ia) > Party.rarity_rank(ib)
	if int(ia.get("level", 1)) != int(ib.get("level", 1)):
		return int(ia.get("level", 1)) > int(ib.get("level", 1))
	if str(ia.get("name", "")) != str(ib.get("name", "")):
		return str(ia.get("name", "")) < str(ib.get("name", ""))
	return a < b


## Shows a filter's items and focuses the first one.
func show_filter(filter_id: String) -> void:
	filter = filter_id
	_refresh(0)


## Rebuilds the counts and list (gear may have moved in or out of the stash) and focuses the item on
## show, or the one now in its place.
func refresh() -> void:
	var row := _row_of(_item)
	if party.inventory == _shown_inventory:
		_cancel_confirm(false)
		var target := row if row != null else _rows[0]
		target.grab_focus()
		return
	_refresh(maxi(0, _rows.find(row)), _item)


## Rebuilds the tabs, counts and list, keeping the selection near `index`.
func _refresh(index: int, preferred: String = "") -> void:
	_shown_inventory = party.inventory.duplicate()
	_cancel_confirm(false)
	for id: String in _tabs:
		var b: Button = _tabs[id]
		b.text = "%s  %d" % [Items.FILTERS[id][0], items_in(id).size()]
		MenuStyle.mark(b, id == filter)
	MenuStyle.clear(_list)
	_scroll.scroll_vertical = 0
	_rows.clear()
	var ids := items_in(filter)
	if preferred in ids:
		index = ids.find(preferred)
	for id in ids:
		_add_row(_row_content(id), id)
	if ids.is_empty():
		var empty := MenuStyle.label("Nothing here. Find items in chests, gems and battle spoils.", "", MenuStyle.MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_add_row(empty, NOTHING)
	MenuStyle.chain(_rows)
	_list_title.text = "%s · %d" % [str(Items.FILTERS[filter][0]).to_upper(), ids.size()]
	if ids.is_empty():
		_show_item("")
	_rows[clampi(index, 0, _rows.size() - 1)].grab_focus()


func _reveal_selection() -> void:
	if not is_visible_in_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused in _rows:
		_scroll.ensure_control_visible(focused)


func _row_content(id: String) -> HBoxContainer:
	var item := db.get_record("items", id)
	var row := HBoxContainer.new()
	var item_name := MenuStyle.item_name(art, item)
	item_name.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(item_name)
	var uses := MenuStyle.label(" · ".join(Items.uses(item)), "Small")
	uses.custom_minimum_size.x = 170
	row.add_child(uses)
	var count := MenuStyle.label("×%d" % party.owned(id), "", MenuStyle.GOLD)
	count.custom_minimum_size.x = 56
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(count)
	return row


func _add_row(content: Control, id: String) -> void:
	var b := MenuStyle.row_button(content, 42)
	b.set_meta("item", id)
	b.focus_neighbor_left = ^"."
	b.focus_neighbor_right = ^"."
	if id == NOTHING:
		b.disabled = true
	else:
		b.focus_entered.connect(_show_item.bind(id))
		b.pressed.connect(_ask)
	_list.add_child(b)
	_rows.append(b)


## The item on show: name, rarity, type and level, text, bonuses, what it can do, and its discard
## action.
func _show_item(id: String) -> void:
	_item = id
	_cancel_confirm(false)
	MenuStyle.clear(_info)
	var item := db.get_record("items", id)
	if item.is_empty():
		_info.add_child(MenuStyle.label("No item selected.", "", MenuStyle.MUTED))
		_action.text = "Discard"
		_action.disabled = true
		_reason.text = ""
		_refresh_hints()
		return
	var title := MenuStyle.item_name(art, item)
	title.get_child(0).add_theme_font_size_override("font_size", 26)
	_info.add_child(title)
	var slot := str(item.get("slot", ""))
	_info.add_child(MenuStyle.label("%s %s · Lv %d · ×%d in the stash" % [str(item.get("rarity", "common")).capitalize(), Items.slot_name(slot).to_lower(), int(item.get("level", 1)), party.owned(id)], "Small"))
	var text := MenuStyle.label(str(item.get("description", "")))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_child(text)
	var bonuses := PackedStringArray()
	for stat in ["hp", "mp"]:
		var amount := int(item.get("restore_" + stat, 0))
		if amount > 0:
			bonuses.append("%s +%d" % [stat.to_upper(), amount])
	for stat in BattleUnit.STATS:
		var v := int(item.get(stat, 0))
		if v != 0:
			bonuses.append("%s %s%d" % [stat.to_upper(), "+" if v > 0 else "-", absi(v)])
	if not bonuses.is_empty():
		_info.add_child(MenuStyle.label("   ".join(bonuses), "", MenuStyle.GOLD))
	var lines := use_lines(item)
	if not lines.is_empty():
		_info.add_child(MenuStyle.heading("Uses"))
	for line in lines:
		var l := MenuStyle.label("•  " + line)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_info.add_child(l)
	var verb := Items.discard_verb(item)
	_action.text = verb if verb != "" else "Keep"
	var reason := party.discard_problem(db, id)
	_action.disabled = reason != ""
	_reason.text = reason
	_refresh_hints()


## One line per way to use the item, in the words of the battle commands.
func use_lines(item: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var area := int(item.get("area", 0))
	var splash := ", splashing the tiles beside the target" if area == 1 else (", splashing %d tiles around the target" % area if area > 1 else "")
	var job := str(db.get_record("jobs", "chemist").name)
	if Items.is_potion(item):
		var problem := Items.command_problem(item, "item")
		if problem != "":
			return PackedStringArray([problem])
		var use := db.get_record("abilities", "item")
		out.append("Use with %s (%s Lv %d) on yourself or a unit next to you%s." % [use.name, job, use.unlock_level, splash])
	if Items.can_throw(item):
		var skill := db.get_record("abilities", "throw")
		out.append("Throw up to %d tiles with %s (%s Lv %d). It's used up." % [skill.range, skill.name, job, skill.unlock_level])
		if not Items.is_potion(item):
			var effect := db.get_record("abilities", str(item.ability))
			var hit := "Hits as if wielded" if effect.is_empty() else "Casts %s" % effect.name
			out.append("%s%s." % [hit, splash])
	if Items.can_equip(item):
		out.append("Choose a unit under Units, then Equip → %s." % Items.slot_name(str(item.slot)))
	if Items.discard_verb(item) == "":
		out.append("The party keeps it: it can't be discarded or thrown.")
	return out


func _refresh_hints() -> void:
	if not is_inside_tree():
		return
	if _confirm.visible:
		_hints.text = "←→ Choose   ·   Enter / A  Confirm   ·   Esc / B  Cancel"
	else:
		var discard := "" if _action.disabled else "Enter / A  %s   ·   " % _action.text
		_hints.text = "↑↓ Choose item   ·   %sQ/E or LB/RB  Filter   ·   Esc / B  Close" % discard


# --- intents ---------------------------------------------------------------

## Asks before the item on show leaves the stash: one copy, all of them, or cancel.
func _ask() -> void:
	if _item == "" or party.discard_problem(db, _item) != "":
		return
	var item := db.get_record("items", _item)
	var verb := Items.discard_verb(item)
	var count := party.owned(_item)
	_confirm_text.text = "%s %s? It's gone for good." % [verb, item.get("name", _item)]
	_confirm_buttons[0].text = "%s 1" % verb
	_confirm_buttons[1].text = "%s all %d" % [verb, count]
	_confirm_buttons[1].visible = count > 1
	_confirm_buttons[2].text = "Cancel"
	_confirm.visible = true
	_chain_confirm()
	_confirm_buttons[0].grab_focus()
	_refresh_hints()


func _chain_confirm() -> void:
	var shown: Array[Button] = []
	for b in _confirm_buttons:
		if b.visible:
			shown.append(b)
	for i in shown.size():
		shown[i].focus_neighbor_left = shown[i].get_path_to(shown[posmod(i - 1, shown.size())])
		shown[i].focus_neighbor_right = shown[i].get_path_to(shown[posmod(i + 1, shown.size())])


func _discard(all: bool) -> void:
	var index := _rows.find(_row_of(_item))
	var count := party.owned(_item) if all else 1
	if not party.discard(db, _item, count):
		return
	_refresh(index)
	stash_changed.emit()


func _row_of(id: String) -> Button:
	for b in _rows:
		if b.get_meta("item") == id:
			return b
	return null


## Closes the question without discarding. Focus returns to the item unless `refocus` is false.
func _cancel_confirm(refocus: bool = true) -> void:
	var was_open := _confirm.visible
	_confirm.visible = false
	if refocus and was_open and is_inside_tree():
		var row := _row_of(_item)
		if row != null:
			row.grab_focus()
	_refresh_hints()


func step_filter(delta: int) -> void:
	var ids: Array = Items.FILTERS.keys()
	show_filter(ids[posmod(ids.find(filter) + delta, ids.size())])


## Back cancels a question first, then exits the party menu.
func back() -> void:
	if _confirm.visible:
		_cancel_confirm()
	else:
		closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
	elif not _confirm.visible and (event.is_action_pressed("menu_prev") or event.is_action_pressed("menu_next")):
		get_viewport().set_input_as_handled()
		step_filter(-1 if event.is_action_pressed("menu_prev") else 1)


## Right-click backs out from anywhere on the page, even over a button.
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		back()
