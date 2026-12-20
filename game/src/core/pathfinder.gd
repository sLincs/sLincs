@tool
class_name Pathfinder
extends RefCounted
## Movement range and paths on a BattleMap.


## Every cell a unit can reach: { Vector2i: {"cost": int, "prev": Vector2i} }.
## blocked: cells that cannot be entered or crossed (usually enemy units).
## Ally cells can be crossed; remove them from the result if you need stop cells only.
static func reachable(map: BattleMap, terrain_db: Dictionary, start: Vector2i, move: int, jump: int, blocked: Dictionary = {}) -> Dictionary:
	if not map.in_bounds(start):
		return {}
	var result := {start: {"cost": 0, "prev": start}}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var best := 0
		for i in range(1, open.size()):
			if result[open[i]]["cost"] < result[open[best]]["cost"]:
				best = i
		var cur: Vector2i = open[best]
		open.remove_at(best)
		for dir in BattleMap.DIRS:
			var nxt := cur + dir
			if not map.in_bounds(nxt) or blocked.has(nxt):
				continue
			var t: Dictionary = terrain_db.get(map.terrain_at(nxt), {})
			if not t.get("walkable", true):
				continue
			if absi(map.height_at(nxt) - map.height_at(cur)) > jump:
				continue
			var cost: int = result[cur]["cost"] + maxi(1, int(t.get("move_cost", 1)))
			if cost > move:
				continue
			if not result.has(nxt) or cost < result[nxt]["cost"]:
				result[nxt] = {"cost": cost, "prev": cur}
				if not open.has(nxt):
					open.append(nxt)
	return result


## Like reachable(), but only in straight lines: up to `move` points north, south, east or west,
## no turns. A line stops at the first cell it can't enter (bounds, blocked, unwalkable, too high).
static func reachable_line(map: BattleMap, terrain_db: Dictionary, start: Vector2i, move: int, jump: int, blocked: Dictionary = {}) -> Dictionary:
	if not map.in_bounds(start):
		return {}
	var result := {start: {"cost": 0, "prev": start}}
	for dir in BattleMap.DIRS:
		var cur := start
		var cost := 0
		while true:
			var nxt := cur + dir
			if not map.in_bounds(nxt) or blocked.has(nxt):
				break
			var t: Dictionary = terrain_db.get(map.terrain_at(nxt), {})
			if not t.get("walkable", true) or absi(map.height_at(nxt) - map.height_at(cur)) > jump:
				break
			cost += maxi(1, int(t.get("move_cost", 1)))
			if cost > move:
				break
			result[nxt] = {"cost": cost, "prev": cur}
			cur = nxt
	return result


## Flight costs one per grid step. Only takeoff and landing touch the board.
## BattleState.stop_cells removes occupied destinations as for ground movement.
static func reachable_flight(map: BattleMap, terrain_db: Dictionary, start: Vector2i, move: int) -> Dictionary:
	if not map.in_bounds(start):
		return {}
	var result := {start: {"cost": 0, "prev": start}}
	for z in range(maxi(0, start.y - move), mini(map.depth, start.y + move + 1)):
		var span := move - absi(z - start.y)
		for x in range(maxi(0, start.x - span), mini(map.width, start.x + span + 1)):
			var cell := Vector2i(x, z)
			var t: Dictionary = terrain_db.get(map.terrain_at(cell), {})
			if map.in_bounds(cell) and t.get("walkable", true) and not t.get("submerges", false):
				result[cell] = {"cost": distance(start, cell), "prev": start}
	return result


## Path from the start of a reachable() result to target, both ends included. Empty if unreachable.
static func path_to(reach: Dictionary, target: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not reach.has(target):
		return path
	var c := target
	path.append(c)
	while reach[c]["prev"] != c:
		c = reach[c]["prev"]
		path.push_front(c)
	return path


static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
