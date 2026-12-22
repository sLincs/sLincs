extends TestCase
## Battle models face the grid and wear the unit's current equipment.

const Battle := preload("res://src/battle/battle.gd")
const Model := preload("res://src/battle/models/battle_model.gd")


class Defaults extends GameSettings:
	func read(_path: String = PATH) -> bool:
		return false


func test_dialog_portrait_uses_the_speakers_outfit_and_its_own_pose() -> void:
	var battle := Battle.new()
	battle.settings = Defaults.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(battle)
	var hud := battle.hud
	var face := hud._dialog_face
	check(not face.is_processing(), "no portrait until someone speaks")
	var hero := battle.state.find_unit("lincs")
	var field := battle.unit_nodes[hero.id].get_node("Body/Rig/Torso/Head") as MeshInstance3D
	var pose := field.transform
	hero.equipment = PackedStringArray(battle.db.get_record("equipment_sets", "lincs_glory").pieces)
	battle._play_command({"say": "lincs", "text": "Steady!", "mood": "worry"}, {})
	check(face.visible and face._view.transparent_bg and face._view.own_world_3d)
	check(not hud._dialog_badge.visible)
	check_eq(face._head.mesh, field.mesh, "the helm leaves Lincs's hair visible")
	var worn := Model.outfit(battle.db, battle.art, hero, battle._model_meshes)
	check_eq(face._bust.get_node("ArmL").mesh, worn.ArmL.mesh, "current armor")
	check_eq(face._mood, "worry")
	check(face._enamel.get_shader_parameter("brow_tilt") > 0.5, "worried brows")
	check_eq(hud._dialog_text.visible_ratio, 1.0, "instant text")
	var rest := face._head.transform
	hud._reveal.custom_step(0.12)
	face._process(0.12)
	check(face._head.transform != rest and face._gesture != Vector3.ZERO, "instant text still animates")
	check_eq(field.transform, pose)
	check(field.material_override != face._head.material_override)
	hud._reveal.custom_step(1.0)
	face._process(1.0)
	check(face._gesture.length() < 0.001, "returns to idle at the end of the line")
	hud.advance_dialog()
	check(not face.is_processing() and face._head == null)
	var foe := battle.state.find_unit("goblin")
	battle._play_command({"say": "$enemy", "text": "Mine!", "mood": "joy"}, {"enemy": foe})
	check_eq(face._head.mesh, battle.unit_nodes[foe.id].get_node("Body/Rig/Torso/Head").mesh)
	check(face._enamel.get_shader_parameter("smile") > 0.5, "joyful eyes")
	check_eq(face._enamel.get_shader_parameter("brow_tilt"), 0.0, "a new mood leaves the last face behind")
	hud.advance_dialog()
	battle._play_command({"say": "enemy_wizard", "text": "Stay there."}, {})
	check(face.visible and face._head != null, "off-field speaker without a 2D atlas")
	hud.advance_dialog()
	for who: String in ["tip", "narrator"]:
		battle._play_command({"say": who, "text": "Keep moving."}, {})
		check(hud._dialog_badge.visible and not face.visible)
		check_eq(face._view.render_target_update_mode, SubViewport.UPDATE_DISABLED)
		hud.advance_dialog()
	battle.free()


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
		# Appendages for rigs that don't walk on two or four legs.
		var joint: String = {
			"big_parrot": "Torso/WingL", "bat": "Torso/WingL", "rock_crab": "LegL0",
			"ghost": "Torso/ArmR", "fire_bomb": "Torso/FinR", "water_bomb": "Torso/FinR",
			"water_creature": "Coil", "earthworm": "Coil",
		}.get(unit.job, "ThighL")
		model.walking = true
		model.pose(0.08)
		var moving := model.get_node("Rig/" + joint) as MeshInstance3D
		var contact := moving.rotation
		if joint == "ThighL":
			var right := model.get_node("Rig/ThighR") as MeshInstance3D
			check(contact.x > 0 and right.rotation.x < 0, id)
		model.walking = false
		model.pose(0.0)
		check(not contact.is_equal_approx(moving.rotation), id + " moves " + joint)
		var rest := {}
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			rest[part] = part.transform
		model.strike = 1.0
		model.pose(0.0)
		check(model.get_node("Rig/Torso").rotation.x > 0, id)
		model.strike = 0.0
		unit.knock_out()
		model.dress(db, art, unit, cache)
		var rig := model.get_node("Rig") as Node3D
		check(rig.basis.y.normalized().dot(Vector3.UP) < 0.1, id + " falls")
		unit.revive(1)
		model.dress(db, art, unit, cache)
		check(rig.basis.y.normalized().is_equal_approx(Vector3.UP), id + " stands again")
		for part: MeshInstance3D in rest:
			check(part.transform.is_equal_approx(rest[part]), "%s restores %s" % [id, part.name])
		model.free()


