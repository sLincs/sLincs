class_name PartyScreen
extends Control
## The party menu between battles. Tabs across the top switch between Units (the roster),
## Inventory (the shared stash), Chronicle (the story so far: greyed out until the story begins)
## and Options (settings). The party's GP and QP sit beside the tabs. Units shows everyone
## standing on the floor with a floating pointer at the chosen unit and a card with their numbers.
## Enter opens that unit's page: stats, gear, learned abilities, and the way into Equip and Change
## Job (Job Assignment). Built in code like the battle HUD. It reads a Party and sends intents;
## Party holds the rules.
##
## Run alone with `scripts/play.sh party`, or open scenes/party.tscn and press F6: it loads the
## opening roster and shared inventory. --sample and --no-stash are for testing. --items (or
## `scripts/play.sh items`) opens on the Inventory tab, --options on Options, and --jobs (or
## `scripts/play.sh jobs`) on Job Assignment for the first member.
##
## Tab and Shift+Tab, LT and RT, or clicks switch tabs while the bar is visible. Arrows, D-pad or
## left stick choose. Enter or A selects. Esc, B or right-click backs out one step, and out of the
## menu from a tab. Q/E, PageUp/PageDown or LB/RB change unit, as they change member in Equip and
## Job Assignment. Actions a member can't use, such as a guest's Equip and Change Job, stay greyed
## out with the reason.

signal closed

const START := "res://battles/opening_ambush.json"
const SAMPLE := "res://dev/sample_party.json"
const TABS := {"units": "Units", "inventory": "Inventory", "chronicle": "Chronicle", "options": "Options"}
## Greyed-out tabs and why. The Chronicle will follow the story once there is one.
const LOCKED_TABS := {"chronicle": "The Chronicle opens once the story begins."}
const ACTIONS := {"equip": "Equip", "change_job": "Change Job"}
const ACTION_NOTES := {
	"equip": "Change gear. Stats and looks update as you browse.",
	"change_job": "Job Assignment: the jobs this member can take, what the others require, and their JP.",
}
const SPECIAL_NOTE := "Can't be swapped out. If a special character perishes, the game is over."
const GUEST_NOTE := "Fights alongside the party under AI control. Gear is story-locked."
const TILE := Vector2(212, 336)
const TILE_GAP := 26
const ROW_GAP := 12
const MAX_COLUMNS := 6

var db: GameData
var art: CharacterArt
var party: Party
var banner := ""  # such as "Dev sample stash", so sample items never pass for story content
var banner_note := ""
var settings: GameSettings  # what Options edits and saves; read from the settings file when unset
var tab := "units"

var _home := Control.new()  # the whole menu, hidden while Equip or Job Assignment is open
var _tabs := {}  # tab id -> Button
var _pages := {}  # tab id -> Control
var _chips: Array[Label] = []  # the tab keys either side of the tabs
var _last_focus := {}  # tab id -> the control focused when that tab was left
var _gp := MenuStyle.label("")
var _qp := MenuStyle.label("")
var _counts := MenuStyle.label("", "Small")
var _hints := MenuStyle.label("", "Small")

# Units: the grid of everyone, the pointer and the card for the chosen unit.
var _grid_page := VBoxContainer.new()
var _grid_scroll := ScrollContainer.new()
var _grid := GridContainer.new()
var _tiles: Array[UnitTile] = []
var _index := 0
var _pointer := MenuStyle.Pointer.new()
var _empty := MenuStyle.label("Nobody left in the party.", "", MenuStyle.MUTED)
var _card := PanelContainer.new()
var _card_face := MenuStyle.Face.new(124)
var _card_name := MenuStyle.label("", "CardName")
var _card_badges := HBoxContainer.new()
var _card_level := MenuStyle.label("", "CardName", PauseTheme.GOLD)
var _card_job := MenuStyle.label("", "Small")
var _card_bars := HBoxContainer.new()
var _card_stats := HBoxContainer.new()

