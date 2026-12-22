class_name BattleHud
extends CanvasLayer
## On-screen UI for battles. Built in code so agents can edit it as plain text.
## Shows state and sends intents (commands, submenu picks, dialog advance); it never changes rules.

signal command_chosen(command_id: String)
signal option_chosen(menu: String, option_id: String)
signal dialog_advanced
signal pause_toggled(paused: bool)
signal pause_requested

const DialogPortrait := preload("res://src/battle/dialog_portrait.gd")
const RARITY_COLORS := {
	"common": Color(0.85, 0.85, 0.85), "uncommon": Color(0.45, 0.85, 0.45), "rare": Color(0.4, 0.65, 1.0),
	"epic": Color(0.75, 0.45, 1.0), "legendary": Color(1.0, 0.62, 0.25),
}
const TEAM_COLORS := {"player": Color(0.55, 0.75, 1.0), "enemy": Color(1.0, 0.5, 0.45)}
const HIGHLIGHT := Color(1.0, 0.85, 0.35)
const MENU_WIDTH := 170
const OPTIONS_HEIGHT := 236.0  # six rows above the map controls
const SCREEN_ARROWS := ["↓", "↘", "→", "↗", "↑", "↖", "←", "↙"]
const COMPASS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

var _unit_text := RichTextLabel.new()
var _order_panel: PanelContainer
var _objective := RichTextLabel.new()
var _timeline := RichTextLabel.new()
var _message := Label.new()
var _hover_label := Label.new()
var _map_label := Label.new()
var _compass := Label.new()
var _north_index := -1
var _help := Label.new()
var _camera_help := ""
var _unit_panel: PanelContainer
var _help_panel: PanelContainer
var _menu_panel: PanelContainer
var _menu_title := Label.new()
var _commands := VBoxContainer.new()
var _options_panel: PanelContainer
var _options_title := Label.new()
var _options_scroll := ScrollContainer.new()
var _options := VBoxContainer.new()
var _options_menu := ""
var _forecast_panel: PanelContainer
var _forecast := RichTextLabel.new()
var _dialog_panel: PanelContainer
var _dialog_badge := Label.new()
var _dialog_face := DialogPortrait.new()
var _dialog_name := Label.new()
var _dialog_text := Label.new()
var _dialog_hint := Label.new()
var _reveal: Tween
var _text_speed := "Instant"
var _pause_button := Button.new()
var _pause_panel: PanelContainer
var _playback_panel: PanelContainer
var _result_panel: PanelContainer
var _result_title := Label.new()
var _result_text := Label.new()
var _replay_hint := Label.new()
var _return_button := Button.new()
var _combat_ended := false
var _ai_mode := false


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)

	_unit_panel = _panel(root, Control.PRESET_TOP_LEFT, Vector2(16, 16))
	_rich(_unit_text, 330)
	_unit_panel.add_child(_unit_text)

	_order_panel = _panel(root, Control.PRESET_TOP_RIGHT, Vector2(-16, 16))
	var order_box := VBoxContainer.new()
	order_box.add_theme_constant_override("separation", 10)
	_order_panel.add_child(order_box)
	_rich(_objective, 210)
	_objective.visible = false
	order_box.add_child(_objective)
	_rich(_timeline, 210)
	order_box.add_child(_timeline)

	_message.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_message.position.y = 18
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.add_theme_constant_override("outline_size", 6)
	_message.add_theme_color_override("font_outline_color", Color.BLACK)
	root.add_child(_message)

	var menus := HBoxContainer.new()
	menus.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	menus.position = Vector2(16, -60)
	menus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menus.add_theme_constant_override("separation", 8)
	root.add_child(menus)
	_menu_panel = _box(menus, _menu_title, _commands)
	_options_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_options_scroll.follow_focus = true
	_options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options_scroll.add_child(_options)
	_options_panel = _box(menus, _options_title, _options_scroll)
	_menu_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_options_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	_forecast_panel = _panel(root, Control.PRESET_CENTER_RIGHT, Vector2(-16, 0))
	_rich(_forecast, 300)
	_forecast_panel.add_child(_forecast)

	_help_panel = _panel(root, Control.PRESET_BOTTOM_LEFT, Vector2(16, -16))
	var help_box := VBoxContainer.new()
	_help_panel.add_child(help_box)
	help_box.add_child(_map_label)
	_compass.modulate = HIGHLIGHT
	help_box.add_child(_compass)
	help_box.add_child(_hover_label)
	_help.modulate = Color(1, 1, 1, 0.7)
	help_box.add_child(_help)

	_dialog_panel = _panel(root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -24))
	var bubble := MenuStyle.Leather.new(MenuStyle.CARD, 16, 14)  # the chat bubble: lighter hide
	bubble.content_margin_left = 20
	bubble.content_margin_right = 24
	_dialog_panel.add_theme_stylebox_override("panel", bubble)
	_dialog_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialog_panel.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			advance_dialog())
	var dialog_row := HBoxContainer.new()
	dialog_row.add_theme_constant_override("separation", 14)
	_dialog_panel.add_child(dialog_row)
	_dialog_badge.custom_minimum_size = Vector2(64, 64)
	_dialog_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialog_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dialog_badge.add_theme_font_size_override("font_size", 30)
	dialog_row.add_child(_dialog_badge)
	dialog_row.add_child(_dialog_face)
	var dialog_col := VBoxContainer.new()
	dialog_col.alignment = BoxContainer.ALIGNMENT_CENTER
	dialog_row.add_child(dialog_col)
	_dialog_name.add_theme_font_override("font", GameFonts.name_font())
	_dialog_name.add_theme_font_size_override("font_size", 24)
	_dialog_text.add_theme_font_override("font", GameFonts.name_font())
	dialog_col.add_child(_dialog_name)
	_dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_text.custom_minimum_size = Vector2(760, 54)
	_dialog_text.add_theme_font_size_override("font_size", 20)
	dialog_col.add_child(_dialog_text)
	_dialog_hint.modulate = Color(1, 1, 1, 0.55)
	_dialog_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dialog_col.add_child(_dialog_hint)

	_pause_panel = _panel(root, Control.PRESET_BOTTOM_RIGHT, Vector2(-16, -16))
	_pause_panel.visible = false
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.pressed.connect(pause_requested.emit)
	_pause_panel.add_child(_pause_button)

	_playback_panel = _panel(root, Control.PRESET_BOTTOM_RIGHT, Vector2(-16, -16))
	_playback_panel.visible = false

	_result_panel = _panel(root, Control.PRESET_CENTER_TOP, Vector2(0, 20))
	var result_box := VBoxContainer.new()
	result_box.add_theme_constant_override("separation", 10)
	_result_panel.add_child(result_box)
	_result_title.add_theme_font_size_override("font_size", 44)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_box.add_child(_result_title)
	_result_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_text.add_theme_font_size_override("font_size", 20)
	result_box.add_child(_result_text)
	_replay_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_replay_hint.hide()
	result_box.add_child(_replay_hint)
	_return_button.hide()
	result_box.add_child(_return_button)

	for p in [_unit_panel, _menu_panel, _options_panel, _forecast_panel, _dialog_panel, _result_panel]:
		p.visible = false