func test_chapter_one_enemies_are_available_for_the_editor_and_preview() -> void:
	var db := GameData.load_all()
	var designs := Model.chapter_one_enemies()
	check_eq(designs.size(), 25)
	for id: String in designs:
		var unit := BattleUnit.from_data(db, id)
		check_eq(unit.team, "enemy", id)
		check_eq(unit.job, id.trim_prefix("enemy_"), id)
		check_eq(Jobs.is_assignable(db, unit.job), id.begins_with("enemy_"), id)
		check_eq(unit.is_undead(), id in ["skeletal_remains", "ghost", "zombie", "vampire"], id)


func test_job_uniforms_follow_team_gender_and_job_without_gear() -> void:
	var db := GameData.load_all()
	var art := CharacterArt.load_manifest()
	var cache := {}
	var ids := Model.uniform_ids()
	check_eq(ids.size(), 9)
	for id: String in ids:
		var u := BattleUnit.from_data(db, id)
		u.equipment.clear()
		for team: String in ["enemy", "player"]:
			u.team = team
			u.gender = "male"
			var man := Model.outfit(db, art, u, cache)
			u.gender = "female"
			var woman := Model.outfit(db, art, u, cache)
			check(man.has("Insignia") and not man.has("Weapon") and not man.has("Shield"), id)
			check_eq(man.keys(), woman.keys(), "same joints for both variants")
			check(man.Head.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] != woman.Head.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX], id + " has distinct sculpts")
			u.team = "player" if team == "enemy" else "enemy"
			var rival := Model.outfit(db, art, u, cache)
			for part: String in ["Head", "Insignia"]:
				check(woman[part].mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] != rival[part].mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR], id + " team colors on " + part)
	var party := Party.create(db, ["imani"])
	var imani := party.member("imani")
	var squire := Model.outfit(db, art, party.battle_unit(db, imani), cache)
	var wizard := party.battle_unit(db, party.preview_job(db, imani, "wizard"))
	check_eq(wizard.gender, "female")
	var dressed := Model.outfit(db, art, wizard, cache)
	check(dressed.has("Insignia") and dressed.Head.mesh != squire.Head.mesh, "a new hat in the same cache")


func test_armor_rarity_changes_the_silhouette_and_removal_restores_it() -> void:
	var db := GameData.load_all()
	var art := CharacterArt.load_manifest()
	var cache := {}
	var unit := BattleUnit.from_data(db, "lincs")
	unit.equipment.clear()
	var base := Model.outfit(db, art, unit, cache)
	unit.equipment.append("dawnsworn_plate")
	var epic := Model.outfit(db, art, unit, cache)
	unit.equipment[0] = "glory_armor"
	var legend := Model.outfit(db, art, unit, cache)
	check(epic.ArmL.mesh.get_aabb().size.x > base.ArmL.mesh.get_aabb().size.x)
	check(legend.ArmL.mesh.get_aabb().size.x > epic.ArmL.mesh.get_aabb().size.x)
	check(legend.Head.mesh == base.Head.mesh and epic.Head.mesh == base.Head.mesh)
	unit.equipment.clear()
	check_eq(Model.outfit(db, art, unit, cache).ArmL.mesh, base.ArmL.mesh)


