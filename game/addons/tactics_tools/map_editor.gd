@tool
extends VBoxContainer
## Battle map editor: paint heights, terrain and spawns on a grid, see a live 3D preview,
## and playtest the map in the real battle scene with one click.

const MapCanvas := preload("res://addons/tactics_tools/map_canvas.gd")
const BATTLE_SCENE := "res://scenes/battle.tscn"
const PLAYTEST_FILE := "res://.godot/tactics_playtest.cfg"
const MAX_UNDO := 60

enum Tool { RAISE, SET_HEIGHT, TERRAIN, PLAYER_SPAWN, ENEMY, ERASE }
const TOOL_NAMES: PackedStringArray = ["Raise/Lower", "Set height", "Terrain", "Player spawn", "Enemy", "Erase"]
const TOOL_HINTS: PackedStringArray = [
	"Left click raises, right click lowers. Drag to paint.",
	"Left click sets the Height value. Right click picks a cell's height.",
	"Left click paints the selected terrain. Right click picks a cell's terrain.",
	"Left click places the next party member. Right click removes.",
	"Left click places the selected enemy. Right click removes.",
	"Click removes any spawn on the cell.",
]

var db: GameData
var map: BattleMap
var path := ""
var dirty := false
var _undo: Array[Dictionary] = []
var _preview_dirty := true
var _preview_fit := true
var _preview_box: Control
var _status_hover := ""

var _map_select := OptionButton.new()
var _save_as_name := LineEdit.new()
var _name_edit := LineEdit.new()
var _area_edit := LineEdit.new()
var _size := OptionButton.new()
var _width := SpinBox.new()
var _depth := SpinBox.new()
var _tool := OptionButton.new()
var _terrain := OptionButton.new()
var _height := SpinBox.new()
var _enemy := OptionButton.new()
var _canvas: Control
var _status := Label.new()
var _confirm := ConfirmationDialog.new()
var _pending: Callable

var _preview_tiles := Node3D.new()
var _preview_pivot := Node3D.new()
var _preview_cam := Camera3D.new()


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	db = GameData.load_all()
	_build_ui()
	_refresh_lists()
	var maps := GameData.list_maps()
	if maps.is_empty():
		_set_map(BattleMap.create(10, 8), "")
	else:
		_set_map(BattleMap.load_file(maps[0]), maps[0])


func _process(_delta: float) -> void:
	if _preview_dirty and is_visible_in_tree():
		_preview_dirty = false
		_rebuild_preview()
	if _preview_fit and is_visible_in_tree() and map != null:
		_preview_fit = false
		_fit_preview()


# --- UI ----------------------------------------------------------------------