# --- building blocks -------------------------------------------------------

func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 17
	t.set_font("normal_font", "RichTextLabel", GameFonts.stat())
	t.set_font("bold_font", "RichTextLabel", GameFonts.name_font())
	t.set_stylebox("panel", "PanelContainer", MenuStyle.Leather.new(MenuStyle.LEATHER, 12, 8))
	MenuStyle.shade_text(t)
	t.set_color("font_shadow_color", "RichTextLabel", Color(0.08, 0.04, 0.02, 0.85))
	t.set_constant("shadow_offset_x", "RichTextLabel", 1)
	t.set_constant("shadow_offset_y", "RichTextLabel", 2)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0.2)
	normal.set_corner_radius_all(4)
	normal.set_content_margin_all(6)
	normal.content_margin_left = 12
	var hover := normal.duplicate()
	hover.bg_color = Color(1, 0.9, 0.7, 0.12)
	var focus := normal.duplicate()
	focus.bg_color = Color(1, 0.85, 0.35, 0.18)
	focus.border_color = HIGHLIGHT
	focus.set_border_width_all(2)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(1, 1, 1, 0.02)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", focus)
	t.set_stylebox("focus", "Button", focus)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))
	t.set_constant("separation", "VBoxContainer", 4)
	return t


func _panel(parent: Control, preset: Control.LayoutPreset, offset: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	parent.add_child(p)
	p.set_anchors_and_offsets_preset(preset)
	match preset:
		Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_RIGHT:
			p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_CENTER_TOP, Control.PRESET_CENTER:
			p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM]:
		p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if preset in [Control.PRESET_CENTER, Control.PRESET_CENTER_RIGHT, Control.PRESET_CENTER_LEFT]:
		p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.position += offset
	return p


