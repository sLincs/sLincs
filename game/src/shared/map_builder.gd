@tool
class_name MapBuilder
extends RefCounted
## Terrain, props and daylight shared by battles and the editor preview.

const TerrainDetail := preload("res://src/shared/terrain_detail.gd")
# The surface ids match terrain.gdshader. The data table supplies the tint and props.
const SURFACES := {"d": 1, "s": 2, "x": 3, "f": 4}
const STEP := 0.5  # world units per height step
const TERRAIN_SHADER := preload("res://src/shared/terrain.gdshader")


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
	var terrain := terrain_material(map, terrain_db)
	for c in map.cells():
		var h := map.height_at(c)
		if not meshes.has(h):
			var box := BoxMesh.new()
			box.size = Vector3(1.0, top_y(h), 1.0)
			meshes[h] = box
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[h]
		mi.material_override = terrain
		mi.position = Vector3(c.x, top_y(h) * 0.5, c.y)
		mi.name = "Tile_%d_%d" % [c.x, c.y]
		parent.add_child(mi)
		if with_collision:
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box_shape := BoxShape3D.new()
			box_shape.size = mi.mesh.size
			shape.shape = box_shape
			body.add_child(shape)
			body.set_meta("cell", c)
			mi.add_child(body)
	TerrainDetail.new().populate(parent, map, terrain_db)


## One texel per cell lets the shader see the neighbouring banks and cliffs. Alpha
## stores the top step (high nibble, zero for a hole) and the surface (low nibble).
static func terrain_material(map: BattleMap, terrain_db: Dictionary) -> ShaderMaterial:
	var field := Image.create_empty(map.width, map.depth, false, Image.FORMAT_RGBA8)
	for c in map.cells():
		var code := map.terrain_at(c)
		var t: Dictionary = terrain_db.get(code, {})
		var color := Color.from_string(str(t.get("color", "")), Color.MAGENTA)
		var surface: int = SURFACES.get(code, 0)
		if t.get("submerges", false):
			surface = 5
		elif t.get("prop", "") == "tree":
			surface = 6
		elif not t.get("walkable", true):
			color = color.darkened(0.2)
		color.a8 = (map.height_at(c) + 1) * 16 + surface
		field.set_pixelv(c, color)
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	mat.set_shader_parameter("field", ImageTexture.create_from_image(field))
	return mat


static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


## A low afternoon sun and cool skylight. Keep the full orthographic stage inside
## one shadow map, including the camera's 40-unit offset from the battlefield.
static func add_lighting(parent: Node3D) -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47, 170, 0)
	sun.light_color = Color("#ffdfac")
	sun.light_energy = 1.04
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 80.0
	sun.shadow_bias = 0.045
	sun.shadow_normal_bias = 0.6
	sun.shadow_blur = 1.6
	sun.name = "Sun"
	parent.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#344451")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a0b8e1")
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	world_env.name = "Environment"
	parent.add_child(world_env)
	return sun