# Units: one unit's page.
var _unit_page := PanelContainer.new()
var _switcher := MenuStyle.label("", "Small")
var _figure := MenuStyle.Figure.new()
var _look := MenuStyle.label("", "Small")
var _portrait := MenuStyle.Face.new(132)
var _name := MenuStyle.label("", "CardName")
var _badges := HBoxContainer.new()
var _job := MenuStyle.label("")
var _bars := VBoxContainer.new()
var _stats := GridContainer.new()
var _move_note := MenuStyle.label("Moves only in straight lines", "Small")
var _gear := GridContainer.new()
var _abilities := GridContainer.new()
var _actions: Array[Button] = []
var _reason := MenuStyle.label("", "Small")

var _items: ItemsScreen  # the Inventory tab
var _settings_menu: SettingsMenu  # the Options tab
var _equip: EquipScreen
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
	show_tab("units")
	Input.joy_connection_changed.connect(_refresh_chips.unbind(2))
	if not standalone:
		return
	var args := OS.get_cmdline_user_args()
	if "--items" in args:
		show_tab("inventory")
	elif "--options" in args:
		show_tab("options")
	elif "--jobs" in args and not party.members.is_empty():
		open_jobs(0)


func _load_start() -> void:
	db = GameData.load_all()
	art = CharacterArt.load_manifest()
	settings = GameSettings.new()
	if (settings.read() or settings.read(GameSettings.PATH + ".bak")) and DisplayServer.get_name() != "headless":
		settings.apply_display(get_window())
	var sample := "--sample" in OS.get_cmdline_user_args()
	party = Party.load_start(db, SAMPLE if sample else START)
	if party == null:
		party = Party.new()
		return
	if "--no-stash" in OS.get_cmdline_user_args():
		party.inventory.clear()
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
	column.add_theme_constant_override("separation", 10)
	column.add_child(_build_top())
	var stack := Control.new()
	stack.size_flags_vertical = SIZE_EXPAND_FILL
	stack.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(stack)
	for id: String in TABS:
		var page := Control.new()
		page.mouse_filter = MOUSE_FILTER_IGNORE
		page.visible = false
		stack.add_child(page)
		page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_pages[id] = page
	_build_units(_pages.units)
	column.add_child(_hints)


## The two expandable sides keep the tabs centered. Each balance gets a full row even when
## the other has many more digits.
func _build_top() -> Control:
	var top := HBoxContainer.new()
	top.custom_minimum_size.y = 62
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(left)
	if banner != "":
		var tag := MenuStyle.badge(banner.to_upper(), MenuStyle.DEV)
		tag.size_flags_horizontal = SIZE_SHRINK_BEGIN
		tag.tooltip_text = banner_note
		left.add_child(tag)
	left.add_child(_counts)

	var bar := HBoxContainer.new()
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.add_theme_constant_override("separation", 7)
	top.add_child(bar)
	bar.add_child(_chip())
	for id: String in TABS:
		var b := Button.new()
		b.text = TABS[id]
		b.theme_type_variation = "MenuTab"
		b.toggle_mode = true
		b.focus_mode = FOCUS_NONE  # arrow keys stay on the active page
		b.custom_minimum_size = Vector2(160, 46)
		if LOCKED_TABS.has(id):
			b.disabled = true
			b.tooltip_text = LOCKED_TABS[id]
		b.pressed.connect(show_tab.bind(id))
		bar.add_child(b)
		_tabs[id] = b
	bar.add_child(_chip())
	_refresh_chips()

	var right := HBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_END
	top.add_child(right)
	var purse := GridContainer.new()
	purse.columns = 3
	purse.size_flags_vertical = SIZE_SHRINK_CENTER
	purse.add_theme_constant_override("h_separation", 9)
	purse.add_theme_constant_override("v_separation", 0)
	purse.tooltip_text = "GP is the party’s money. QP stands for Quest Points."
	purse.mouse_filter = MOUSE_FILTER_PASS
	right.add_child(purse)
	for id: String in ["gp", "qp"]:
		var amount := _gp if id == "gp" else _qp
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		amount.custom_minimum_size.x = 56
		purse.add_child(MenuStyle.Icon.new(id))
		purse.add_child(MenuStyle.label(id.to_upper(), "Small", MenuStyle.TEXT))
		purse.add_child(amount)
	MenuStyle.pass_mouse(purse)
	party.balances_changed.connect(_refresh_balances)
	_refresh_balances()
	return top