func _build_ui() -> void:
	var row1 := HFlowContainer.new()
	add_child(row1)
	_label(row1, "Map")
	_map_select.custom_minimum_size.x = 180
	_map_select.item_selected.connect(_on_map_selected)
	row1.add_child(_map_select)
	_button(row1, "New", func() -> void: _confirm_discard(func() -> void: _set_map(BattleMap.create(10, 8), "")))
	_button(row1, "Save", _save)
	_save_as_name.placeholder_text = "new_map_name"
	_save_as_name.custom_minimum_size.x = 140
	row1.add_child(_save_as_name)
	_button(row1, "Save As", _save_as)
	_button(row1, "Undo", _undo_last)
	_button(row1, "Validate", _show_validation)
	var play := _button(row1, "Playtest", _playtest)
	play.icon = _icon("Play")
	play.tooltip_text = "Save and run this map in the battle scene"

	var row2 := HFlowContainer.new()
	add_child(row2)
	_label(row2, "Name")
	_name_edit.custom_minimum_size.x = 160
	_name_edit.text_changed.connect(func(t: String) -> void:
		map.name = t
		_mark_dirty(false))
	row2.add_child(_name_edit)
	_label(row2, "Area")
	_area_edit.placeholder_text = "Area 1"
	_area_edit.custom_minimum_size.x = 90
	_area_edit.tooltip_text = "Group tag for reference. Not shown in battle."
	_area_edit.text_changed.connect(func(t: String) -> void:
		map.area = t
		_mark_dirty(false))
	row2.add_child(_area_edit)
	_label(row2, "Size")
	_size.add_item("Unclassed")
	for s in BattleMap.SIZES:
		_size.add_item(s.capitalize())
	_size.item_selected.connect(func(i: int) -> void:
		map.size = BattleMap.SIZES[i - 1] if i > 0 else ""
		_mark_dirty(false))
	row2.add_child(_size)
	_label(row2, "W")
	_spin(row2, _width, 1, BattleMap.MAX_SIZE)
	_label(row2, "D")
	_spin(row2, _depth, 1, BattleMap.MAX_SIZE)
	_button(row2, "Resize", _resize)
	row2.add_child(VSeparator.new())
	_label(row2, "Tool")
	for t in TOOL_NAMES:
		_tool.add_item(t)
	_tool.item_selected.connect(func(i: int) -> void:
		_status_hover = TOOL_HINTS[i]
		_update_status())
	row2.add_child(_tool)
	_label(row2, "Terrain")
	row2.add_child(_terrain)
	_label(row2, "Height")
	_spin(row2, _height, 0, BattleMap.MAX_HEIGHT)
	_label(row2, "Enemy")
	row2.add_child(_enemy)

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	_canvas = MapCanvas.new()
	_canvas.paint.connect(_on_paint)
	_canvas.hovered.connect(_on_hover)
	_canvas.undo_requested.connect(_undo_last)
	split.add_child(_canvas)
	split.add_child(_build_preview())

	_status.clip_text = true
	_status_hover = TOOL_HINTS[0]
	add_child(_status)
	_confirm.dialog_text = "Discard unsaved changes to this map?"
	_confirm.confirmed.connect(func() -> void: _pending.call())
	add_child(_confirm)


func _build_preview() -> Control:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	container.custom_minimum_size = Vector2(240, 200)
	container.tooltip_text = "3D preview: drag to orbit, wheel to zoom"
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	container.add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	world.add_child(_preview_tiles)
	MapBuilder.add_lighting(world)
	_preview_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_preview_cam.position = Vector3(0, 0, 40)
	_preview_cam.far = 200.0
	_preview_pivot.rotation_degrees = Vector3(-30, 45, 0)
	_preview_pivot.add_child(_preview_cam)
	world.add_child(_preview_pivot)
	container.gui_input.connect(_on_preview_input)
	container.resized.connect(func() -> void: _preview_fit = true)
	_preview_box = container
	return container