func _box(parent: Control, title: Label, list: Control) -> PanelContainer:
	var p := PanelContainer.new()
	parent.add_child(p)
	var col := VBoxContainer.new()
	p.add_child(col)
	title.modulate = Color(1, 1, 1, 0.6)
	col.add_child(title)
	list.custom_minimum_size.x = MENU_WIDTH
	col.add_child(list)
	return p


func _rich(label: RichTextLabel, width: int) -> void:
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.custom_minimum_size.x = width
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func _hex(c: Color) -> String:
	return c.to_html(false)


# --- unit and turn order ---------------------------------------------------

func set_map_name(map_name: String) -> void:
	_map_label.text = map_name


func configure(settings: GameSettings) -> void:
	_pause_panel.show()
	_pause_button.text = "Ⅱ   Pause   [%s]" % settings.hint("pause_game")
	var accept := settings.hint("ui_accept")
	var back := settings.hint("ui_cancel")
	var zoom := "%s / %s" % [settings.hint("zoom_in"), settings.hint("zoom_out")]
	if not settings.controller:
		accept = "Click or " + accept
		zoom = "Wheel or " + zoom
	_camera_help = "%s/%s rotate   ·   %s zoom" % [settings.hint("rotate_left"), settings.hint("rotate_right"), zoom]
	var controls := "%s move   ·   %s select   ·   %s back" % [settings.direction_hint(), accept, back]
	_help.text = _camera_help if _combat_ended else controls + "\n" + _camera_help
	_dialog_hint.text = "%s advance   ·   %s skip" % [accept, back]
	_replay_hint.text = "Press %s to play again" % settings.hint("replay")
	_replay_hint.show()
	_timeline.visible = settings.options.timeline and not _combat_ended
	_order_panel.visible = not _combat_ended and (_objective.visible or _timeline.visible)
	if _text_speed != settings.options.text:
		_text_speed = settings.options.text
		if is_dialog_open():
			_reveal_text()


func over_pause_button(position: Vector2) -> bool:
	return _pause_button.is_visible_in_tree() and _pause_button.get_global_rect().has_point(position)


func set_objective(text: String) -> void:
	_objective.visible = not text.is_empty()
	_objective.text = "[color=#aaaaaa]Victory condition[/color]\n[font_size=19][color=#%s][b]%s[/b][/color][/font_size]" % [_hex(HIGHLIGHT), text]


## Screen direction of map north. Rotating the view never rotates the saved facing.
func set_north(screen_index: int) -> void:
	if _north_index == screen_index:
		return
	_north_index = screen_index
	var up: String = COMPASS[posmod(screen_index - 4, 8)]
	_compass.text = "True North %s     Camera North ↑ %s" % [SCREEN_ARROWS[screen_index], up]
	for button in _commands.get_children():
		var id: String = button.get_meta("id", "")
		if BattleMap.FACINGS.has(id):
			button.text = _facing_label(id)


func _facing_label(id: String) -> String:
	var turns := BattleMap.FACINGS.keys().find(id)
	return "%s   Map %s" % [SCREEN_ARROWS[posmod(_north_index - 2 * turns, 8)], id.capitalize()]


func show_facing() -> void:
	var options: Array[Dictionary] = []
	for id in BattleMap.FACINGS:
		options.append({"id": id, "label": _facing_label(id)})
	show_commands("End turn facing", options)


