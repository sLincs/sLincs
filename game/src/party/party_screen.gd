class_name PartyScreen
extends Control
## Party management between battles: the roster (face, name, job, level, HP and MP, special or
## guest badge), a detail panel (stats, gear, learned abilities) and the way into Equip, Change Job
## (Job Assignment) and Items. Built in code like the battle HUD. It reads a Party and sends
## intents; Party holds the rules.
##
## Run alone with `scripts/play.sh party`, or open scenes/party.tscn and press F6: it loads the
## opening roster and shared inventory. --sample and --no-stash are for testing. --items (or
## `scripts/play.sh items`) opens straight onto the Items screen, --jobs (or `scripts/play.sh
## jobs`) onto Job Assignment for the first member.
##
## Arrows, D-pad or left stick choose. Enter or A selects. Esc, B or right-click backs out one
## step. Q/E, PageUp/PageDown or LB/RB change member. Actions a member can't use, such as a
## guest's Equip and Change Job, stay greyed out with the reason.

signal closed

const START := "res://battles/opening_ambush.json"
const SAMPLE := "res://dev/sample_party.json"
const ACTIONS := {"equip": "Equip", "change_job": "Change Job", "items": "Items"}
const ACTION_NOTES := {
	"equip": "Change gear. Stats and looks update as you browse.",
	"change_job": "Job Assignment: the jobs this member can take, what the others require, and their JP.",
	"items": "The whole party's stash: filter it, see what each item does, and discard what you don't need.",
}
const SPECIAL_NOTE := "Can't be swapped out. If a special character perishes, the game is over."
const GUEST_NOTE := "Fights alongside the party under AI control. Gear is story-locked."

var db: GameData
var art: CharacterArt
var party: Party
var banner := ""  # such as "Dev sample stash", so sample items never pass for story content
var banner_note := ""

var _home := Control.new()  # the party page, hidden while Equip is open
var _roster := VBoxContainer.new()
var _roster_title: Label
var _entries: Array[Button] = []
var _index := 0
var _figure := MenuStyle.Figure.new()
var _look := MenuStyle.label("", "Small")
var _portrait := MenuStyle.Face.new(132)
var _name := MenuStyle.label("", "Name")
var _badges := HBoxContainer.new()
var _job := MenuStyle.label("")
var _bars := VBoxContainer.new()
var _stats := GridContainer.new()
var _move_note := MenuStyle.label("Moves only in straight lines", "Small")
var _gear := GridContainer.new()
var _abilities := GridContainer.new()
var _actions: Array[Button] = []
var _reason := MenuStyle.label("", "Small")
var _hints := MenuStyle.label("", "Small")
var _stash := MenuStyle.label("", "Small")
var _supplies := GridContainer.new()
var _supplies_title := MenuStyle.heading("Supplies")
var _equip: EquipScreen
var _items: ItemsScreen
var _jobs: JobScreen


## Call before adding the screen to the tree. Without it the screen loads the opening party.
func setup(data: GameData, character_art: CharacterArt, p: Party, banner_text: String = "", note: String = "") -> PartyScreen:
	db = data
	art = character_art
	party = p
	banner = banner_text
	banner_note = note
	return self


func _ready() -> void:
	var standalone := party == null
	if standalone:
		_load_start()
		closed.connect(get_tree().quit)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = MenuStyle.make_theme()
	_build()
	_refresh()
	if not _entries.is_empty():
		_entries[0].grab_focus()
	if standalone and "--items" in OS.get_cmdline_user_args():
		open_items()
	elif standalone and "--jobs" in OS.get_cmdline_user_args() and not party.members.is_empty():
		open_jobs(0)


func _load_start() -> void:
	db = GameData.load_all()
	art = CharacterArt.load_manifest()
	var sample := "--sample" in OS.get_cmdline_user_args()
	party = Party.load_start(db, SAMPLE if sample else START)
	if party == null:
		party = Party.new()
		return
	if "--no-stash" in OS.get_cmdline_user_args():
		party.inventory.clear()
		return
	if sample:
		var def: Dictionary = JsonUtil.load_file(SAMPLE)
		banner = str(def.get("label", "Dev sample"))
		banner_note = str(def.get("note", ""))


