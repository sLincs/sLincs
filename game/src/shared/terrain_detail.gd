@tool
extends RefCounted
## Original scenery for the height grid. Build a handful of small meshes once per
## map, then instance them with a cell seed. Nothing here participates in picking.

var _rng := RandomNumberGenerator.new()
var _surface := SurfaceTool.new()
var _meshes := {}
var _patches := {}
var _material := ShaderMaterial.new()


func _init() -> void:
	_material.shader = preload("res://src/shared/terrain_detail.gdshader")


func populate(parent: Node3D, map: BattleMap, terrain: Dictionary) -> void:
	var scatter := RandomNumberGenerator.new()
	for c in map.cells():
		scatter.seed = hash(c)
		var code := map.terrain_at(c)
		var t: Dictionary = terrain.get(code, {})
		var center := MapBuilder.cell_to_world(map, c)
		if t.get("submerges", false):
			continue
		if t.get("prop", "") == "tree":
			var tree := MeshInstance3D.new()
			tree.name = "Tree_%d_%d" % [c.x, c.y]
			tree.mesh = _mesh("pine", scatter.randi_range(0, 3))
			tree.position = center
			tree.rotation.y = scatter.randf() * TAU
			tree.scale = Vector3.ONE * scatter.randf_range(0.8, 1.13)
			parent.add_child(tree)
		if code == "x":
			_scatter("stone", center, 1.0, scatter)
		if code in ["g", "t", "f"]:
			for i in (5 if code == "f" else 3):
				var p := center + Vector3(scatter.randf() - 0.5, 0, scatter.randf() - 0.5) * 0.82
				var size := scatter.randf_range(0.65, 1.25)
				_scatter("brush" if code == "f" else "tuft", p, size, scatter)
			for dir in BattleMap.DIRS:
				var near := c + dir
				var edge := center + Vector3(dir.x, 0, dir.y) * 0.45
				if terrain.get(map.terrain_at(near), {}).get("submerges", false):
					_scatter("reeds", edge, 1.0, scatter)
				elif map.terrain_at(near) == "d" or map.height_at(near) < map.height_at(c):
					_scatter("brush", edge, 0.78, scatter)
		if code in ["g", "d", "s"] and scatter.randf() < 0.55:
			var offset := Vector3(scatter.randf() - 0.5, 0, scatter.randf() - 0.5)
			_scatter("stone", center + offset * 0.8, scatter.randf_range(0.08, 0.22), scatter)
	for mesh: Mesh in _patches:
		var places: Array = _patches[mesh]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = places.size()
		for i in places.size():
			batch.set_instance_transform(i, places[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		# Tufts, brush, reeds and pebbles are too small to cast a visible shadow. Skipping them
		# takes thousands of blades out of the sun's shadow pass. They still receive shadows.
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)


func _scatter(kind: String, pos: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	var mesh := _mesh(kind, rng.randi_range(0, 4))
	if not _patches.has(mesh):
		_patches[mesh] = []
	_patches[mesh].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * size, pos))


func _mesh(kind: String, variant: int) -> ArrayMesh:
	var key := kind + str(variant)
	if not _meshes.has(key):
		_rng.seed = hash(key)
		_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surface.set_material(_material)
		# Flexibility of the leaves and branches. The roots stay fixed.
		_surface.set_uv(Vector2({"stone": 0.0, "pine": 0.014}.get(kind, 0.15), 0))
		match kind:
			"pine": _pine(variant)
			"stone": _rocks()
			_: _grass(kind, variant)
		_meshes[key] = _surface.commit()
	return _meshes[key]


func _triangle(a: Vector3, b: Vector3, c: Vector3, base: Color, tip: Color, normal: Vector3) -> void:
	_surface.set_normal(normal.normalized())
	_surface.set_color(base)
	_surface.add_vertex(a)
	_surface.add_vertex(b)
	_surface.set_color(tip)
	_surface.add_vertex(c)


func _radial(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))