func show_playback(rng_seed: int, current: int, total: int) -> void:
	var caption := "Seed %d  ·  %d/%d" % [rng_seed, current, total]
	_dialog_hint.visible = false
	_help.text = "Q/E rotate  ·  Wheel zoom"
	_playback_panel.visible = true
	var button := Button.new()
	_playback_panel.add_child(button)
	button.process_mode = Node.PROCESS_MODE_ALWAYS  # keep the resume button live while paused
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.text = "%s    Pause [Space]" % caption
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	button.shortcut = Shortcut.new()
	button.shortcut.events = [key]
	button.toggled.connect(func(paused: bool) -> void:
		button.text = "%s    %s [Space]" % [caption, "Resume" if paused else "Pause"]
		pause_toggled.emit(paused))


func set_actor(u: BattleUnit, db: GameData, submerged: bool = false) -> void:
	_unit_panel.visible = u != null
	if u == null:
		return
	var job_name := Jobs.job_name(db, u.job)
	var tags := PackedStringArray()
	if u.special:
		tags.append("★ Special")
	if u.ai_controlled:
		tags.append("AI ally")
	if u.is_undead():
		tags.append("Undead")
	if u.job_level != u.level:
		tags.append("Job Lv %d" % u.job_level)
	if submerged and u.is_alive():
		tags.append("Submerged · Move only")
	var lines := PackedStringArray()
	var role := "" if u.display_name == job_name else job_name + " "
	lines.append("[font=%s][font_size=24][color=#%s]%s[/color][/font_size][/font]   %sLv %d" % [GameFonts.NAME, _hex(TEAM_COLORS.get(u.team, Color.WHITE)), u.display_name, role, u.level])
	if not tags.is_empty():
		lines.append("[color=#%s]%s[/color]" % [_hex(HIGHLIGHT), "  ·  ".join(tags)])
	if u.is_down():
		var remaining := "Last chance to revive" if u.ko_turns == 0 else "%d turn%s left to revive" % [u.ko_turns, "" if u.ko_turns == 1 else "s"]
		if u.is_undead():
			remaining = "Cannot be revived"
		lines.append("[color=#ff7766]Knocked out · %s[/color]" % remaining)
	lines.append("HP %d/%d    MP %d/%d" % [u.hp, u.max_hp, u.mp, u.max_mp])
	lines.append("ATK %d  DEF %d  MAG %d  RES %d  SPD %d  ACC %d  EVA %d" % [u.atk, u.def, u.mag, u.res, u.spd, u.acc, u.eva])
	if u.move_pattern == "fly":
		lines.append("Fly %d   Lands on dry ground" % u.move)
	else:
		lines.append("Move %d%s   Jump %d" % [u.move, " (straight lines)" if u.move_pattern == "line" else "", u.jump])
	lines.append("Facing  Map %s" % str(BattleMap.FACINGS.find_key(u.facing)).capitalize())
	if u.guarding:
		lines.append("[color=#%s]Shield raised: damage halved[/color]" % _hex(HIGHLIGHT))
	if not u.statuses.is_empty():
		var shown := PackedStringArray()
		for id: String in u.statuses:
			shown.append("%s %d" % [id.capitalize(), u.statuses[id]])
		lines.append("[color=#%s]%s[/color]" % [_hex(HIGHLIGHT), "  ·  ".join(shown)])
	if not u.equipment.is_empty():
		var gear := PackedStringArray()
		for item_id in u.equipment:
			var item := db.get_record("items", item_id)
			var rarity := str(item.get("rarity", "common"))
			gear.append("[color=#%s]%s[/color]" % [_hex(RARITY_COLORS.get(rarity, Color.WHITE)), item.get("name", item_id)])
		lines.append("[font_size=15]%s[/font_size]" % ", ".join(gear))
	_unit_text.text = "\n".join(lines)


func set_timeline(order: Array[BattleUnit]) -> void:
	var lines := PackedStringArray(["[color=#aaaaaa]Turn order[/color]"])
	for u in order:
		var color: Color = TEAM_COLORS.get(u.team, Color.WHITE)
		var mark := "✖" if u.team == "enemy" else ("◆" if u.ai_controlled else "▶")
		var text := "%s %s" % [mark, u.display_name]
		if u.is_down():
			color = Color(0.6, 0.6, 0.6)
			text += "  KO %d" % u.ko_turns
		lines.append("[color=#%s]%s[/color]" % [_hex(color), text])
	_timeline.text = "\n".join(lines)