# --- layout ----------------------------------------------------------------

func _build() -> void:
	add_child(_home)
	_home.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_home.mouse_filter = MOUSE_FILTER_IGNORE
	var column := MenuStyle.page(_home)
	var header := HBoxContainer.new()
	column.add_child(header)
	header.add_child(MenuStyle.label("Party", "Title"))
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(gap)
	header.add_child(_stash)
	if banner != "":
		var tag := MenuStyle.badge("%s · not story content" % banner.to_upper(), MenuStyle.DEV)
		tag.tooltip_text = banner_note
		header.add_child(tag)

	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	column.add_child(body)
	var left := MenuStyle.panel(body, 460)
	_roster_title = MenuStyle.heading("Roster")
	left.add_child(_roster_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	left.add_child(scroll)
	_roster.size_flags_horizontal = SIZE_EXPAND_FILL
	_roster.add_theme_constant_override("separation", 8)
	scroll.add_child(_roster)
	left.add_child(_supplies_title)
	_supplies.columns = 4
	_supplies.add_theme_constant_override("h_separation", 12)
	_supplies.add_theme_constant_override("v_separation", 7)
	left.add_child(_supplies)

	var detail := MenuStyle.panel(body)
	detail.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	top.size_flags_vertical = SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 26)
	detail.add_child(top)
	var stage := VBoxContainer.new()
	top.add_child(stage)
	_figure.custom_minimum_size = Vector2(270, 360)
	_figure.size_flags_vertical = SIZE_EXPAND_FILL
	stage.add_child(_figure)
	_look.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_look.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_look.custom_minimum_size.x = 270
	stage.add_child(_look)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 18)
	top.add_child(info)
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 18)
	info.add_child(who)
	who.add_child(_portrait)
	var id_col := VBoxContainer.new()
	id_col.size_flags_horizontal = SIZE_EXPAND_FILL
	id_col.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_child(id_col)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 14)
	name_row.add_child(_name)
	_badges.add_theme_constant_override("separation", 8)
	name_row.add_child(_badges)
	id_col.add_child(name_row)
	id_col.add_child(_job)
	_bars.custom_minimum_size.x = 380
	_bars.size_flags_horizontal = SIZE_SHRINK_BEGIN
	id_col.add_child(_bars)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 48)
	info.add_child(columns)
	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 8)
	columns.add_child(left_col)
	left_col.add_child(MenuStyle.heading("Stats"))
	_stats.columns = 4
	_stats.add_theme_constant_override("h_separation", 16)
	left_col.add_child(_stats)
	left_col.add_child(_move_note)
	var gap2 := Control.new()
	gap2.custom_minimum_size.y = 8
	left_col.add_child(gap2)
	left_col.add_child(MenuStyle.heading("Abilities"))
	_abilities.columns = 2
	_abilities.add_theme_constant_override("h_separation", 16)
	left_col.add_child(_abilities)
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	columns.add_child(right_col)
	right_col.add_child(MenuStyle.heading("Equipment"))
	_gear.columns = 2
	_gear.add_theme_constant_override("h_separation", 18)
	right_col.add_child(_gear)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	detail.add_child(actions)
	for id: String in ACTIONS:
		var b := Button.new()
		b.text = ACTIONS[id]
		b.custom_minimum_size = Vector2(176, 50)
		b.set_meta("id", id)
		b.focus_entered.connect(_on_action_focus.bind(b))
		b.focus_exited.connect(_on_action_focus.bind(null))
		b.mouse_entered.connect(b.grab_focus)
		b.pressed.connect(_act.bind(id))
		actions.add_child(b)
		_actions.append(b)
	_reason.size_flags_horizontal = SIZE_EXPAND_FILL
	_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	actions.add_child(_reason)
	for i in _actions.size():
		_actions[i].focus_neighbor_top = ^"."
		_actions[i].focus_neighbor_bottom = ^"."
		if i + 1 < _actions.size():
			_actions[i].focus_neighbor_right = _actions[i].get_path_to(_actions[i + 1])
			_actions[i + 1].focus_neighbor_left = _actions[i + 1].get_path_to(_actions[i])
	_actions[-1].focus_neighbor_right = ^"."
	column.add_child(_hints)


