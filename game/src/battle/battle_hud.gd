class_name BattleHud
extends CanvasLayer
## On-screen UI for the battle prototype. Built in code so agents can edit it as plain text.

signal ability_pressed(ability_id: String)
signal end_turn_pressed

var _actor_label := Label.new()
var _timeline_label := Label.new()
var _message := Label.new()
var _hover_label := Label.new()
var _actions := HBoxContainer.new()
var _map_label := Label.new()


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var actor_panel := _panel(root, Control.PRESET_TOP_LEFT, Vector2(16, 16))
	actor_panel.add_child(_actor_label)

	var timeline_panel := _panel(root, Control.PRESET_TOP_RIGHT, Vector2(-16, 16))
	timeline_panel.add_child(_timeline_label)

	_message.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_message.position.y = 18
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.add_theme_font_size_override("font_size", 22)
	_message.add_theme_constant_override("outline_size", 6)
	_message.add_theme_color_override("font_outline_color", Color.BLACK)
	root.add_child(_message)

	var bottom := _panel(root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -16))
	bottom.add_child(_actions)

	var help_panel := _panel(root, Control.PRESET_BOTTOM_LEFT, Vector2(16, -16))
	var help_box := VBoxContainer.new()
	help_panel.add_child(help_box)
	help_box.add_child(_map_label)
	help_box.add_child(_hover_label)
	var help := Label.new()
	help.text = "Click blue: move · Ability then red: act · Space: end turn\nQ/E: rotate · Wheel: zoom · Right-click/Esc: cancel"
	help.modulate = Color(1, 1, 1, 0.7)
	help_box.add_child(help)


func _panel(parent: Control, preset: Control.LayoutPreset, offset: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	parent.add_child(p)
	p.set_anchors_and_offsets_preset(preset)
	match preset:
		Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT:
			p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_CENTER_TOP:
			p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM]:
		p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.position += offset
	return p


func set_map_name(map_name: String) -> void:
	_map_label.text = map_name


func set_actor(u: BattleUnit, db: GameData) -> void:
	if u == null:
		_actor_label.text = ""
		return
	var job: Dictionary = db.get_record("jobs", u.job)
	_actor_label.text = "%s  (%s Lv %d)\nHP %d/%d   MP %d/%d\nATK %d  DEF %d  MAG %d  RES %d\nSPD %d  MOVE %d  JUMP %d" % [
		u.display_name, job.get("name", u.job), u.level, u.hp, u.max_hp, u.mp, u.max_mp,
		u.atk, u.def, u.mag, u.res, u.spd, u.move, u.jump]


func set_timeline(order: Array[BattleUnit]) -> void:
	var lines := PackedStringArray(["Turn order"])
	for u in order:
		lines.append(("▶ " if u.team == "player" else "✖ ") + u.display_name)
	_timeline_label.text = "\n".join(lines)


func set_hover(c: Vector2i, map: BattleMap, db: GameData, u: BattleUnit) -> void:
	var t: Dictionary = db.get_record("terrain", map.terrain_at(c))
	var text := "Tile %d,%d  height %d  %s" % [c.x, c.y, map.height_at(c), t.get("name", "?")]
	if u != null:
		text += "  |  %s %d/%d HP" % [u.display_name, u.hp, u.max_hp]
	_hover_label.text = text


func show_message(text: String, big: bool = false) -> void:
	_message.text = text
	_message.add_theme_font_size_override("font_size", 34 if big else 22)


## Rebuilds the ability buttons. Pass u = null to hide them.
func set_actions(u: BattleUnit, db: GameData, can_act: bool) -> void:
	for child in _actions.get_children():
		child.queue_free()
	if u == null:
		_actions.get_parent().visible = false
		return
	_actions.get_parent().visible = true
	for ability_id in u.abilities:
		var a: Dictionary = db.get_record("abilities", ability_id)
		var b := Button.new()
		var cost := int(a.get("mp_cost", 0))
		b.text = str(a.get("name", ability_id)) + (" (%d MP)" % cost if cost > 0 else "")
		b.tooltip_text = str(a.get("description", ""))
		b.disabled = not can_act or u.mp < cost
		b.pressed.connect(func() -> void: ability_pressed.emit(ability_id))
		_actions.add_child(b)
	var end := Button.new()
	end.text = "End Turn"
	end.pressed.connect(func() -> void: end_turn_pressed.emit())
	_actions.add_child(end)