func clear_hover() -> void:
	_hover_label.text = ""


func set_hover(c: Vector2i, map: BattleMap, db: GameData, u: BattleUnit) -> void:
	var t: Dictionary = db.get_record("terrain", map.terrain_at(c))
	var text := "Tile %d,%d  height %d  %s" % [c.x, c.y, map.height_at(c), t.get("name", "?")]
	if u != null:
		text += "  |  %s %s" % [u.display_name, "KO %d" % u.ko_turns if u.is_down() else "%d/%d HP" % [u.hp, u.max_hp]]
		text += "  ·  Facing %s" % str(BattleMap.FACINGS.find_key(u.facing)).capitalize()
	_hover_label.text = text


func show_message(text: String, big: bool = false) -> void:
	_message.text = text
	_message.add_theme_font_size_override("font_size", 34 if big else 22)


# --- command menus ---------------------------------------------------------

## The command list: [{"id", "label", "enabled", "reason"}]. In AI mode the menu only shows
## what the AI picks (see highlight()); clicks and keys do nothing.
func show_commands(title: String, commands: Array[Dictionary], ai_mode: bool = false) -> void:
	_ai_mode = ai_mode
	_menu_title.text = title
	_fill(_commands, commands, func(id: String) -> void: command_chosen.emit(id))
	_menu_panel.visible = true
	hide_options()
	if not ai_mode:
		_focus_first(_commands)


## A submenu (Skill, Shield, Item or Throw Item). The title follows the learned command's label.
func show_options(menu: String, options: Array[Dictionary], ai_mode: bool = false) -> void:
	_options_menu = menu
	_options_title.text = menu.capitalize()
	for button in _commands.get_children():
		if button.get_meta("id") == menu:
			_options_title.text = button.get_meta("label")
			break
	if options.is_empty():
		var empty := {"item": "No potions", "throw": "Nothing to throw"}
		options = [{"id": "", "label": str(empty.get(menu, "Nothing learned yet")), "enabled": false, "reason": ""}]
	_fill(_options, options, func(id: String) -> void: option_chosen.emit(menu, id))
	_options_panel.visible = true
	_options_scroll.custom_minimum_size.y = minf(_options.get_combined_minimum_size().y, OPTIONS_HEIGHT)
	_options_scroll.scroll_vertical = 0
	if not ai_mode:
		_focus_first(_options)


func hide_options() -> void:
	if _options_panel.visible and not _ai_mode:
		for button in _commands.get_children():
			if button.get_meta("id") == _options_menu:
				button.grab_focus()
	_options_panel.visible = false


func options_open() -> bool:
	return _options_panel.visible


func hide_menus() -> void:
	_menu_panel.visible = false
	_options_panel.visible = false


## AI mode: marks the entry the AI picked, in the submenu if it is open.
func highlight(entry_id: String) -> void:
	for list in [_commands, _options]:
		for b in list.get_children():
			var picked: bool = b.get_meta("id", "") == entry_id and list.is_visible_in_tree()
			b.add_theme_color_override("font_color", HIGHLIGHT if picked else Color.WHITE)
			b.text = ("▶ " if picked else "") + str(b.get_meta("label", b.text))
			if picked:
				b.add_theme_stylebox_override("normal", b.get_theme_stylebox("focus"))
			else:
				b.remove_theme_stylebox_override("normal")


func _fill(list: VBoxContainer, entries: Array[Dictionary], on_press: Callable) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	for e in entries:
		var b := Button.new()
		b.text = str(e.label)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not e.get("enabled", true)
		if b.disabled:
			b.focus_mode = Control.FOCUS_NONE
		b.set_meta("id", str(e.id))
		b.set_meta("label", str(e.label))
		var tip := str(e.get("reason", "")) if b.disabled else str(e.get("description", ""))
		b.tooltip_text = tip
		if _ai_mode:
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.focus_mode = Control.FOCUS_NONE
		else:
			var id := str(e.id)
			b.pressed.connect(func() -> void: on_press.call(id))
		list.add_child(b)


