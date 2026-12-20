@tool
class_name BattleMap
extends RefCounted
## Height-grid battlefield. A cell is Vector2i(x, z). East is +x and true north is -z.
## Height is in steps (0..MAX_HEIGHT). Terrain is a one-character id from data/terrain.json.
##
## File format (res://maps/*.json):
##   name:           shown in battle
##   area:           optional group tag for our own reference, such as "Area 1"
##   size:           optional size class, one of SIZES (the Forest Road is the extra large benchmark)
##   heights:        one array of ints per row (z), one int per column (x)
##   terrain:        one string per row, one terrain character per column, "." for no tile
##   player_spawns:  [[x, z], ...]  party members are placed here in roster order
##   enemies:        [{"unit": "<units id>", "cell": [x, z]}, ...]

const MAX_HEIGHT := 12
const MAX_SIZE := 48
const VOID := "."
const FACINGS := {"north": Vector2i.UP, "east": Vector2i.RIGHT, "south": Vector2i.DOWN, "west": Vector2i.LEFT}
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const SIZES: PackedStringArray = ["small", "medium", "large", "extra_large"]

var name := "Untitled"
var area := ""  # group tag, such as "Area 1"; never shown in battle
var size := ""  # one of SIZES, or "" when unclassed
var width := 8
var depth := 8
var heights := PackedInt32Array()
var terrain := PackedStringArray()
var player_spawns: Array[Vector2i] = []
var enemies: Array[Dictionary] = []  # {"unit": String, "cell": Vector2i}


static func create(w: int, d: int, fill_terrain: String = "g") -> BattleMap:
	var m := BattleMap.new()
	m.width = clampi(w, 1, MAX_SIZE)
	m.depth = clampi(d, 1, MAX_SIZE)
	m.heights.resize(m.width * m.depth)
	m.heights.fill(0)
	m.terrain.resize(m.width * m.depth)
	m.terrain.fill(fill_terrain)
	return m


func index(c: Vector2i) -> int:
	return c.y * width + c.x


func in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < depth


func in_bounds(c: Vector2i) -> bool:
	return in_grid(c) and terrain[index(c)] != VOID


func is_edge(c: Vector2i) -> bool:
	if not in_bounds(c):
		return false
	for dir in DIRS:
		if not in_bounds(c + dir):
			return true
	return false


func height_at(c: Vector2i) -> int:
	return heights[index(c)] if in_bounds(c) else 0


func set_height(c: Vector2i, h: int) -> void:
	if in_bounds(c):
		heights[index(c)] = clampi(h, 0, MAX_HEIGHT)


func terrain_at(c: Vector2i) -> String:
	return terrain[index(c)] if in_grid(c) else ""


func set_terrain(c: Vector2i, code: String) -> void:
	if in_grid(c) and code.length() == 1:
		terrain[index(c)] = code


func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for z in depth:
		for x in width:
			var c := Vector2i(x, z)
			if in_bounds(c):
				out.append(c)
	return out


func enemy_at(c: Vector2i) -> int:
	for i in enemies.size():
		if enemies[i].cell == c:
			return i
	return -1


## Change size, keeping everything that still fits.
func resize(w: int, d: int, fill_terrain: String = "g") -> void:
	var old := duplicate_map()
	var fresh := BattleMap.create(w, d, fill_terrain)
	for z in mini(old.depth, fresh.depth):
		for x in mini(old.width, fresh.width):
			var c := Vector2i(x, z)
			fresh.heights[fresh.index(c)] = old.heights[old.index(c)]
			fresh.set_terrain(c, old.terrain_at(c))
	width = fresh.width
	depth = fresh.depth
	heights = fresh.heights
	terrain = fresh.terrain
	player_spawns = player_spawns.filter(func(c: Vector2i) -> bool: return in_bounds(c))
	enemies = enemies.filter(func(e: Dictionary) -> bool: return in_bounds(e.cell))


func duplicate_map() -> BattleMap:
	return BattleMap.from_dict(to_dict())


static func from_dict(d: Dictionary) -> BattleMap:
	var rows: Array = d.get("heights", [])
	var trows: Array = d.get("terrain", [])
	var w := int(d.get("width", rows[0].size() if rows.size() > 0 else 8))
	var dp := int(d.get("depth", rows.size() if rows.size() > 0 else 8))
	var m := BattleMap.create(w, dp)
	m.name = str(d.get("name", "Untitled"))
	m.area = str(d.get("area", ""))
	m.size = str(d.get("size", ""))
	for z in mini(rows.size(), m.depth):
		var row: Array = rows[z]
		for x in mini(row.size(), m.width):
			m.set_height(Vector2i(x, z), int(row[x]))
	for z in mini(trows.size(), m.depth):
		var trow := str(trows[z])
		for x in mini(trow.length(), m.width):
			m.set_terrain(Vector2i(x, z), trow[x])
	for p in d.get("player_spawns", []):
		m.player_spawns.append(Vector2i(int(p[0]), int(p[1])))
	for e in d.get("enemies", []):
		m.enemies.append({"unit": str(e.get("unit", "")), "cell": Vector2i(int(e.cell[0]), int(e.cell[1]))})
	return m


func to_dict() -> Dictionary:
	var rows := []
	var trows := []
	for z in depth:
		var row := []
		var trow := ""
		for x in width:
			row.append(heights[index(Vector2i(x, z))])
			trow += terrain_at(Vector2i(x, z))
		rows.append(row)
		trows.append(trow)
	var spawns := []
	for c in player_spawns:
		spawns.append([c.x, c.y])
	var foes := []
	for e in enemies:
		foes.append({"unit": e.unit, "cell": [e.cell.x, e.cell.y]})
	return {
		"name": name, "area": area, "size": size, "width": width, "depth": depth,
		"heights": rows, "terrain": trows,
		"player_spawns": spawns, "enemies": foes,
	}


static func load_file(path: String) -> BattleMap:
	var d: Variant = JsonUtil.load_file(path)
	return BattleMap.from_dict(d) if d is Dictionary else null


func save_file(path: String) -> Error:
	return JsonUtil.save_file(path, to_dict())


func validate(db: GameData) -> PackedStringArray:
	var errors := PackedStringArray()
	var terrain_db := db.table("terrain")
	var bad := {}
	for c in cells():
		if not terrain_db.has(terrain_at(c)):
			bad[terrain_at(c)] = true
	for code in bad:
		errors.append("unknown terrain '%s' (add it in data/terrain.json)" % code)
	var used := {}
	var all_cells: Array[Vector2i] = player_spawns.duplicate()
	for e in enemies:
		all_cells.append(e.cell)
		var rec := db.get_record("units", e.unit)
		if rec.is_empty():
			errors.append("enemy at %s: unknown unit '%s'" % [e.cell, e.unit])
	for c in all_cells:
		if not in_bounds(c):
			errors.append("spawn %s is outside the map" % c)
		elif not terrain_db.get(terrain_at(c), {}).get("walkable", true):
			errors.append("spawn %s is on unwalkable terrain" % c)
		if used.has(c):
			errors.append("two spawns share cell %s" % c)
		used[c] = true
	if size != "" and size not in SIZES:
		errors.append("unknown size '%s' (use %s)" % [size, ", ".join(SIZES)])
	if player_spawns.is_empty():
		errors.append("no player spawns")
	if enemies.is_empty():
		errors.append("no enemies")
	return errors