func test_lincs_keeps_one_uncovered_head_with_every_job_and_equipped_helm() -> void:
	var db := GameData.load_all()
	var art := CharacterArt.load_manifest()
	var cache := {}
	var hero := BattleUnit.from_data(db, "lincs")
	hero.job = "monk"
	hero.equipment.clear()
	var bare := Model.outfit(db, art, hero, cache)
	for job: String in db.table("jobs"):
		if not Jobs.is_assignable(db, job):
			continue
		hero.job = job
		hero.equipment = PackedStringArray(["leather_cap"])
		var dressed := Model.outfit(db, art, hero, cache)
		check_eq(dressed.Head.mesh, bare.Head.mesh, job)
		if job == "knight":
			check(dressed.Mantle.mesh.get_aabb().size.y > bare.Mantle.mesh.get_aabb().size.y, "cape plus scarf")
	hero.job = "squire"
	hero.equipment = PackedStringArray(db.get_record("equipment_sets", "lincs_glory").pieces)
	hero.refresh_stats(db)
	var defense := hero.def
	var glory := Model.outfit(db, art, hero, cache)
	check_eq(glory.Head.mesh, bare.Head.mesh)
	check_eq(Party.completed_set(db, hero.job, hero.equipment), "lincs_glory")
	check(glory.ArmL.mesh.get_aabb().size.x > bare.ArmL.mesh.get_aabb().size.x, "armor still visible")
	hero.equipment.remove_at(hero.equipment.find("glory_helm"))
	hero.refresh_stats(db)
	check_eq(defense - hero.def, db.get_record("items", "glory_helm").def)
	var incomplete := Model.outfit(db, art, hero, cache)
	check_eq(incomplete.Head.mesh, glory.Head.mesh)
	check_eq(incomplete.ArmL.mesh, glory.ArmL.mesh, "the gilded armor stays on")
	check(incomplete.Mantle.mesh != glory.Mantle.mesh, "the set train needs all eight pieces")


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


func test_sculpted_equipment_recipes_reference_real_pieces() -> void:
	var db := GameData.load_all()
	var pieces: Dictionary = Model.Outfit.FigureMesh.kits.gear.pieces
	var recipes: Dictionary = Model.Outfit.EQUIPMENT.data
	for id: String in recipes:
		var item := db.get_record("items", id)
		check(item.get("slot") in Party.GEAR_SLOTS, id)
		for key: String in recipes[id]:
			var value: String = recipes[id][key]
			if key in ["metal", "trim", "jewel"]:
				check(value.is_valid_html_color(), id + " dye " + value)
			else:
				check(pieces.has(value), id + " piece " + value)
	for kind: String in GameData.WEAPON_CLASSES + GameData.OFF_HAND_CLASSES:
		check(pieces.has(kind), "default shape for " + kind)
	var kits: Dictionary = Model.Outfit.FigureMesh.kits
	for job: String in db.table("jobs"):
		check(job in kits or job == "beast", job)
	for job: String in Model.Outfit.ALLIES:
		check(kits.has(job + "~f"), job + " has its own cut for women")