func _refresh_balances() -> void:
	_gp.text = MenuStyle.thousands(party.gp)
	_qp.text = MenuStyle.thousands(party.qp)


## A keycap beside the tabs showing which key or trigger switches them.
func _chip() -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0.35)
	s.border_color = Color(MenuStyle.TEXT, 0.35)
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left = 9
	s.content_margin_right = 9
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	var l := MenuStyle.label("", "Small", MenuStyle.TEXT)
	p.add_child(l)
	_chips.append(l)
	return p


func _refresh_chips() -> void:
	var pad := not Input.get_connected_joypads().is_empty()
	_chips[0].text = "LT" if pad else "Shift+Tab"
	_chips[1].text = "RT" if pad else "Tab"


func _build_units(page: Control) -> void:
	page.add_child(_grid_page)
	_grid_page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_grid_page.mouse_filter = MOUSE_FILTER_IGNORE
	_grid_page.add_theme_constant_override("separation", 10)
	var stage := Control.new()
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	stage.clip_contents = true
	_grid_page.add_child(stage)
	stage.add_child(_grid_scroll)
	_grid_scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_grid_scroll.follow_focus = true
	_grid_scroll.resized.connect(_fit_grid)
	_grid.sort_children.connect(_reveal_unit, CONNECT_DEFERRED)
	var center := CenterContainer.new()
	center.size_flags_horizontal = SIZE_EXPAND_FILL
	center.size_flags_vertical = SIZE_EXPAND_FILL
	_grid_scroll.add_child(center)
	_grid.add_theme_constant_override("h_separation", TILE_GAP)
	_grid.add_theme_constant_override("v_separation", ROW_GAP)
	center.add_child(_grid)
	center.add_child(_empty)
	stage.add_child(_pointer)
	_grid_page.add_child(_build_card())
	var detail := CenterContainer.new()
	detail.mouse_filter = MOUSE_FILTER_IGNORE
	page.add_child(detail)
	detail.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	detail.add_child(_unit_page)
	_unit_page.custom_minimum_size = Vector2(1120, 634)
	_unit_page.visible = false
	_build_unit_page()


## The card at the bottom: face, name, level, job, HP and MP, and stats of the unit the pointer is on.
func _build_card() -> PanelContainer:
	_frame(_card)
	_card.custom_minimum_size.x = 710
	_card.size_flags_horizontal = SIZE_SHRINK_BEGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	_card.add_child(row)
	row.add_child(_card_face)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	top.add_child(_card_name)
	_card_badges.add_theme_constant_override("separation", 8)
	top.add_child(_card_badges)
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(gap)
	top.add_child(_card_level)
	col.add_child(top)
	col.add_child(_card_job)
	_card_bars.add_theme_constant_override("separation", 26)
	col.add_child(_card_bars)
	_card_stats.add_theme_constant_override("separation", 5)
	col.add_child(_card_stats)
	return _card


static func _frame(panel: PanelContainer) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("101a2bf7")
	s.border_color = Color(MenuStyle.GOLD, 0.3)
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	s.content_margin_left = 24
	s.content_margin_right = 26
	s.content_margin_top = 18
	s.content_margin_bottom = 18
	s.shadow_color = Color(0, 0, 0, 0.4)
	s.shadow_size = 14
	panel.add_theme_stylebox_override("panel", s)
	panel.draw.connect(PauseTheme.draw_frame.bind(panel))


