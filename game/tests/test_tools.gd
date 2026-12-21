extends TestCase
## Smoke tests for the editor tools (they also run outside the editor).

const DataEditor := preload("res://addons/tactics_tools/data_editor.gd")
const MapEditor := preload("res://addons/tactics_tools/map_editor.gd")
const BalancePanel := preload("res://addons/tactics_tools/balance_panel.gd")


func _mount(node: Control) -> Control:
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	return node


func _field(form: GridContainer, field_name: String) -> Control:
	for i in range(0, form.get_child_count(), 2):
		if (form.get_child(i) as Label).text == field_name:
			return form.get_child(i + 1)
	return null


func test_data_editor_unit_form() -> void:
	var ed: Control = _mount(DataEditor.new())
	ed._select_table("units")
	check_eq(ed._list.item_count, ed.db.table("units").size(), "every unit listed")
	check(_field(ed._form, "job") is OptionButton, "job is a dropdown of jobs")
	check(_field(ed._form, "team") is OptionButton, "team is a dropdown of teams")
	check(_field(ed._form, "level") is SpinBox, "level is a number")
	check(_field(ed._form, "equipment") is HBoxContainer, "equipment is an id list")
	ed._id_edit.text = "Test Recruit"
	ed._add_record()
	check(ed.db.table("units").has("test_recruit"), "add uses snake_case id")
	check(ed._dirty_tables.has("units"), "adding marks the table unsaved")
	ed.free()


func test_chemist_job_level_and_restoration_round_trip_through_the_editor() -> void:
	var ed: Control = _mount(DataEditor.new())
	ed._select_table("units")
	ed._select_record("practice_chemist")
	(_field(ed._form, "job_level") as SpinBox).value = 5
	var gender := _field(ed._form, "gender") as OptionButton
	check_eq(gender.get_item_text(gender.selected), "female")
	gender.item_selected.emit(GameData.ENUMS.units.gender.find("male"))
	ed._select_table("items")
	ed._select_record("rejuvenation_potion")
	(_field(ed._form, "restore_hp") as SpinBox).value = 12
	(_field(ed._form, "restore_mp") as SpinBox).value = 8
	check(ed.db.validate().is_empty())
	var dir := "user://test-chemist-%d" % OS.get_process_id()
	check_eq(DirAccess.make_dir_absolute(dir), OK)
	for table in ["units", "items"]:
		check(ed._dirty_tables.has(table))
		check_eq(ed.db.save_table(table, dir), OK)
		var path := dir.path_join(table + ".json")
		var saved: Dictionary = JsonUtil.load_file(path)
		if table == "units":
			check_eq(saved.practice_chemist.job_level, 5)
			check_eq(saved.practice_chemist.gender, "male")
		else:
			check_eq(saved.rejuvenation_potion.restore_hp, 12)
			check_eq(saved.rejuvenation_potion.restore_mp, 8)
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)
	ed.free()


func test_terrain_prop_and_lighting() -> void:
	var ed: Control = _mount(DataEditor.new())
	ed._select_table("terrain")
	ed._select_record("t")
	var prop := _field(ed._form, "prop") as OptionButton
	check_eq(prop.get_item_text(prop.selected), "tree")
	var terrain: Dictionary = ed.db.table("terrain")
	var world := Node3D.new()
	MapBuilder.build(world, make_map(["00"], ["tg"]), terrain)
	MapBuilder.add_lighting(world)
	check(world.has_node("Tree_0_0") and not world.has_node("Tree_1_0"))
	check(world.get_node("Sun").shadow_enabled)
	check(not world.get_node("Environment").environment.ssao_enabled)
	world.free()
	prop.item_selected.emit(0)
	check_eq(terrain.t.prop, "", "clear the prop")
	check(ed._dirty_tables.has("terrain"))
	terrain.t.prop = "unknown"
	check(not ed.db.validate().is_empty(), "reject an unknown prop")
	ed.free()


func test_map_editor_paint_and_undo() -> void:
	var ed: Control = _mount(MapEditor.new())
	var c := Vector2i(0, 0)
	var before: int = ed.map.height_at(c)
	ed._tool.select(MapEditor.Tool.RAISE)
	ed._on_paint(c, MOUSE_BUTTON_LEFT, false)
	check_eq(ed.map.height_at(c), before + 1, "left click raises")
	check(ed.dirty, "edit marks the map unsaved")
	ed._undo_last()
	check_eq(ed.map.height_at(c), before, "undo restores height")
	var enemies: int = ed.map.enemies.size()
	ed._tool.select(MapEditor.Tool.ENEMY)
	ed._on_paint(Vector2i(3, 3), MOUSE_BUTTON_LEFT, false)
	check_eq(ed.map.enemies.size(), enemies + 1, "enemy placed")
	ed._on_paint(Vector2i(3, 3), MOUSE_BUTTON_RIGHT, false)
	check_eq(ed.map.enemies.size(), enemies, "right click removes it")
	ed.free()


func test_balance_lab_table() -> void:
	var lab: Control = _mount(BalancePanel.new())
	check_eq(lab._grid.get_child_count(), 4 * 8, "header row + 7 height rows, 4 columns")
	lab.free()


func test_balance_lab_shows_healing_as_damage_against_undead() -> void:
	var lab: Control = _mount(BalancePanel.new())
	lab._select_id(lab._attacker, "wren", 0)
	lab._select_id(lab._defender, "goblin", 0)
	lab._fill_abilities()
	lab._select_id(lab._ability, "mend", 0)
	lab._recalc()
	check_eq(lab._grid.get_child(5).text, "heals 29")
	lab.db.get_record("jobs", "goblin").undead = true
	lab._recalc()
	check("harm" in lab._summary.text)
	check(lab._grid.get_child(5).text.begins_with("29") and "2 hits" in lab._grid.get_child(5).text)
	lab.free()


