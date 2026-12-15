@tool
class_name Pathfinder
extends RefCounted
## Movement range and paths on a BattleMap.


## Every cell a unit can reach: { Vector2i: {"cost": int, "prev": Vector2i} }.
## blocked: cells that cannot be entered or crossed (usually enemy units).
## Ally cells can be crossed; remove them from the result if you need stop cells only.
static func reachable(map: BattleMap, terrain_db: Dictionary, start: Vector2i, move: int, jump: int, blocked: Dictionary = {}) -> Dictionary:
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