func _build_unit_page() -> void:
	_frame(_unit_page)
	var detail := VBoxContainer.new()
	detail.add_theme_constant_override("separation", 10)
	_unit_page.add_child(detail)
	var top := HBoxContainer.new()
	top.size_flags_vertical = SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 26)
	detail.add_child(top)
	var stage := VBoxContainer.new()
	top.add_child(stage)
	var back_button := Button.new()
	back_button.text = "← Units"
	back_button.focus_mode = FOCUS_NONE
	back_button.size_flags_horizontal = SIZE_SHRINK_BEGIN
	back_button.pressed.connect(close_unit)
	stage.add_child(back_button)
	_figure.custom_minimum_size = Vector2(304, 360)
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
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	name_row.add_child(spacer)
	name_row.add_child(_switcher)
	id_col.add_child(name_row)
	id_col.add_child(_job)
	_bars.custom_minimum_size.x = 442
	_bars.size_flags_horizontal = SIZE_SHRINK_BEGIN
	id_col.add_child(_bars)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 64)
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
		_actions[i].focus_neighbor_left = _actions[i].get_path_to(_actions[posmod(i - 1, _actions.size())])
		_actions[i].focus_neighbor_right = _actions[i].get_path_to(_actions[posmod(i + 1, _actions.size())])


# --- tabs ------------------------------------------------------------------

## Opens a tab and focuses what was focused there last. Greyed-out tabs don't open.
func show_tab(id: String) -> void:
	var b: Button = _tabs[id]
	if b.disabled:
		b.set_pressed_no_signal(false)
		return
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if tab != "inventory" and focused != null and (_pages[tab] as Control).is_ancestor_of(focused):
		_last_focus[tab] = focused
	tab = id
	for t: String in _tabs:
		(_tabs[t] as Button).set_pressed_no_signal(t == id)
		(_pages[t] as Control).visible = t == id
	_hints.visible = id != "inventory"  # the stash shows its own controls
	match id:
		"units":
			_enter_units()
		"inventory":
			_enter_inventory()
		"options":
			_enter_options()
	_refresh_hints()


## The next or previous tab that isn't greyed out.
func step_tab(delta: int) -> void:
	var open: Array = TABS.keys().filter(func(t: String) -> bool: return not (_tabs[t] as Button).disabled)
	show_tab(open[posmod(open.find(tab) + delta, open.size())])


## -1 for the previous tab, 1 for the next, 0 when the event isn't a tab key. Exact matches keep
## Shift+Tab from also counting as Tab; a trigger counts once per pull.
static func _tab_step(event: InputEvent) -> int:
	for action: String in ["tab_prev", "tab_next"]:
		var hit := Input.is_action_just_pressed_by_event(action, event, true) if event is InputEventJoypadMotion \
				else event.is_action_pressed(action, false, true)
		if hit:
			return -1 if action == "tab_prev" else 1
	return 0


func _restore_focus(id: String) -> bool:
	var last: Control = _last_focus.get(id)
	if is_instance_valid(last) and last.is_visible_in_tree():
		last.grab_focus()
		return true
	return false


func _enter_units() -> void:
	if party.members.is_empty():
		return
	if _unit_page.visible:
		if not _restore_focus("units"):
			_focus_actions()
		return
	_tiles[_index].grab_focus()
	_pointer.follow(_tiles[_index], _tiles[_index].tip(), true)


func _enter_inventory() -> void:
	if _items == null:
		_items = ItemsScreen.new().setup(db, art, party)
		_items.stash_changed.connect(_refresh_counts)
		_items.closed.connect(closed.emit)
		_pages.inventory.add_child(_items)
		return
	_items.refresh()


func _enter_options() -> void:
	if _settings_menu == null:
		_build_options()
	elif not _restore_focus("options"):
		_focus_first_button(_settings_menu)