func _focus_first(list: VBoxContainer) -> void:
	for b in list.get_children():
		if b is Button and not b.disabled:
			b.grab_focus()
			return


# --- forecast, dialog, result ----------------------------------------------

## Before committing to an action on a unit: hit chance, damage or healing, and the scripted note.
func show_forecast(attacker: BattleUnit, target: BattleUnit, ability_name: String, f: Dictionary) -> void:
	var lines := PackedStringArray()
	lines.append("[b]%s[/b] → [b]%s[/b]   %s" % [attacker.display_name, target.display_name, ability_name])
	if str(f.kind) in ["physical", "magical"]:
		lines.append("From the %s" % f.side)
	match str(f.kind):
		"heal", "revive":
			var effect := "Restores %d HP" if f.kind == "heal" else "Revives with %d HP"
			var odds := "[b]%d%%[/b]  " % f.hit if f.hit < 100 else ""
			lines.append(odds + (effect % f["min"]))
		"status":
			pass  # The forecast note gives the chance of the effect taking hold.
		"guard":
			lines.append("Halves damage until the next turn")
		_:
			var dmg := str(f["min"]) if f["min"] == f["max"] else "%d–%d" % [f["min"], f["max"]]
			if int(f.hit) <= 0:
				lines.append("Hit [b]0%[/b]    [color=#ff7766]Can't hit[/color]")
			else:
				lines.append("Hit [b]%d%%[/b]    Damage %s" % [f.hit, dmg])
			if int(f.crit) > 0 and int(f.hit) > 0:
				lines.append("Critical %d (%d%% chance)" % [f.crit_amount, f.crit])
			if int(f.hit) > 0:
				var ko := Combat.ko_chance(f, target.hp)
				var left := maxi(0, target.hp - int(f["max"]))
				lines.append("%s HP %d → %d%s" % [target.display_name, target.hp, left, "   [color=#ff7766]KO %d%%[/color]" % roundi(ko * 100) if ko > 0 else ""])
	if int(f.hit) < 100:
		var chances := PackedStringArray()
		for outcome in GameData.FAILED_OUTCOMES:
			if int(f[outcome]) > 0:
				chances.append("%s %d%%" % [outcome.capitalize(), f[outcome]])
		lines.append("  ·  ".join(chances))
	if f.friendly and str(f.kind) in ["physical", "magical", "harm"]:
		lines.append("[color=#ffaa44][b]Friendly fire![/b][/color]")
	if str(f.note) != "" and str(f.note) != "Friendly fire!":
		lines.append("[i]%s[/i]" % f.note)
	_forecast.text = "\n".join(lines)
	_forecast_panel.visible = true


## An item's forecast for everyone it would touch, center first: [{"unit", "forecast"}]. A splash
## heals foes and hurts friends alike, so each line names the side.
func show_item_forecast(user: BattleUnit, label: String, entries: Array[Dictionary]) -> void:
	var lines := PackedStringArray()
	lines.append("[b]%s[/b]   %s" % [user.display_name, label])
	for e in entries:
		var t: BattleUnit = e.unit
		var f: Dictionary = e.forecast
		var who := "[color=#%s]%s[/color]" % [_hex(TEAM_COLORS.get(t.team, Color.WHITE)), t.display_name]
		var what := ""
		match str(f.kind):
			"heal":
				if f["min"] > 0:
					var gain := mini(f["min"], t.max_hp - t.hp)
					what = "+%d HP" % gain
					if f.restore_mp == 0:
						what += "  (%d → %d)" % [t.hp, t.hp + gain]
			"revive":
				what = "Revives with %d HP" % mini(t.max_hp, f["min"])
			"guard":
				what = "Shield up"
			_:
				var dmg := str(f["min"]) if f["min"] == f["max"] else "%d–%d" % [f["min"], f["max"]]
				what = "Hit %d%%  ·  %s damage" % [f.hit, dmg]
				var ko := Combat.ko_chance(f, t.hp)
				if ko > 0:
					what += "  [color=#ff7766]KO %d%%[/color]" % roundi(ko * 100)
		if f.restore_mp > 0:
			var mp := mini(f.restore_mp, t.max_mp - t.mp)
			what += "  ·  +%d MP" % mp if what != "" else "+%d MP  (%d → %d)" % [mp, t.mp, t.mp + mp]
		var tag := ""
		if str(f.kind) == "harm":
			tag = "  [color=#d9a0ff]Undead[/color]"
		elif t.is_enemy_of(user) and str(f.kind) in ["heal", "revive", "guard"]:
			tag = "  [color=#ffaa44]Foe![/color]"
		elif f.friendly and str(f.kind) in ["physical", "magical"]:
			tag = "  [color=#ffaa44]Friendly fire![/color]"
		lines.append("%s   %s%s" % [who, what, tag])
	_forecast.text = "\n".join(lines)
	_forecast_panel.visible = true