# --- roster ----------------------------------------------------------------

## Rebuilds the roster (gear changes faces, numbers and looks) and shows the chosen member.
func _refresh() -> void:
	MenuStyle.clear(_roster)
	_entries.clear()
	for i in party.members.size():
		var b := _entry(party.members[i])
		b.focus_entered.connect(_select.bind(i))
		b.pressed.connect(_focus_actions)
		_roster.add_child(b)
		_entries.append(b)
	MenuStyle.chain(_entries)
	for b in _entries:
		b.focus_neighbor_left = ^"."
		b.focus_neighbor_right = b.get_path_to(_actions[0])
	_roster_title.text = "ROSTER · %d" % party.members.size()
	_refresh_stash()
	if party.members.is_empty():
		_roster.add_child(MenuStyle.label("Nobody left in the party.", "", MenuStyle.MUTED))
		for b in _actions:
			b.disabled = true
		return
	_select(clampi(_index, 0, party.members.size() - 1))


func _refresh_stash() -> void:
	MenuStyle.clear(_supplies)
	var gear := 0
	var supplies := 0
	for id in party.inventory:
		var item := db.get_record("items", id)
		var count := party.owned(id)
		if Items.can_equip(item):
			gear += count
			continue
		supplies += count
		var caption := MenuStyle.label(str(item.name).trim_suffix(" Potion"), "Small", MenuStyle.TEXT)
		caption.size_flags_horizontal = SIZE_EXPAND_FILL
		caption.tooltip_text = item.name
		caption.mouse_filter = MOUSE_FILTER_PASS
		_supplies.add_child(caption)
		_supplies.add_child(MenuStyle.label("×%d" % count, "Small", MenuStyle.GOLD))
	_supplies_title.visible = supplies > 0
	_supplies.visible = supplies > 0
	_stash.text = "Stash   ·   %d gear   ·   %d supplies" % [gear, supplies]


func _entry(m: Party.Member) -> Button:
	var u := party.battle_unit(db, m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var face := MenuStyle.Face.new(76)
	face.show_face(art.dressed_face(art.dressed(db, m.unit_id, m.job, m.equipment()), "neutral", "portraits"), u.display_name)
	row.add_child(face)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 1)
	row.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.add_child(MenuStyle.label(u.display_name))
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(gap)
	for tag in _tags(u):
		top.add_child(tag)
	col.add_child(top)
	col.add_child(MenuStyle.label("%s · Lv %d" % [_job_name(m), u.level], "Small"))
	col.add_child(MenuStyle.bar("HP", u.hp, u.max_hp, "HpBar"))
	col.add_child(MenuStyle.bar("MP", u.mp, u.max_mp, "MpBar"))
	return MenuStyle.row_button(row, 118)


func _tags(u: BattleUnit) -> Array[Control]:
	var out: Array[Control] = []
	if u.special:
		var tag := MenuStyle.badge("SPECIAL", MenuStyle.GOLD)
		tag.tooltip_text = SPECIAL_NOTE
		out.append(tag)
	if u.ai_controlled:
		var tag := MenuStyle.badge("GUEST", MenuStyle.GUEST)
		tag.tooltip_text = GUEST_NOTE
		out.append(tag)
	return out


func _job_name(m: Party.Member) -> String:
	return str(db.get_record("jobs", m.job).get("name", m.job))


func _select(i: int) -> void:
	_index = i
	for j in _entries.size():
		MenuStyle.mark(_entries[j], j == i)
	_actions[0].focus_neighbor_left = _actions[0].get_path_to(_entries[i])
	_show(party.members[i])
	_refresh_hints()