## The settings menu from the battle's pause screen, in its own frame. It edits a copy: Apply
## saves and applies it, Cancel starts over from the saved settings.
func _build_options() -> void:
	if settings == null:
		settings = GameSettings.new()
		if not settings.read():
			settings.read(GameSettings.PATH + ".bak")
	var page: Control = _pages.options
	for old in page.get_children():
		old.hide()  # the old menu may still be handling the button that replaced it
		old.queue_free()
	var center := CenterContainer.new()
	var options_theme := PauseTheme.new()
	var box := options_theme.get_stylebox("panel", "PanelContainer")
	box.content_margin_top = 16
	box.content_margin_bottom = 16
	options_theme.set_constant("separation", "VBoxContainer", 6)
	center.theme = options_theme
	page.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	frame.draw.connect(PauseTheme.draw_frame.bind(frame))
	center.add_child(frame)
	_settings_menu = SettingsMenu.new(settings)
	_settings_menu.applied.connect(_on_settings_applied)
	_settings_menu.cancelled.connect(_on_settings_cancelled)
	frame.add_child(_settings_menu)
	_settings_menu.custom_minimum_size.y = 636


func _on_settings_applied(saved: GameSettings) -> void:
	var previous := settings
	settings = saved.copy()
	if DisplayServer.get_name() != "headless":
		settings.apply_display(get_window(), previous)
	_hints.text = "Settings saved.    ·    Esc / B  Close"


func _on_settings_cancelled() -> void:
	_build_options()
	_hints.text = "Changes discarded.    ·    Esc / B  Close"


static func _focus_first_button(node: Node) -> void:
	for b: Button in node.find_children("*", "Button", true, false):
		if b.focus_mode != FOCUS_NONE and b.is_visible_in_tree():
			b.grab_focus()
			return


# --- units -----------------------------------------------------------------

## Rebuilds the grid after a job or equipment change. Opening the selected page restores focus.
func _refresh() -> void:
	MenuStyle.clear(_grid)
	_tiles.clear()
	for i in party.members.size():
		var b := _tile(party.members[i])
		b.focus_entered.connect(_select.bind(i))
		b.pressed.connect(open_unit.bind(i))
		_grid.add_child(b)
		_tiles.append(b)
	_fit_grid()
	_refresh_counts()
	_empty.visible = party.members.is_empty()
	_card.visible = not party.members.is_empty()
	if party.members.is_empty():
		_pointer.follow(null, Vector2.ZERO)
		for b in _actions:
			b.disabled = true
		return
	_index = clampi(_index, 0, party.members.size() - 1)


func _refresh_counts() -> void:
	var gear := 0
	var supplies := 0
	for id in party.inventory:
		if Items.can_equip(db.get_record("items", id)):
			gear += party.owned(id)
		else:
			supplies += party.owned(id)
	var units := party.members.size()
	_counts.text = "%d unit%s   ·   %d gear   ·   %d supplies" % [units, "" if units == 1 else "s", gear, supplies]


## One unit standing on its floor tile, with name, job, level and thin HP and MP bars.
func _tile(m: Party.Member) -> UnitTile:
	var u := party.battle_unit(db, m)
	var b := UnitTile.new()
	b.figure.show_frames(art.dressed(db, m.unit_id, m.job, m.equipment()).frames, art.scale_of(m.unit_id))
	var info := b.info
	var name_row := HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_theme_constant_override("separation", 6)
	if u.special:
		name_row.add_child(MenuStyle.Star.new(MenuStyle.GOLD, 15))
	b.caption.text = u.display_name
	name_row.add_child(b.caption)
	if u.ai_controlled:
		name_row.add_child(MenuStyle.badge("GUEST", MenuStyle.GUEST))
	info.add_child(name_row)
	var job := MenuStyle.label("%s · Lv %d" % [Jobs.job_name(db, m.job), u.level], "Small")
	job.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_child(job)
	for vital: Array in [["HpBar", u.hp, u.max_hp], ["MpBar", u.mp, u.max_mp]]:
		var bar := ProgressBar.new()
		bar.theme_type_variation = vital[0]
		bar.show_percentage = false
		bar.max_value = maxi(1, vital[2])
		bar.value = vital[1]
		bar.custom_minimum_size = Vector2(128, 5)
		bar.size_flags_horizontal = SIZE_SHRINK_CENTER
		info.add_child(bar)
	b.tooltip_text = "\n".join(PackedStringArray([SPECIAL_NOTE if u.special else "", GUEST_NOTE if u.ai_controlled else ""])).strip_edges()
	MenuStyle.pass_mouse(b)
	return b


