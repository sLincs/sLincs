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


## Adds the whole field under `parent` as one "Terrain" mesh, plus the terrain's prop (a tree)
## on top. Returns the terrain. For mouse picking, cast a ray at its mesh and pass the hit to
## `cell_at`.
static func build(parent: Node3D, map: BattleMap, terrain_db: Dictionary) -> MeshInstance3D:
	var ground := MeshInstance3D.new()
	ground.name = "Terrain"
	ground.mesh = terrain_mesh(map)
	ground.material_override = terrain_material(map, terrain_db)
	parent.add_child(ground)
	TerrainDetail.new().populate(parent, map, terrain_db)
	return ground


## Every cell is a block from the ground (y = 0) to its top. One surface holds each top and the
## walls that show: a wall starts at the neighbour's top, or the ground beside a hole or the map
## edge. The camera never looks up, so bases are left out. UV holds the cell for the shader.
static func terrain_mesh(map: BattleMap) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := 0
	for c in map.cells():
		var top := top_y(map.height_at(c))
		surface.set_uv(Vector2(c))
		corners = _face(surface, corners, Vector3(c.x, top, c.y), Vector3.UP, Vector3.RIGHT * 0.5, Vector3.FORWARD * 0.5)
		for dir in BattleMap.DIRS:
			var next := c + dir
			var bottom := top_y(map.height_at(next)) if map.in_bounds(next) else 0.0
			if bottom < top:
				var out := Vector3(dir.x, 0, dir.y)
				var wall := Vector3(c.x, (top + bottom) * 0.5, c.y) + out * 0.5
				corners = _face(surface, corners, wall, out, Vector3.UP.cross(out) * 0.5, Vector3.UP * (top - bottom) * 0.5)
	return surface.commit() if corners > 0 else ArrayMesh.new()


## A rectangle around `center`, clockwise as seen from outside. Returns the vertex count.
static func _face(surface: SurfaceTool, start: int, center: Vector3, normal: Vector3, right: Vector3, up: Vector3) -> int:
	surface.set_normal(normal)
	for corner in [center - right + up, center + right + up, center + right - up, center - right - up]:
		surface.add_vertex(corner)
	for i in [0, 1, 2, 0, 2, 3]:
		surface.add_index(start + i)
	return start + 4


## The cell a picking ray hit on the terrain mesh: the block behind the face, or null.
static func cell_at(map: BattleMap, hit: Dictionary) -> Variant:
	if hit.is_empty():
		return null
	var inside: Vector3 = hit.position - hit.normal * 0.25
	var c := Vector2i(roundi(inside.x), roundi(inside.z))
	return c if map.in_bounds(c) else null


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