# --- detail ----------------------------------------------------------------

func _show(m: Party.Member) -> void:
	var u := party.battle_unit(db, m)
	var worn := m.equipment()
	var look := art.dressed(db, m.unit_id, m.job, worn)
	_figure.show_frames(look.frames, art.scale_of(m.unit_id))
	_look.text = look.title
	_portrait.show_face(art.dressed_face(look, "neutral", "portraits"), Party.display_name(db, m))
	_name.text = u.display_name
	MenuStyle.clear(_badges)
	for tag in _tags(u):
		_badges.add_child(tag)
	var job_line := "%s · Lv %d · Job Lv %d" % [_job_name(m), u.level, u.job_level]
	if u.ai_controlled:
		job_line += " · AI-controlled in battle"
	_job.text = job_line
	MenuStyle.clear(_bars)
	_bars.add_child(MenuStyle.bar("HP", u.hp, u.max_hp, "HpBar"))
	_bars.add_child(MenuStyle.bar("MP", u.mp, u.max_mp, "MpBar"))

	var s := party.stats(db, m)
	MenuStyle.clear(_stats)
	for stat in ["atk", "mag", "def", "res", "spd", "move", "jump"]:
		_stats.add_child(MenuStyle.label(stat.to_upper() if stat.length() == 3 else stat.capitalize(), "Small"))
		var value := MenuStyle.label(str(s[stat]))
		value.custom_minimum_size.x = 34
		_stats.add_child(value)
	_move_note.visible = u.move_pattern == "line"

	MenuStyle.clear(_gear)
	for slot in Party.GEAR_SLOTS:
		_gear.add_child(MenuStyle.label(Items.slot_name(slot), "Small"))
		_gear.add_child(MenuStyle.item_name(art, db.get_record("items", m.gear.get(slot, ""))))

	MenuStyle.clear(_abilities)
	_add_ability_row("Attack", u.attack)
	for menu in ["skill", "shield", "command", "passive"]:
		var learned := _learned(u, menu)
		for j in learned.size():
			_add_ability_row(menu.capitalize() if j == 0 else "", learned[j])
	if u.skills.is_empty():
		_abilities.add_child(MenuStyle.label("Skills", "Small"))
		_abilities.add_child(MenuStyle.label("None learned yet", "", MenuStyle.MUTED))

	for b in _actions:
		var reason := _action_problem(b.get_meta("id"), m)
		b.disabled = reason != ""
		b.tooltip_text = reason if reason != "" else str(ACTION_NOTES.get(b.get_meta("id"), ""))
		b.set_meta("reason", reason)
	_on_action_focus(get_viewport().gui_get_focus_owner() if is_inside_tree() else null)


## Learned abilities for a menu. Passives that unlock a battle command (Item, Throw Item) list under
## "command" instead of "passive".
func _learned(u: BattleUnit, menu: String) -> PackedStringArray:
	var source := "passive" if menu == "command" else menu
	var out := PackedStringArray()
	for id in u.menu_abilities(db, source):
		var grants := str(db.get_record("abilities", id).get("command", "")) != ""
		if source != "passive" or grants == (menu == "command"):
			out.append(id)
	return out


## Only learned abilities appear (the menu rule): the job's skills unlock by level.
func _add_ability_row(menu: String, ability_id: String) -> void:
	var ab := db.get_record("abilities", ability_id)
	var cost := int(ab.get("mp_cost", 0))
	_abilities.add_child(MenuStyle.label(menu, "Small"))
	var text := str(ab.get("name", ability_id)) + (" · %d MP" % cost if cost > 0 else "")
	var entry := MenuStyle.label(text)
	entry.tooltip_text = str(ab.get("description", ""))
	entry.mouse_filter = MOUSE_FILTER_PASS
	_abilities.add_child(entry)


## Why an action is unavailable for m, or "" when it can be used.
func _action_problem(id: String, m: Party.Member) -> String:
	if id == "equip":
		return "%s's gear is story-locked." % Party.display_name(db, m) if m.gear_locked else ""
	if id == "change_job":
		return "%s's job is story-locked." % Party.display_name(db, m) if m.gear_locked else ""
	return ""


