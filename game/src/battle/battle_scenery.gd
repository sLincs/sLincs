extends RefCounted
## The distant valley is scenery, outside the playable grid. A screen pass between
## the 3D world and the HUD keeps the fighting area in focus as the camera moves.

var _camera: Camera3D
var _sun: DirectionalLight3D
var _trees: Array[Node]
var _reach := PackedFloat32Array()  # per tree: no part of it rises higher on screen than this
var _last_view: Basis
var _last_subjects := PackedVector3Array()
var _air := ShaderMaterial.new()
var _valley := ShaderMaterial.new()
var _fade := ShaderMaterial.new()  # the dithered pine, only while it would hide someone
var _air_params := {}


func _init(parent: Node3D, tiles: Node3D, camera: Camera3D) -> void:
	_camera = camera
	_sun = MapBuilder.add_lighting(parent)
	_trees = tiles.find_children("Tree_*", "MeshInstance3D", false, false)
	_fade.shader = preload("res://src/shared/terrain_detail_fade.gdshader")
	for tree: MeshInstance3D in _trees:
		var box := tree.get_aabb()
		var reach := 0.0
		for i in 8:
			reach = maxf(reach, (tree.basis * box.get_endpoint(i)).length())
		_reach.append(reach)
	if not _trees.is_empty():
		_add_pollen(parent)
	var backdrop := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(320.0, 120.0)
	backdrop.mesh = quad
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backdrop.position.z = -150.0
	_valley.shader = preload("res://src/battle/valley.gdshader")
	backdrop.material_override = _valley
	camera.add_child(backdrop)
	var air := ColorRect.new()
	air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	air.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_air.shader = preload("res://src/battle/atmosphere.gdshader")
	air.material = _air
	parent.add_child(air)


func _add_pollen(parent: Node3D) -> void:
	var dust := MultiMesh.new()
	dust.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.size = Vector2(0.19, 0.19)
	dust.mesh = quad
	dust.instance_count = _trees.size() * 3
	var rng := RandomNumberGenerator.new()
	rng.seed = 539
	for i in dust.instance_count:
		var tree: MeshInstance3D = _trees[i % _trees.size()]
		var offset := Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(0.7, 3.1), rng.randf_range(-1.2, 1.2))
		dust.set_instance_transform(i, Transform3D(Basis.IDENTITY, tree.position + offset))
	var pollen := MultiMeshInstance3D.new()
	pollen.multimesh = dust
	pollen.extra_cull_margin = 1.0
	pollen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://src/battle/pollen.gdshader")
	pollen.material_override = glow
	parent.add_child(pollen)


func update(units: Dictionary, cursor: MeshInstance3D, marks: Node3D) -> void:
	var view := _camera.global_basis.transposed()
	var sun := view * _sun.global_basis.z
	_set_air("sunlight", Vector2(sun.x, -sun.y))
	if view != _last_view:
		_valley.set_shader_parameter("drift", _camera.global_basis.x.z)
	var center := view * _camera.global_position
	var subjects := PackedVector3Array()
	var span := _camera.size
	var band := Vector2(-0.48, 0.48)
	for node: Node3D in units.values():
		if node.visible:
			var pos := view * node.global_position
			subjects.append(pos)
			var feet := (center.y - pos.y) * 2.0 / span
			var head := feet - 4.0 / span
			if head < 1.0 and feet > -1.0:
				band.x = minf(band.x, head)
				band.y = maxf(band.y, feet + 0.9 / span)
	_set_air("band", band)
	_set_air("focus", 1.0 - smoothstep(11.0, 16.0, span))
	if cursor.visible:
		subjects.append(view * cursor.global_position)
	for mark: Node3D in marks.get_children():
		subjects.append(view * mark.global_position)
	if view != _last_view or subjects != _last_subjects:
		_clear_sightlines(view, subjects)
		_last_view = view
		_last_subjects = subjects


## Only send the screen pass what changed. Each change rewrites its uniforms.
func _set_air(param: String, value: Variant) -> void:
	if _air_params.get(param) != value:
		_air_params[param] = value
		_air.set_shader_parameter(param, value)


## Fade only the part of a foreground pine that would hide a unit or the cursor.
## Camera-space distances work at every zoom and through a quarter turn. A pine that can't
## reach its clearance keeps the opaque material, which the GPU draws faster.
func _clear_sightlines(view: Basis, subjects: PackedVector3Array) -> void:
	for i in _trees.size():
		var tree: MeshInstance3D = _trees[i]
		var foot := view * tree.global_position
		var clearance := 100.0
		for pos in subjects:
			var delta := pos - foot
			if delta.z < -0.15 and delta.y > -1.7 and absf(delta.x) < 1.25:
				clearance = minf(clearance, delta.y - 0.24 + smoothstep(0.68, 1.25, absf(delta.x)) * 3.0)
		var fading := clearance - 0.4 < _reach[i]
		if fading != (tree.material_override != null):
			tree.material_override = _fade if fading else null
		if fading:
			tree.set_instance_shader_parameter("clearance", clearance)
