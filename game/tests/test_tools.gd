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
	check(not world.get_node("Sun").shadow_enabled)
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
	MapBuilder.build(world, restored, ed.db.table("terrain"), true)
	check(not world.has_node("Tile_0_0") and not world.has_node("Base"))
	check_eq(world.get_child_count(), 8, "no mesh or collider in the cut")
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
