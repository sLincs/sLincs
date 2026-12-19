extends TestCase
## Battle models face the grid and wear the unit's current equipment.

const Battle := preload("res://src/battle/battle.gd")
const Model := preload("res://src/battle/models/battle_model.gd")


class Defaults extends GameSettings:
	func read(_path: String = PATH) -> bool:
		return false


func test_model_faces_the_grid_through_camera_turns_and_gear_changes() -> void:
	var battle := Battle.new()
	battle.settings = Defaults.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(battle)
	battle.settings.options.camera = "Instant"
	var unit := battle.state.find_unit("lincs")
	var facing := unit.facing
	var node: Node3D = battle.unit_nodes[unit.id]
	var model := node.get_node("Body") as Model
	for i in 4:
		battle._rotate_camera(1)
		battle._process(0.0)
		check(model.global_basis.z.is_equal_approx(Vector3(facing.x, 0, facing.y)))
		check_eq(model.global_position, MapBuilder.cell_to_world(battle.map, unit.cell))
		check_eq(unit.facing, facing)
	var blade := model.get_node("Rig/Torso/Weapon") as MeshInstance3D
	var rest := blade.transform
	model.strike = 1.0
	model.pose(0.0)
	check(blade.position.z > rest.origin.z, "sword moves forward for a strike")
	model.strike = 0.0
	model.pose(0.0)
	check(blade.transform.is_equal_approx(rest))
	unit.equipment.remove_at(unit.equipment.find("grandfathers_sword"))
	battle._refresh_unit(unit)
	check(not model.has_node("Rig/Torso/Weapon"), "the stolen sword should disappear")
	battle._set_immersion(unit, 1.0)
	check(is_equal_approx(model.position.y + model.height, 0.32))
	check(node.get_node("Label").position.y > 0.32)
	unit.knock_out()
	battle._refresh_unit(unit)
	var rig := model.get_node("Rig") as Node3D
	check(rig.basis.y.normalized().is_equal_approx(Vector3.FORWARD))
	unit.revive(1)
	battle._refresh_unit(unit)
	check(rig.basis.y.normalized().is_equal_approx(Vector3.UP))
	check_eq(model.position.y, 0.0)
	battle.free()


func test_hp_moves_below_the_ring_only_when_that_space_is_clear() -> void:
	var battle := Battle.new()
	battle.settings = Defaults.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(battle)
	battle.cam_pivot.rotation.y = 0.0
	for node: Node3D in battle.unit_nodes.values():
		node.visible = false
	var center: Node3D = battle.unit_nodes.lincs
	var rear: Node3D = battle.unit_nodes.imani
	var front: Node3D = battle.unit_nodes.pip
	var hp := center.get_node("Label") as Label3D
	center.visible = true
	rear.position = center.position + Vector3.FORWARD
	rear.visible = true
	battle._place_labels()
	check(hp.offset.y < 0)
	front.position = center.position + Vector3.BACK
	front.visible = true
	battle._place_labels()
	check_eq(hp.offset.y, 0.0)
	battle.free()


func test_every_unit_has_articulated_geometry() -> void:
	var db := GameData.load_all()
	var art := CharacterArt.load_manifest()
	var cache := {}
	for id: String in db.table("units"):
		var unit := BattleUnit.from_data(db, id)
		var model := Model.new()
		model.dress(db, art, unit, cache)
		var head := model.get_node("Rig/Torso/Head") as MeshInstance3D
		check(head.mesh.get_surface_count() == 1, id)
		model.walking = true
		model.pose(0.08)
		var left := model.get_node("Rig/ThighL") as MeshInstance3D
		var right := model.get_node("Rig/ThighR") as MeshInstance3D
		check(left.rotation.x > 0 and right.rotation.x < 0, id)
		model.walking = false
		model.strike = 1.0
		model.pose(0.0)
		check(model.get_node("Rig/Torso").rotation.x > 0, id)
		model.free()


func test_identical_outfits_share_meshes_and_pose_independently() -> void:
	var db := GameData.load_all()
	var art := CharacterArt.load_manifest()
	var cache := {}
	var a := Model.new()
	var b := Model.new()
	a.dress(db, art, BattleUnit.from_data(db, "goblin", "goblin_1"), cache)
	b.dress(db, art, BattleUnit.from_data(db, "goblin", "goblin_2"), cache)
	var leg_a := a.get_node("Rig/ThighR") as MeshInstance3D
	var leg_b := b.get_node("Rig/ThighR") as MeshInstance3D
	check_eq(leg_a.mesh, leg_b.mesh)
	a.walking = true
	a.pose(0.08)
	check(leg_a.rotation != leg_b.rotation)
	a.free()
	b.free()


func test_only_a_pine_hiding_a_unit_uses_the_dithered_material() -> void:
	var battle := Battle.new()
	battle.settings = Defaults.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(battle)
	for node: Node3D in battle.unit_nodes.values():
		node.visible = false
	battle._process(0.0)
	var trees := battle.tiles_root.find_children("Tree_*", "MeshInstance3D", false, false)
	check(trees.all(func(t: MeshInstance3D) -> bool: return t.material_override == null), "pines start opaque")
	var tree: MeshInstance3D = trees[0]
	var away := -battle.camera.global_basis.z.slide(Vector3.UP).normalized()
	var unit: Node3D = battle.unit_nodes.values()[0]
	unit.visible = true
	unit.global_position = tree.global_position + away * 1.5
	battle._process(0.0)
	check(tree.material_override != null, "the pine in front of the unit fades")
	check(float(tree.get_instance_shader_parameter("clearance")) < 2.0)
	unit.global_position = tree.global_position - away * 3.0
	battle._process(0.0)
	check(tree.material_override == null, "opaque again once the unit is in front")
	battle.free()
