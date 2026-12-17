@tool
extends Control
## Top-down painter for a BattleMap. It only draws and reports clicks;
## the Map Editor decides what a click does.

signal paint(cell: Vector2i, button: int, is_drag: bool)
signal hovered(cell: Vector2i)
signal undo_requested

var map: BattleMap
var terrain_db: Dictionary = {}
var _hover := Vector2i(-1, -1)
var _last_painted := Vector2i(-1, -1)
var _drag_button := 0


func _ready() -> void:
	focus_mode = Control.FOCUS_CLICK
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	custom_minimum_size = Vector2(200, 200)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL


func _cell_size() -> float:
	if map == null:
		return 32.0
	return clampf(minf(size.x / map.width, size.y / map.depth), 1.0, 64.0)


func _origin() -> Vector2:
	var used := Vector2(map.width, map.depth) * _cell_size()
	return Vector2(maxf(0.0, (size.x - used.x) * 0.5), maxf(0.0, (size.y - used.y) * 0.5))


func _cell_at(pos: Vector2) -> Vector2i:
	var p := (pos - _origin()) / _cell_size()
	return Vector2i(floori(p.x), floori(p.y))


func _gui_input(event: InputEvent) -> void:
	if map == null:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_Z and (event.ctrl_pressed or event.meta_pressed):
		undo_requested.emit()
		accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
			_drag_button = mb.button_index
			var c := _cell_at(mb.position)
			if map.in_grid(c):
				_last_painted = c
				paint.emit(c, _drag_button, false)
			accept_event()
		elif not mb.pressed and mb.button_index == _drag_button:
			_drag_button = 0
			_last_painted = Vector2i(-1, -1)
	elif event is InputEventMouseMotion:
		var c := _cell_at(event.position)
		if c != _hover:
			_hover = c
			queue_redraw()
			if map.in_grid(c):
				hovered.emit(c)
		if _drag_button != 0 and map.in_grid(c) and c != _last_painted:
			_last_painted = c
			paint.emit(c, _drag_button, true)


func _draw() -> void:
	if map == null:
		return
	var cs := _cell_size()
	var o := _origin()
	var font := get_theme_default_font()
	var fsize := int(clampf(cs * 0.36, 8.0, 16.0))
	for c in map.cells():
		var rect := Rect2(o + Vector2(c) * cs, Vector2(cs, cs))
		var t: Dictionary = terrain_db.get(map.terrain_at(c), {})
		var h := map.height_at(c)
		var col := Color.from_string(str(t.get("color", "#ff00ff")), Color.MAGENTA)
		col = col.darkened(0.3).lightened(minf(h * 0.07, 0.6))
		draw_rect(rect, col)
		draw_rect(rect, Color(0, 0, 0, 0.4), false, 1.0)
		if not t.get("walkable", true):
			draw_line(rect.position, rect.end, Color(0, 0, 0, 0.6), 2.0)
			draw_line(Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y), Color(0, 0, 0, 0.6), 2.0)
		if cs >= 18.0:
			draw_string(font, rect.position + Vector2(3, fsize + 1), str(h), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(1, 1, 1, 0.9))
	for i in map.player_spawns.size():
		_marker(map.player_spawns[i], str(i + 1), Color(0.25, 0.5, 1.0), cs, o, font, fsize)
	for e in map.enemies:
		_marker(e.cell, str(e.unit).substr(0, 2).to_upper(), Color(0.9, 0.25, 0.2), cs, o, font, fsize)
	if map.in_grid(_hover):
		draw_rect(Rect2(o + Vector2(_hover) * cs, Vector2(cs, cs)), Color(1, 0.9, 0.3), false, 2.0)


func _marker(c: Vector2i, text: String, color: Color, cs: float, o: Vector2, font: Font, fsize: int) -> void:
	var center := o + (Vector2(c) + Vector2(0.5, 0.5)) * cs
	draw_circle(center, cs * 0.32, color)
	draw_arc(center, cs * 0.32, 0, TAU, 24, Color.WHITE, 1.5)
	if cs >= 12.0:
		draw_string(font, center + Vector2(-cs * 0.5, fsize * 0.35), text, HORIZONTAL_ALIGNMENT_CENTER, cs, fsize, Color.WHITE)