func _label(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	parent.add_child(l)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _spin(parent: Control, spin: SpinBox, lo: int, hi: int) -> void:
	spin.min_value = lo
	spin.max_value = hi
	spin.step = 1
	parent.add_child(spin)


func _icon(icon_name: String) -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(icon_name, "EditorIcons") if Engine.is_editor_hint() else null


func _refresh_lists() -> void:
	_map_select.clear()
	for p in GameData.list_maps():
		_map_select.add_item(p.get_file().get_basename())
		_map_select.set_item_metadata(_map_select.item_count - 1, p)
	var keep_terrain: Variant = _terrain.get_selected_metadata() if _terrain.selected >= 0 else "g"
	_terrain.clear()
	for code in db.table("terrain"):
		_terrain.add_item("%s  %s" % [code, db.table("terrain")[code].get("name", "")])
		_terrain.set_item_metadata(_terrain.item_count - 1, code)
		if code == keep_terrain:
			_terrain.select(_terrain.item_count - 1)
	_terrain.add_item(".  No tile")
	_terrain.set_item_metadata(_terrain.item_count - 1, BattleMap.VOID)
	if keep_terrain == BattleMap.VOID:
		_terrain.select(_terrain.item_count - 1)
	var keep_enemy: Variant = _enemy.get_selected_metadata() if _enemy.selected >= 0 else ""
	_enemy.clear()
	for id in db.table("units"):
		if db.table("units")[id].get("team") == "enemy":
			_enemy.add_item(str(db.table("units")[id].get("name", id)))
			_enemy.set_item_metadata(_enemy.item_count - 1, id)
			if id == keep_enemy:
				_enemy.select(_enemy.item_count - 1)
	_select_current_in_list()


func _select_current_in_list() -> void:
	for i in _map_select.item_count:
		if _map_select.get_item_metadata(i) == path:
			_map_select.select(i)
			return
	_map_select.select(-1)


## Called when game data is saved in the Data tab.
func reload_data() -> void:
	db = GameData.load_all()
	_refresh_lists()
	_canvas.terrain_db = db.table("terrain")
	_canvas.queue_redraw()
	_preview_dirty = true


# --- map state -------------------------------------------------------------

func _set_map(m: BattleMap, p: String) -> void:
	if m == null:
		_status.text = "Could not load %s (see Output panel)" % p
		return
	map = m
	path = p
	dirty = false
	_undo.clear()
	_name_edit.text = map.name
	_area_edit.text = map.area
	_size.select(BattleMap.SIZES.find(map.size) + 1)
	_width.value = map.width
	_depth.value = map.depth
	_canvas.map = map
	_canvas.terrain_db = db.table("terrain")
	_canvas.queue_redraw()
	_select_current_in_list()
	_preview_dirty = true
	_preview_fit = true
	_update_status()


func _mark_dirty(redraw: bool = true) -> void:
	dirty = true
	if redraw:
		_canvas.queue_redraw()
		_preview_dirty = true
	_update_status()


func _push_undo() -> void:
	_undo.append(map.to_dict())
	if _undo.size() > MAX_UNDO:
		_undo.pop_front()


func _undo_last() -> void:
	if _undo.is_empty():
		return
	var restored := BattleMap.from_dict(_undo.pop_back())
	if map.width != restored.width or map.depth != restored.depth:
		_preview_fit = true
	map.width = restored.width
	map.depth = restored.depth
	map.heights = restored.heights
	map.terrain = restored.terrain
	map.player_spawns = restored.player_spawns
	map.enemies = restored.enemies
	_width.value = map.width
	_depth.value = map.depth
	_mark_dirty()


func _confirm_discard(action: Callable) -> void:
	if not dirty:
		action.call()
		return
	_pending = action
	_confirm.popup_centered()


## Use the same list and unsaved-change check as the map picker.
func open_map(stem: String) -> bool:
	for i in _map_select.item_count:
		if _map_select.get_item_text(i) == stem:
			_on_map_selected(i)
			return true
	return false


func _on_map_selected(index: int) -> void:
	var p: String = _map_select.get_item_metadata(index)
	if p == path:
		return
	_select_current_in_list()
	_confirm_discard(func() -> void: _set_map(BattleMap.load_file(p), p))


func _on_paint(c: Vector2i, button: int, is_drag: bool) -> void:
	if not map.in_bounds(c) and _tool.selected != Tool.TERRAIN:
		return
	if not is_drag:
		_push_undo()
	var left := button == MOUSE_BUTTON_LEFT
	match _tool.selected:
		Tool.RAISE:
			map.set_height(c, map.height_at(c) + (1 if left else -1))
		Tool.SET_HEIGHT:
			if left:
				map.set_height(c, int(_height.value))
			else:
				_height.value = map.height_at(c)
		Tool.TERRAIN:
			if left and _terrain.selected >= 0:
				map.set_terrain(c, str(_terrain.get_selected_metadata()))
				if not map.in_bounds(c):
					_remove_spawns(c)
			elif not left:
				for i in _terrain.item_count:
					if _terrain.get_item_metadata(i) == map.terrain_at(c):
						_terrain.select(i)
		Tool.PLAYER_SPAWN:
			_remove_spawns(c)
			if left:
				map.player_spawns.append(c)
		Tool.ENEMY:
			_remove_spawns(c)
			if left and _enemy.selected >= 0:
				map.enemies.append({"unit": str(_enemy.get_selected_metadata()), "cell": c})
		Tool.ERASE:
			_remove_spawns(c)
	_mark_dirty()


func _remove_spawns(c: Vector2i) -> void:
	map.player_spawns.erase(c)
	var i := map.enemy_at(c)
	if i >= 0:
		map.enemies.remove_at(i)


func _on_hover(c: Vector2i) -> void:
	if not map.in_bounds(c):
		_status_hover = "No tile at %d,%d. Paint terrain to restore it." % [c.x, c.y]
		_update_status()
		return
	var t: Dictionary = db.get_record("terrain", map.terrain_at(c))
	_status_hover = "Cell %d,%d  height %d  %s" % [c.x, c.y, map.height_at(c), t.get("name", "unknown terrain")]
	var e := map.enemy_at(c)
	if e >= 0:
		_status_hover += "  enemy: %s" % map.enemies[e].unit
	_update_status()


func _update_status() -> void:
	var file := path.get_file() if path != "" else "unsaved new map"
	_status.text = "%s%s   |   %s" % [file, " *" if dirty else "", _status_hover]


func _resize() -> void:
	_push_undo()
	map.resize(int(_width.value), int(_depth.value), str(_terrain.get_selected_metadata()) if _terrain.selected >= 0 else "g")
	_preview_fit = true
	_mark_dirty()


# --- files -----------------------------------------------------------------

func _save() -> void:
	if path == "":
		_status.text = "New map: type a file name and press Save As."
		return
	var err := map.save_file(path)
	if err != OK:
		_status.text = "Save failed: %s" % error_string(err)
		return
	dirty = false
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	_update_status()
	_show_validation()


func _save_as() -> void:
	var file_name := _save_as_name.text.strip_edges().to_snake_case()
	if file_name == "" or not GameData.is_valid_id("maps", file_name):
		_status.text = "Use a file name like ruined_chapel (lowercase, digits, _)."
		return
	var new_path := GameData.MAP_DIR.path_join(file_name + ".json")
	if FileAccess.file_exists(new_path) and new_path != path:
		_status.text = "%s already exists. Pick another name." % new_path
		return
	path = new_path
	_save()
	_refresh_lists()


func _show_validation() -> void:
	var errors := map.validate(db)
	if errors.is_empty():
		_status.text = "%s: no problems." % (path.get_file() if path != "" else "map")
	else:
		_status.text = "Problems: " + "; ".join(errors)


func _playtest() -> void:
	if path == "":
		_status.text = "Save the map before playtesting."
		return
	if dirty:
		_save()
	var cfg := ConfigFile.new()
	cfg.set_value("playtest", "map", path)
	cfg.save(PLAYTEST_FILE)
	EditorInterface.play_custom_scene(BATTLE_SCENE)


# --- 3D preview ------------------------------------------------------------

func _rebuild_preview() -> void:
	MapBuilder.clear(_preview_tiles)
	if map == null:
		return
	MapBuilder.build(_preview_tiles, map, db.table("terrain"))
	for c in map.player_spawns:
		_preview_marker(c, Color(0.3, 0.55, 1.0))
	for e in map.enemies:
		_preview_marker(e.cell, Color(0.95, 0.3, 0.25))
	_preview_pivot.position = MapBuilder.center(map) + Vector3.UP * MapBuilder.STEP


## Zoom so the whole map fits the preview at the default isometric angle.
func _fit_preview() -> void:
	var diag := (map.width + map.depth) * 0.7071
	var tallest := 0
	for h in map.heights:
		tallest = maxi(tallest, h)
	var needed_h := diag * 0.5 + MapBuilder.top_y(tallest) * 0.87
	var aspect := maxf(0.2, _preview_box.size.x / maxf(1.0, _preview_box.size.y))
	_preview_cam.size = maxf(needed_h, diag / aspect) * 1.1


func _preview_marker(c: Vector2i, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.25
	capsule.height = 0.9
	mi.mesh = capsule
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	mi.position = MapBuilder.cell_to_world(map, c) + Vector3.UP * 0.45
	_preview_tiles.add_child(mi)


func _on_preview_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_MIDDLE):
		_preview_pivot.rotation_degrees.y -= event.relative.x * 0.4
		_preview_pivot.rotation_degrees.x = clampf(_preview_pivot.rotation_degrees.x - event.relative.y * 0.3, -85.0, -10.0)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_preview_cam.size = maxf(3.0, _preview_cam.size * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_preview_cam.size = minf(80.0, _preview_cam.size * 1.1)