func _on_action_focus(focused: Variant) -> void:
	var b := focused as Button
	if b == null or not b in _actions:
		_reason.text = ""
	elif b.disabled:
		_reason.text = str(b.get_meta("reason", ""))
		_reason.add_theme_color_override("font_color", MenuStyle.BAD)
	else:
		_reason.text = str(ACTION_NOTES.get(b.get_meta("id"), ""))
		_reason.remove_theme_color_override("font_color")
	_refresh_hints()


func _refresh_hints() -> void:
	if not is_inside_tree():
		return
	if get_viewport().gui_get_focus_owner() in _actions:
		_hints.text = "←→ Choose   ·   Enter / A  Confirm   ·   Esc / B  Back   ·   Q/E  Member"
	else:
		_hints.text = "↑↓ Choose member   ·   Enter / A  Actions   ·   Esc / B  Close"


# --- intents ---------------------------------------------------------------

func _focus_actions() -> void:
	for b in _actions:
		if not b.disabled:
			b.grab_focus()
			return
	_actions[0].grab_focus()  # all greyed out: still focusable, so the reason shows


func _act(id: String) -> void:
	if id == "equip" and not party.members[_index].gear_locked:
		open_equip(_index)
	elif id == "change_job" and not party.members[_index].gear_locked:
		open_jobs(_index)
	elif id == "items":
		open_items()


func open_equip(i: int) -> EquipScreen:
	_equip = EquipScreen.new().setup(db, art, party, i, banner)
	_equip.closed.connect(_on_equip_closed)
	_home.visible = false
	add_child(_equip)
	return _equip


func open_jobs(i: int) -> JobScreen:
	_jobs = JobScreen.new().setup(db, art, party, i, banner)
	_jobs.closed.connect(_on_jobs_closed)
	_home.visible = false
	add_child(_jobs)
	return _jobs


func open_items() -> ItemsScreen:
	_items = ItemsScreen.new().setup(db, art, party, banner)
	_items.closed.connect(_on_items_closed)
	_home.visible = false
	add_child(_items)
	return _items


func _on_items_closed() -> void:
	_items.visible = false  # it is still handling the key that closed it; freed after this frame
	_items.queue_free()
	_items = null
	_home.visible = true
	_refresh()
	_actions[ACTIONS.keys().find("items")].grab_focus()


func _on_jobs_closed(i: int) -> void:
	_jobs.visible = false  # it is still handling the key that closed it; freed after this frame
	_jobs.queue_free()
	_jobs = null
	_home.visible = true
	_index = i
	_refresh()
	_actions[ACTIONS.keys().find("change_job")].grab_focus()


func _on_equip_closed(i: int) -> void:
	_equip.visible = false  # it is still handling the key that closed it; freed after this frame
	_equip.queue_free()
	_equip = null
	_home.visible = true
	_index = i
	_refresh()
	_actions[0].grab_focus()


## Backs out one step: from the actions to the roster, from the roster out of the screen.
func back() -> void:
	if get_viewport().gui_get_focus_owner() in _actions and not _entries.is_empty():
		_entries[_index].grab_focus()
	else:
		closed.emit()


func _step(delta: int) -> void:
	if party.members.is_empty():
		return
	var on_roster := get_viewport().gui_get_focus_owner() in _entries
	_select(posmod(_index + delta, party.members.size()))
	if on_roster:
		_entries[_index].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _equip != null or _items != null or _jobs != null or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
	elif event.is_action_pressed("menu_prev") or event.is_action_pressed("menu_next"):
		get_viewport().set_input_as_handled()
		_step(-1 if event.is_action_pressed("menu_prev") else 1)


## Right-click backs out from anywhere on the page, even over a button.
func _input(event: InputEvent) -> void:
	if _equip == null and _items == null and _jobs == null and is_visible_in_tree() \
			and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		back()