func hide_forecast() -> void:
	_forecast_panel.visible = false


## One line of dialogue. Tips and narration keep their badge.
func show_dialog(speaker: String, text: String, color: Color, parts: Dictionary = {}, mood := "neutral") -> void:
	hide_forecast()
	var tip := speaker == ""
	_dialog_name.text = "Tip" if tip else speaker
	_dialog_name.add_theme_color_override("font_color", HIGHLIGHT if tip else color)
	_dialog_badge.text = "?" if tip else speaker.left(1)
	var badge := StyleBoxFlat.new()
	badge.bg_color = (HIGHLIGHT if tip else color).darkened(0.45)
	badge.set_corner_radius_all(32)
	_dialog_badge.add_theme_stylebox_override("normal", badge)
	_dialog_face.set_speaker(parts, mood, text)
	_dialog_badge.visible = not _dialog_face.visible
	_dialog_text.text = text
	_dialog_panel.visible = true
	_help_panel.visible = false
	_dialog_text.visible_ratio = 0.0
	_reveal_text()


func _reveal_text() -> void:
	if _reveal != null:
		_reveal.kill()
	var start := _dialog_text.visible_ratio
	if start >= 1.0 or _dialog_text.text.is_empty():
		_finish_line()
		return
	# Instant still gives the speaker time to act, without delaying input.
	var rate: float = {"Slow": 24.0, "Normal": 45.0, "Fast": 80.0, "Instant": 24.0}[_text_speed]
	var duration := (1.0 - start) * _dialog_text.text.length() / rate
	_reveal = create_tween().set_ignore_time_scale()
	if _text_speed == "Instant":
		_dialog_text.visible_ratio = 1.0
	else:
		_reveal.tween_property(_dialog_text, "visible_ratio", 1.0, duration)
	if _dialog_face.visible:
		_reveal.parallel().tween_method(_dialog_face.read_to, start, 1.0, duration)
	_reveal.tween_callback(_finish_line)


func _finish_line() -> void:
	_dialog_text.visible_ratio = 1.0
	_dialog_face.finish_line()


func advance_dialog() -> void:
	if _dialog_text.visible_ratio < 1.0:
		_reveal.kill()
		_finish_line()
	else:
		dialog_advanced.emit()


func hide_dialog() -> void:
	if _reveal != null:
		_reveal.kill()
	_dialog_face.clear()
	_dialog_panel.visible = false
	_help_panel.visible = true


func is_dialog_open() -> bool:
	return _dialog_panel.visible


## The closing dialogue and results share a board with no active turn.
func end_combat() -> void:
	_combat_ended = true
	_unit_panel.visible = false
	_order_panel.visible = false
	hide_menus()
	hide_forecast()
	show_message("")
	clear_hover()
	_help.text = _camera_help if _pause_panel.visible else "Q/E rotate  ·  Wheel zoom"


func show_result(title: String, lines: PackedStringArray, color: Color) -> void:
	_playback_panel.visible = false
	hide_dialog()
	_result_title.text = title
	_result_title.add_theme_color_override("font_color", color)
	_result_text.text = "\n".join(lines)
	_result_panel.visible = true


func offer_return(caption: String, action: Callable) -> void:
	_return_button.text = caption
	_return_button.pressed.connect(action, CONNECT_ONE_SHOT)
	_return_button.show()
	_return_button.grab_focus()