## Keep room for the hand on the left. A second row trades some sprite height for space,
## keeping names and bars at their normal size. Longer rosters scroll by focused tile.
func _fit_grid() -> void:
	var area := _grid_scroll.size
	var fit := int((area.x - 56 + TILE_GAP) / (TILE.x + TILE_GAP)) if area.x > 0 else MAX_COLUMNS
	var n := _tiles.size()
	var cols := clampi(fit, 1, maxi(1, mini(n, MAX_COLUMNS)))
	_grid.columns = cols
	var height := TILE.y
	if n > cols and area.y > 0:
		height = clampf(floorf((area.y - ROW_GAP) * 0.5), 232, TILE.y)
	for i in n:
		var b := _tiles[i]
		b.fit(height)
		var up := i - cols if i >= cols else i + cols * ((n - 1 - i) / cols)
		var down := i + cols if i + cols < n else i % cols
		b.focus_neighbor_left = b.get_path_to(_tiles[posmod(i - 1, n)])
		b.focus_neighbor_right = b.get_path_to(_tiles[posmod(i + 1, n)])
		b.focus_neighbor_top = b.get_path_to(_tiles[up])
		b.focus_neighbor_bottom = b.get_path_to(_tiles[down])
	if _index < n:
		_pointer.follow(_tiles[_index], _tiles[_index].tip(), true)


func _reveal_unit() -> void:
	if _grid.is_visible_in_tree() and _index < _tiles.size() and _tiles[_index].has_focus():
		_grid_scroll.ensure_control_visible(_tiles[_index])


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


## Updates the visible view of the selected unit.
func _select(i: int) -> void:
	_index = i
	for j in _tiles.size():
		_tiles[j].highlight(j == i)
	var m := party.members[i]
	if _unit_page.visible:
		_show(m)
	else:
		_show_card(m)
		_pointer.follow(_tiles[i], _tiles[i].tip())


func _show_card(m: Party.Member) -> void:
	var u := party.battle_unit(db, m)
	var look := art.dressed(db, m.unit_id, m.job, m.equipment())
	_card_face.show_face(art.dressed_face(look, "neutral", "portraits"), u.display_name)
	_card_name.text = u.display_name
	_card_level.text = "Lv %d" % u.level
	MenuStyle.clear(_card_badges)
	for tag in _tags(u):
		_card_badges.add_child(tag)
	var needed := Jobs.jp_to_next(u.job_level)
	var progress := "%d / %d" % [m.jp_in(m.job), needed] if needed > 0 else "MAX"
	_card_job.text = "%s   ·   Job Lv %d   ·   JP %s" % [Jobs.job_name(db, m.job), u.job_level, progress]
	MenuStyle.clear(_card_bars)
	for bar in [MenuStyle.bar("HP", u.hp, u.max_hp, "HpBar"), MenuStyle.bar("MP", u.mp, u.max_mp, "MpBar")]:
		bar.size_flags_horizontal = SIZE_EXPAND_FILL
		_card_bars.add_child(bar)
	MenuStyle.clear(_card_stats)
	for stat in ["atk", "def", "mag", "res", "spd", "move", "jump"]:
		_card_stats.add_child(MenuStyle.label(stat.to_upper() if stat.length() == 3 else stat.capitalize(), "Small"))
		var value := MenuStyle.label(str(u.get(stat)))
		value.size_flags_horizontal = SIZE_EXPAND_FILL
		value.custom_minimum_size.x = 26
		_card_stats.add_child(value)