func test_each_equipment_slot_changes_its_own_geometry() -> void:
	var db := GameData.load_all()
	var art := CharacterArt.load_manifest()
	var cache := {}
	var u := BattleUnit.from_data(db, "imani")
	u.equipment.clear()
	var base := Model.outfit(db, art, u, cache)
	var changes := {
		"iron_blade": "Weapon", "bronze_square_shield": "Shield", "bronze_helm": "Head",
		"iron_armor": "Torso", "iron_gauntlets": "HandL", "iron_greaves": "ThighR",
		"swift_boots": "ShinR", "ember_amulet": "Insignia", "gold_jade_ring": "HandR",
		"courier_belt": "Waist",
	}
	check_eq(changes.size(), Party.GEAR_SLOTS.size())
	for item: String in changes:
		u.equipment = PackedStringArray([item])
		var worn := Model.outfit(db, art, u, cache)
		var joint: String = changes[item]
		check(worn.has(joint) and (not base.has(joint) or worn[joint].mesh != base[joint].mesh), item)
		if joint != "Head":
			check_eq(worn.Head.mesh, base.Head.mesh, item + " preserves hair")
		if joint != "Torso":
			check_eq(worn.Torso.mesh, base.Torso.mesh, item + " preserves clothing")
	# Each of these pairs shares a joint. Neither piece replaces the other, so the first adds
	# the same geometry with or without the second.
	for pair: Array in [["iron_greaves", "swift_boots", "ShinR"], ["iron_gauntlets", "gold_jade_ring", "HandR"]]:
		var size := func(items: Array) -> int:
			u.equipment = PackedStringArray(items)
			return Model.outfit(db, art, u, cache)[pair[2]].mesh.surface_get_array_len(0)
		check_eq(size.call(pair) - size.call([pair[1]]), size.call([pair[0]]) - size.call([]), pair[1])


func test_sculpted_pieces_stay_immutable_between_previews_and_battles() -> void:
	var db := GameData.load_all()
	var art := CharacterArt.load_manifest()
	var hero := BattleUnit.from_data(db, "lincs")
	hero.equipment = PackedStringArray(db.get_record("equipment_sets", "lincs_glory").pieces)
	var cache := {}
	var before := Model.outfit(db, art, hero, cache, true)
	var field := Model.outfit(db, art, hero, cache)
	check(before.Head.mesh != field.Head.mesh, "the wardrobe can show Lincs's equipped helmet")
	check_eq(before.Torso.mesh, field.Torso.mesh)
	var other := BattleUnit.from_data(db, "imani")
	other.equipment = hero.equipment.duplicate()
	other.job = "knight"
	Model.outfit(db, art, other, cache)
	var after := Model.outfit(db, art, hero, {}, true)
	for joint: String in ["Head", "ArmR", "ArmL", "Torso", "HandR", "ShinL"]:
		var a: Array = before[joint].mesh.surface_get_arrays(0)
		var b: Array = after[joint].mesh.surface_get_arrays(0)
		check_eq(a[Mesh.ARRAY_INDEX] == b[Mesh.ARRAY_INDEX], true, joint + " triangle offsets")
		check_eq(a[Mesh.ARRAY_COLOR] == b[Mesh.ARRAY_COLOR], true, joint + " dyes")


func test_sculpted_weapons_follow_the_hand_slots() -> void:
	var db := GameData.load_all()
	var art := CharacterArt.load_manifest()
	var cache := {}
	var u := BattleUnit.from_data(db, "hedge_mage")
	var mage := Model.outfit(db, art, u, cache)
	check_eq(mage.Weapon.parent, "HandR")
	check_eq(mage.Shield.parent, "HandL")
	u = BattleUnit.from_data(db, "enemy_chemist")
	var pistol := Model.outfit(db, art, u, cache)
	u.equipment = PackedStringArray(["longbarrel_rifle"])
	var rifle := Model.outfit(db, art, u, cache)
	check(not pistol.has("Shield") and not rifle.has("Shield"))
	check(rifle.Weapon.mesh.get_aabb().size.y > pistol.Weapon.mesh.get_aabb().size.y)
	u = BattleUnit.from_data(db, "pip")
	u.job = "ninja"
	u.equipment = PackedStringArray(["iron_dagger", "steel_dagger"])
	var dual := Model.outfit(db, art, u, cache)
	check_eq(dual.Weapon.parent, "HandR")
	check_eq(dual.Shield.parent, "HandL")
	check(dual.Shield.mesh != dual.Weapon.mesh)