## Each bough has a dark spine and sprays of lighter needles reaching out on either side.
func _pine(variant: int) -> void:
	var bark := Color("#533427")
	var green: Color = [Color("#396544"), Color("#456445"), Color("#286451"), Color("#3c6942")][variant]
	var tip := green.lerp(Color("#abc15e"), 0.52)
	for i in 8:
		var a := _radial(i * TAU / 8.0)
		var b := _radial((i + 1) * TAU / 8.0)
		_triangle(a * 0.16, b * 0.16, Vector3.UP * 2.4, bark, bark.darkened(0.4), a + b)
	for layer in 11:
		var t := layer / 10.0
		var radius := lerpf(0.78, 0.12, t)
		var count := 9 - floori(layer * 0.5)
		for i in count:
			var dir := _radial((i + _rng.randf() * 0.4) * TAU / count + layer * 2.4)
			var side := dir.cross(Vector3.UP)
			var origin := Vector3.UP * (0.86 + t * 1.94 + _rng.randf() * 0.14)
			var branch := dir * radius * _rng.randf_range(0.74, 1.16) + Vector3.UP * (0.2 * t - 0.3)
			var tint := green.lerp(tip, t * 0.55).darkened(_rng.randf() * 0.22)
			var width := 0.08 + 0.14 * (1.0 - t)
			var shadow := tint.darkened(0.52)
			var normal := Vector3.UP + dir * 0.68
			_triangle(origin - side * width, origin + side * width, origin + branch * 1.14, shadow, tint, normal)
			for j in 6:
				var f := j / 6.0
				var base := origin + branch * f
				var front := base + branch * 0.43 + Vector3.UP * _rng.randf_range(0.02, 0.14)
				for sign_x in [-1.0, 1.0]:
					var crosswise: Vector3 = side * sign_x * width * (1.38 - f)
					var end := front + crosswise * _rng.randf_range(0.7, 1.2) - Vector3.UP * 0.1
					var color := tint.lerp(tip, f * _rng.randf_range(0.35, 1.0))
					_triangle(base, front, end, shadow.lerp(tint, f), color, normal + crosswise * 2.5)
	_triangle(Vector3.LEFT * 0.07 + Vector3.UP * 2.72, Vector3.RIGHT * 0.07 + Vector3.UP * 2.72, Vector3.UP * 3.12, green, tip, Vector3.UP)


func _grass(kind: String, variant: int) -> void:
	var height := 0.12 if kind == "tuft" else (0.43 if kind == "reeds" else 0.25)
	var light := Color("#bdba58") if variant % 2 else Color("#8aa843")
	var base := Color("#2e4a2c") if kind != "tuft" else Color("#47602d")
	var count := 18 if kind == "tuft" else 38
	for i in count:
		var dir := _radial(_rng.randf() * TAU)
		var spread := _rng.randf()
		var foot := dir * spread * 0.19
		var side := dir.cross(Vector3.UP) * minf(height * 0.17, 0.043)
		var top := foot + (Vector3.UP + dir * spread) * height * _rng.randf_range(0.48, 1.2)
		_triangle(foot - side, foot + side, top, base, light.lerp(base, _rng.randf() * 0.38), Vector3.UP + dir * 0.6)
		if variant == 1 and i % 5 == 0:
			var flower := Color("#fff0b2") if kind == "tuft" else Color("#f5a439")
			_triangle(top - side, top + side, top + Vector3.UP * 0.055, flower, flower.lightened(0.5), Vector3.UP)


func _rocks() -> void:
	for i in 4:
		var radius := 0.43 if i == 0 else _rng.randf_range(0.12, 0.25)
		var center := Vector3.ZERO if i == 0 else _radial(i * 2.3) * 0.39
		var peak := center + Vector3.UP * radius * _rng.randf_range(0.74, 1.34)
		var rock := Color("#827868").lerp(Color("#626571"), _rng.randf())
		for j in 6:
			var a := _radial(j * TAU / 6.0) * radius
			var b := _radial((j + 1) * TAU / 6.0) * radius
			var normal := (a + b).normalized() + Vector3.UP * 0.5
			var p := center.lerp(peak, 0.72) + a * 0.86
			var q := center.lerp(peak, 0.72) + b * 0.86
			_triangle(center + a, center + b, p, rock.darkened(0.4), rock, normal)
			_triangle(p, q, center + b, rock, rock.darkened(0.4), normal)
			_triangle(p, q, peak, rock, rock.lightened(0.1), Vector3.UP + (a + b) * 0.6)