# --- one unit's page -------------------------------------------------------

## Opens a unit's page: stats, gear, learned abilities, Equip and Change Job.
func open_unit(i: int) -> void:
	_grid_page.visible = false
	_unit_page.visible = true
	_select(i)
	_focus_actions()
	_refresh_hints()


## Back from a unit's page to the grid, with the pointer on the same unit.
func close_unit() -> void:
	_unit_page.visible = false
	_grid_page.visible = true
	if not _tiles.is_empty():
		_tiles[_index].grab_focus()
		_pointer.follow(_tiles[_index], _tiles[_index].tip(), true)
	_refresh_hints()


func _show(m: Party.Member) -> void:
	var u := party.battle_unit(db, m)
	var worn := m.equipment()
	var look := art.dressed(db, m.unit_id, m.job, worn)
	_switcher.text = "Q ◀   %d / %d   ▶ E" % [_index + 1, party.members.size()]
	_figure.show_frames(look.frames, art.scale_of(m.unit_id))
	_look.text = look.title
	_portrait.show_face(art.dressed_face(look, "neutral", "portraits"), Party.display_name(db, m))
	_name.text = u.display_name
	MenuStyle.clear(_badges)
	for tag in _tags(u):
		_badges.add_child(tag)
	var job_line := "%s · Lv %d · Job Lv %d" % [Jobs.job_name(db, m.job), u.level, u.job_level]
	if u.ai_controlled:
		job_line += " · AI-controlled in battle"
	_job.text = job_line
	MenuStyle.clear(_bars)
	_bars.add_child(MenuStyle.bar("HP", u.hp, u.max_hp, "HpBar"))
	_bars.add_child(MenuStyle.bar("MP", u.mp, u.max_mp, "MpBar"))

	MenuStyle.clear(_stats)
	for stat in ["atk", "mag", "def", "res", "spd", "move", "jump"]:
		_stats.add_child(MenuStyle.label(stat.to_upper() if stat.length() == 3 else stat.capitalize(), "Small"))
		var value := MenuStyle.label(str(u.get(stat)))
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
	if tab == "options":
		_hints.text = "Esc / B  Close"
	elif _unit_page.visible:
		_hints.text = "←→ Choose   ·   Enter / A  Confirm   ·   Q/E or LB/RB  Cycle unit   ·   Esc / B  Back"
	else:
		_hints.text = "←↑↓→ Choose   ·   Enter / A  Open   ·   Q/E or LB/RB  Cycle unit   ·   Esc / B  Close"


# --- intents ---------------------------------------------------------------

func _focus_actions() -> void:
	for b in _actions:
		if not b.disabled:
			b.grab_focus()
			return
	_actions[0].grab_focus()  # all greyed out: still focusable, so the reason shows


func _act(id: String) -> void:
	if party.members.is_empty() or party.members[_index].gear_locked:
		return
	if id == "equip":
		open_equip(_index)
	elif id == "change_job":
		open_jobs(_index)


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


## The Inventory tab, for callers that used to open the Items screen.
func open_items() -> ItemsScreen:
	show_tab("inventory")
	return _items


func _on_jobs_closed(i: int) -> void:
	_jobs.visible = false  # it is still handling the key that closed it; freed after this frame
	_jobs.queue_free()
	_jobs = null
	_back_to_unit(i, "change_job")


func _on_equip_closed(i: int) -> void:
	_equip.visible = false  # it is still handling the key that closed it; freed after this frame
	_equip.queue_free()
	_equip = null
	_back_to_unit(i, "equip")


## Returns from Equip or Job Assignment to the page of whoever they ended on.
func _back_to_unit(i: int, action: String) -> void:
	_home.visible = true
	_index = i
	if tab != "units":
		show_tab("units")
	_refresh()
	open_unit(i)
	_actions[ACTIONS.keys().find(action)].grab_focus()