func test_editor_removes_and_restores_tiles_with_undo() -> void:
	var ed: Control = _mount(MapEditor.new())
	var c := Vector2i.ZERO
	var map := make_map(["30", "00"])
	map.player_spawns.append(c)
	ed._set_map(map, "")
	ed._tool.select(MapEditor.Tool.TERRAIN)
	ed._terrain.select(ed._terrain.item_count - 1)
	ed._on_paint(c, MOUSE_BUTTON_LEFT, false)
	check(not ed.map.in_bounds(c) and ed.map.player_spawns.is_empty())
	var restored := BattleMap.from_dict(ed.map.to_dict())
	restored.resize(3, 3)
	check(not restored.in_bounds(c), "the cut survives a save and resize")
	var world := Node3D.new()
	var faces := MapBuilder.build(world, restored, ed.db.table("terrain")).mesh.generate_triangle_mesh()
	check(not world.has_node("Base"))
	for cell in [Vector2i(0, 0), Vector2i(2, 2)]:
		var hit := faces.intersect_ray(Vector3(cell.x + 0.1, 9, cell.y + 0.2), Vector3.DOWN)
		check_eq(MapBuilder.cell_at(restored, hit), null if cell == c else cell, "no tile or picking in the cut")
	world.free()
	ed._tool.select(MapEditor.Tool.PLAYER_SPAWN)
	ed._on_paint(c, MOUSE_BUTTON_LEFT, false)
	check(ed.map.player_spawns.is_empty(), "no spawn in a hole")
	ed._undo_last()
	check(ed.map.in_bounds(c) and ed.map.player_spawns.has(c), "undo restores the tile and spawn")
	ed._tool.select(MapEditor.Tool.TERRAIN)
	ed._on_paint(c, MOUSE_BUTTON_LEFT, false)
	ed._terrain.select(0)
	ed._on_paint(c, MOUSE_BUTTON_LEFT, false)
	check(ed.map.in_bounds(c) and ed.map.height_at(c) == 3, "repaint to restore original height")
	ed.free()


func test_full_tiles_at_cut_edges() -> void:
	var map := make_map(["000", "201", "000"], [".g.", "gww", ".t."])
	var world := Node3D.new()
	var ground := MapBuilder.build(world, map, GameData.load_all().table("terrain"))
	var meshes := world.find_children("*", "MeshInstance3D", false, false)
	check(meshes.size() == 2 and ground in meshes and world.has_node("Tree_1_2"), "one terrain mesh beside the tree")
	check_eq(ground.get_aabb(), AABB(Vector3(-0.5, 0, -0.5), Vector3(3, 1.5, 3)))
	var faces := ground.mesh.generate_triangle_mesh()
	for c in map.cells():
		var top := MapBuilder.top_y(map.height_at(c))
		var hit := faces.intersect_ray(Vector3(c.x + 0.1, 9, c.y + 0.2), Vector3.DOWN)
		check(is_equal_approx(hit.position.y, top), "top of %s" % c)
		check_eq(MapBuilder.cell_at(map, hit), c, "picking matches the block")
		for dir in BattleMap.DIRS:
			var next := c + dir
			var bottom := MapBuilder.top_y(map.height_at(next)) if map.in_bounds(next) else 0.0
			if bottom >= top:
				continue
			# Look back at the wall from just past it: walls reach the ground at holes and edges.
			var out := Vector3(dir.x, 0, dir.y)
			var from := Vector3(c.x, bottom + 0.05, c.y) + out * 0.9 + out.cross(Vector3.UP) * 0.2
			check_eq(MapBuilder.cell_at(map, faces.intersect_ray(from, -out)), c, "wall of %s facing %s" % [c, dir])
	world.free()


func test_map_canvas_fits_whole_grid_in_small_pane() -> void:
	var ed: Control = _mount(MapEditor.new())
	var map := BattleMap.create(BattleMap.MAX_SIZE, BattleMap.MAX_SIZE)
	ed._set_map(map, "")
	ed._canvas.size = Vector2(240, 201)
	var last := Vector2i(map.width - 1, map.depth - 1)
	var end: Vector2 = ed._canvas._origin() + Vector2(map.width, map.depth) * ed._canvas._cell_size()
	check(end.x <= ed._canvas.size.x and end.y <= ed._canvas.size.y, "no clipped cells")
	check_eq(ed._canvas._cell_at(end - Vector2.ONE), last)
	ed.free()


func test_open_named_map_in_editor() -> void:
	var ed: Control = _mount(MapEditor.new())
	check(ed.open_map("forest_road"))
	check_eq(ed.path, "res://maps/forest_road.json")
	check_eq(ed._map_select.get_selected_metadata(), ed.path)
	check_eq(ed._canvas.map.name, "Forest Road")
	check(not ed.open_map("missing_map"))
	check_eq(ed.path, "res://maps/forest_road.json")
	ed.free()


func test_editor_keeps_map_area_and_size() -> void:
	var ed: Control = _mount(MapEditor.new())
	check(ed.open_map("shepherds_fold"))
	check_eq(ed._area_edit.text, "Area 1")
	check_eq(ed._size.get_item_text(ed._size.selected), "Small")
	ed._size.select(3)
	ed._size.item_selected.emit(3)
	check_eq(ed.map.size, "large")
	check(ed.dirty, "a new size class is an unsaved change")
	var saved := BattleMap.from_dict(ed.map.to_dict())
	check_eq([saved.area, saved.size], ["Area 1", "large"], "area and size survive a save")
	saved.size = "huge"
	check("unknown size" in ", ".join(saved.validate(ed.db)))
	ed.free()
