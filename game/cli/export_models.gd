extends SceneTree
## Export the starting outfits as glTF with rigid joints and sampled motion.
## godot --headless --path game -s res://cli/export_models.gd -- [--enemies|--uniforms] [--bare] /absolute/output/directory

const Model := preload("res://src/battle/models/battle_model.gd")


func _initialize() -> void:
	_export.call_deferred()


func _export() -> void:
	var args := OS.get_cmdline_user_args()
	var enemies := args.has("--enemies")
	var uniforms := args.has("--uniforms")
	var bare := args.has("--bare")
	for flag in ["--enemies", "--uniforms", "--bare"]:
		if flag in args:
			args.remove_at(args.find(flag))
	if enemies and uniforms:
		printerr("Choose either --enemies or --uniforms")
		quit(1)
		return
	if args.size() != 1 or not args[0].is_absolute_path() or DirAccess.make_dir_recursive_absolute(args[0]) != OK:
		printerr("Provide an absolute output directory after --")
		quit(1)
		return
	var db := GameData.load_all()
	var art := CharacterArt.load_manifest()
	var units := {}
	if uniforms:
		for id: String in Model.uniform_ids():
			for team: String in ["player", "enemy"]:
				for gender: String in ["male", "female"]:
					var unit := BattleUnit.from_data(db, id)
					unit.team = team
					unit.gender = gender
					units["%s_%s_%s" % [team, unit.job, gender]] = unit
	else:
		var ids := Model.chapter_one_enemies() if enemies else db.table("units").keys()
		for id: String in ids:
			units[id] = BattleUnit.from_data(db, id)
	for id: String in units:
		var unit: BattleUnit = units[id]
		if bare:
			unit.equipment.clear()
		var model := Model.new()
		model.name = id
		root.add_child(model)
		model.dress(db, art, unit, {})
		_prepare(model)
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var result := doc.append_from_scene(model, state)
		if result == OK:
			result = doc.write_to_filesystem(state, args[0].path_join(id + ".glb"))
		model.free()
		if result != OK:
			printerr("Failed to export ", id, " (", error_string(result), ")")
			quit(1)
			return
	print("Exported %d models." % units.size())
	quit()


func _prepare(model: Model) -> void:
	# glTF expects linear vertex colors. Keep the original battle meshes untouched.
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	var joints := model.find_children("*", "MeshInstance3D", true, false)
	for joint: MeshInstance3D in joints:
		var arrays := joint.mesh.surface_get_arrays(0)
		arrays[Mesh.ARRAY_TEX_UV2] = null  # Eyelid and brow controls belong to the dialogue shader.
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in colors.size():
			colors[i] = Color(colors[i].srgb_to_linear(), 1.0)  # Alpha stores the surface finish in game.
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material)
		joint.material_override = null
		joint.mesh = mesh

	var player := AnimationPlayer.new()
	model.add_child(player)
	var library := AnimationLibrary.new()
	library.add_animation("Idle", _sample(model, joints, "Idle", TAU / 2.8, 56))
	library.add_animation("Walk", _sample(model, joints, "Walk", 0.32, 16))
	library.add_animation("Attack", _sample(model, joints, "Attack", 0.2, 10))
	player.add_animation_library("", library)
	model.walking = false
	model.strike = 0.0
	model.pose(0.0)


func _sample(model: Model, joints: Array[Node], clip: String, duration: float, frames: int) -> Animation:
	var anim := Animation.new()
	anim.length = duration
	if clip != "Attack":
		anim.loop_mode = Animation.LOOP_LINEAR
	for joint in joints:
		anim.track_set_path(anim.add_track(Animation.TYPE_POSITION_3D), model.get_path_to(joint))
		anim.track_set_path(anim.add_track(Animation.TYPE_ROTATION_3D), model.get_path_to(joint))
	model.walking = clip == "Walk"
	for frame in frames + 1:
		var t := duration * frame / frames
		if clip == "Attack":
			model.strike = maxf(0, minf(t / 0.08, (duration - t) / 0.12))
		model.pose(0.0 if frame == 0 else duration / frames)
		for i in joints.size():
			var joint := joints[i] as Node3D
			var wrap := frame == frames and clip != "Attack"
			anim.position_track_insert_key(2 * i, t, anim.track_get_key_value(2 * i, 0) if wrap else joint.position)
			anim.rotation_track_insert_key(2 * i + 1, t, anim.track_get_key_value(2 * i + 1, 0) if wrap else joint.quaternion)
	return anim