## Backs out one step: from a unit's page to the grid, from a tab out of the menu.
func back() -> void:
	if tab == "units" and _unit_page.visible:
		close_unit()
	else:
		closed.emit()


## Q/E: the previous or next unit, on the grid or on a unit's page.
func _step(delta: int) -> void:
	if party.members.is_empty():
		return
	var focused := get_viewport().gui_get_focus_owner()
	var action := _actions.find(focused)
	var next := posmod(_index + delta, party.members.size())
	if _unit_page.visible:
		_select(next)
		if action >= 0 and not _actions[action].disabled:
			_actions[action].grab_focus()
		else:
			_focus_actions()
	else:
		_tiles[next].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _equip != null or _jobs != null or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
	elif tab == "units" and (event.is_action_pressed("menu_prev") or event.is_action_pressed("menu_next")):
		get_viewport().set_input_as_handled()
		_step(-1 if event.is_action_pressed("menu_prev") else 1)


## Tab keys work everywhere in the menu, before any control sees them. A binding being changed in
## Options gets every key first. Right-click backs out from anywhere on the page.
func _input(event: InputEvent) -> void:
	if _equip != null or _jobs != null or not is_visible_in_tree():
		return
	if tab == "options" and _settings_menu != null and _settings_menu.capturing(event):
		get_viewport().set_input_as_handled()
		return
	var step := _tab_step(event)
	if step != 0:
		get_viewport().set_input_as_handled()
		step_tab(step)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		back()


## A unit standing on a raised diamond. The figure and hand follow the same foot position.
class UnitTile:
	extends Button
	var figure := MenuStyle.Figure.new()
	var info := VBoxContainer.new()
	var caption := MenuStyle.label("")
	var lit := false
	var _feet := 0.0
	var _half := Vector2.ZERO

	func _init() -> void:
		theme_type_variation = "UnitTile"
		add_child(figure)
		add_child(info)
		info.add_theme_constant_override("separation", 4)
		caption.add_theme_font_size_override("font_size", 23)
		caption.add_theme_color_override("font_shadow_color", Color.BLACK)
		mouse_entered.connect(grab_focus)

	func fit(height: float) -> void:
		custom_minimum_size = Vector2(TILE.x, height)
		var depth := floorf(height * 0.12)
		_half = Vector2(depth * 2, depth)
		_feet = height - depth - 92
		figure.size = Vector2(TILE.x, _feet + 16)
		info.position = Vector2(0, _feet + depth + 10)
		info.size = Vector2(TILE.x, 82)
		queue_redraw()

	func tip() -> Vector2:
		return Vector2(TILE.x * 0.5 - _half.x * 0.67, _feet * 0.5)

	func highlight(active: bool) -> void:
		lit = active
		caption.add_theme_color_override("font_color", MenuStyle.GOLD if lit else MenuStyle.TEXT)
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, _feet)
		var left := c - Vector2(_half.x, 0)
		var right := c + Vector2(_half.x, 0)
		var front := c + Vector2(0, _half.y)
		var bottom := Vector2(0, 10)
		var tile := PackedVector2Array([c - Vector2(0, _half.y), right, front, left])
		var rim := MenuStyle.GOLD if lit else Color("697e94")
		if lit:
			var glow := PackedVector2Array()
			for p in tile:
				glow.append(c + (p - c) * 1.22)
			draw_colored_polygon(glow, Color(rim, 0.12))
		draw_colored_polygon([left, front, front + bottom, left + bottom], Color("101525"))
		draw_colored_polygon([right, front, front + bottom, right + bottom], Color("1b293c"))
		draw_colored_polygon(tile, Color("674d28") if lit else Color("283951"))
		tile.append(tile[0])
		draw_polyline(tile, rim, 2.0 if lit else 1.2, true)
		if lit:
			draw_polyline([left + bottom, front + bottom, right + bottom], Color(rim, 0.55), 1.5, true)
