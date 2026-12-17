@tool
class_name MapBuilder
extends RefCounted
## Builds 3D terrain for a BattleMap. Shared by the battle scene and the editor preview,
## so what you see in the Map Editor is what you get in game.

const STEP := 0.5  # world units per height step
const TILE := 0.96  # tile footprint; the gap draws the grid lines


static func top_y(height: int) -> float:
	return (height + 1) * STEP


static func cell_to_world(map: BattleMap, c: Vector2i) -> Vector3:
	return Vector3(c.x, top_y(map.height_at(c)), c.y)


static func center(map: BattleMap) -> Vector3:
	return Vector3((map.width - 1) * 0.5, 0.0, (map.depth - 1) * 0.5)


## Adds one block per cell under `parent`, plus the terrain's prop (a tree) on top. With
## collision, each cell gets a StaticBody3D whose "cell" meta is its Vector2i, for mouse picking.
static func build(parent: Node3D, map: BattleMap, terrain_db: Dictionary, with_collision: bool = false) -> void:
	var meshes := {}
	var materials := {}
	var tree_parts := {}
	for c in map.cells():
		var h := map.height_at(c)
		var code := map.terrain_at(c)
		if not meshes.has(h):
			var box := BoxMesh.new()
			box.size = Vector3(TILE, top_y(h), TILE)
			meshes[h] = box
		if not materials.has(code):
			materials[code] = terrain_material(terrain_db.get(code, {}))
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[h]
		mi.material_override = materials[code]
		mi.position = Vector3(c.x, top_y(h) * 0.5, c.y)
		mi.name = "Tile_%d_%d" % [c.x, c.y]
		parent.add_child(mi)
		if str(terrain_db.get(code, {}).get("prop", "")) == "tree":
			add_tree(parent, c, top_y(h), tree_parts)
		if with_collision:
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box_shape := BoxShape3D.new()
			box_shape.size = Vector3(1.0, top_y(h), 1.0)
			shape.shape = box_shape
			body.add_child(shape)
			body.set_meta("cell", c)
			mi.add_child(body)
	# On a cut map a rectangular backing would fill in the missing corners.
	if map.terrain.has(BattleMap.VOID):
		return
	var base := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(map.width + 0.2, map.depth + 0.2)
	base.mesh = plane
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.08, 0.08, 0.1)
	base.material_override = base_mat
	base.position = center(map) + Vector3(0, 0.01, 0)
	base.name = "Base"
	parent.add_child(base)


static func terrain_material(t: Dictionary) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.from_string(str(t.get("color", "#ff00ff")), Color.MAGENTA)
	mat.roughness = 0.9
	if not t.get("walkable", true) and str(t.get("prop", "")) == "":
		mat.albedo_color = mat.albedo_color.darkened(0.2)
	return mat


## A low-poly pine standing on the tile top. Its size, turn and shade come from the cell, so a
## wood never looks cloned and the same map always grows the same trees.
static func add_tree(parent: Node3D, c: Vector2i, ground_y: float, parts: Dictionary) -> void:
	if parts.is_empty():
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.06
		trunk.bottom_radius = 0.09
		trunk.height = 0.45
		trunk.radial_segments = 6
		parts.trunk = trunk
		parts.bark = _flat_material(Color(0.42, 0.29, 0.18))
		parts.tiers = []
		for tier in [[0.46, 0.7], [0.36, 0.6], [0.25, 0.5]]:  # radius, height from the bottom up
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = tier[0]
			cone.height = tier[1]
			cone.radial_segments = 7
			parts.tiers.append(cone)
		parts.leaves = [
			_flat_material(Color(0.16, 0.38, 0.2)), _flat_material(Color(0.2, 0.44, 0.22)), _flat_material(Color(0.13, 0.33, 0.21)),
		]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(c)
	var tree := Node3D.new()
	tree.name = "Tree_%d_%d" % [c.x, c.y]
	tree.position = Vector3(c.x + rng.randf_range(-0.06, 0.06), ground_y, c.y + rng.randf_range(-0.06, 0.06))
	tree.rotation.y = rng.randf() * TAU
	tree.scale = Vector3(1.0, 0.9, 1.0) * rng.randf_range(0.85, 1.15)
	parent.add_child(tree)
	var bark := MeshInstance3D.new()
	bark.mesh = parts.trunk
	bark.material_override = parts.bark
	bark.position.y = 0.22
	tree.add_child(bark)
	var leaves: StandardMaterial3D = parts.leaves[rng.randi() % parts.leaves.size()]
	var y := 0.3
	for cone: CylinderMesh in parts.tiers:
		var tier := MeshInstance3D.new()
		tier.mesh = cone
		tier.material_override = leaves
		tier.position.y = y + cone.height * 0.5
		tree.add_child(tier)
		y += cone.height * 0.5


static func _flat_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	return mat


static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


## Sun, ambient light and post effects shared by the battle and the editor preview.
## No shadows and no ambient occlusion: the field stays evenly lit.
static func add_lighting(parent: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = false
	sun.name = "Sun"
	parent.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.13, 0.17)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.65, 0.8)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	world_env.name = "Environment"
	parent.add_child(world_env)
