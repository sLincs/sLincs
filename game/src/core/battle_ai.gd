@tool
class_name BattleAI
extends RefCounted
## Turn choice for AI units: enemies, AI-controlled allies, and everyone in autoplay.
## Scores every stop cell x usable ability x target with the same Combat.forecast() the HUD
## shows, so the AI never swings at what it can't hit and never hurts its own side.

const KO_BONUS := 50.0
const MOVE_COST_WEIGHT := 0.1
const HEAL_WEIGHT := 0.8
const HEAL_BELOW := 0.7  # only heal allies under 70% HP
const REVIVE_URGENT := {1: 120.0, 2: 75.0}  # by countdown turns left; a last-moment revive beats a knockout
const REVIVE_SCORE := 40.0
const GUARD_NEAR := 5  # raise a shield after moving if a foe stands this close
const UNREACHABLE := 10000  # walk distance for cells with no path to a foe


## {"cell": Vector2i, "ability": String, "menu": String, "target": BattleUnit}. With no
## target in reach, "cell" walks toward the nearest foe and "ability" may be a shield guard.
static func plan(state: BattleState, u: BattleUnit) -> Dictionary:
	var stops := state.stop_cells(u)
	var home := u.cell
	var best := {"cell": home, "ability": "", "menu": "", "target": null}
	var best_score := -INF
	for ability_id in u.abilities:
		var ab := state.ability(ability_id)
		if u.mp < int(ab.get("mp_cost", 0)) or str(ab.get("kind")) == "guard":
			continue
		for c in stops:
			u.cell = c
			for t in state.units:
				if not state.can_target(u, t, ab, c):
					continue
				var s := score(state, u, t, ability_id)
				if s == -INF:
					continue
				s -= float(stops[c]["cost"]) * MOVE_COST_WEIGHT
				if s > best_score:
					best_score = s
					best = {"cell": c, "ability": ability_id, "menu": state.menu_of(u, ability_id), "target": t}
		u.cell = home
	if best.target != null:
		return best
	best.cell = approach_cell(state, u, stops)
	var guard := _guard_ability(state, u)
	if guard != "" and _foe_within(state, u, best.cell, GUARD_NEAR):
		best.ability = guard
		best.menu = state.menu_of(u, guard)
		best.target = u
	return best


## How much the AI wants to use an ability on target from u's current cell. -INF means never.
static func score(state: BattleState, u: BattleUnit, t: BattleUnit, ability_id: String) -> float:
	var kind := str(state.ability(ability_id).get("kind", "physical"))
	match kind:
		"heal":
			if u.is_enemy_of(t) or t.hp >= t.max_hp * HEAL_BELOW:
				return -INF
			return minf(float(state.forecast(u, t, ability_id)["min"]), float(t.max_hp - t.hp)) * HEAL_WEIGHT
		"revive":
			if u.is_enemy_of(t) or not t.is_down():
				return -INF
			return float(REVIVE_URGENT.get(t.ko_turns, REVIVE_SCORE))
		"guard":
			return -INF
	if not u.is_enemy_of(t) or state.saved_for_last(t):
		return -INF
	var f := state.forecast(u, t, ability_id)
	if int(f.hit) <= 0:
		return -INF
	var crit := float(f.crit) / 100.0
	var avg := (1.0 - crit) * (float(f["min"]) + float(f["max"])) * 0.5 + crit * float(f.crit_amount)
	return minf(avg, float(t.hp)) * float(f.hit) / 100.0 + KO_BONUS * Combat.ko_chance(f, t.hp)


## The stop cell closest to the nearest foe worth chasing, measured in steps around walls,
## trees and cliffs (then straight-line distance, then the shorter walk).
static func approach_cell(state: BattleState, u: BattleUnit, stops: Dictionary) -> Vector2i:
	var foes: Array[BattleUnit] = []
	for o in state.units:
		if o.is_alive() and o.is_enemy_of(u) and not state.saved_for_last(o):
			foes.append(o)
	if foes.is_empty():
		return u.cell
	var steps := walk_distances(state, u, foes)
	var best := u.cell
	var best_score := INF
	for c in stops:
		var straight := INF
		for f in foes:
			straight = minf(straight, float(Pathfinder.distance(c, f.cell)))
		var s := float(steps.get(c, UNREACHABLE)) * 100.0 + straight + float(stops[c]["cost"]) * 0.01
		if s < best_score:
			best_score = s
			best = c
	return best


## Steps from each cell to the nearest of `foes`, walking on terrain u could cross (walkable,
## height steps within u's jump). Units are ignored: they move, terrain doesn't.
static func walk_distances(state: BattleState, u: BattleUnit, foes: Array[BattleUnit]) -> Dictionary:
	var terrain := state.db.table("terrain")
	var dist := {}
	var open: Array[Vector2i] = []
	for f in foes:
		dist[f.cell] = 0
		open.append(f.cell)
	var i := 0
	while i < open.size():
		var c := open[i]
		i += 1
		for dir in BattleMap.DIRS:
			var n: Vector2i = c + dir
			if dist.has(n) or not state.map.in_bounds(n):
				continue
			if not terrain.get(state.map.terrain_at(n), {}).get("walkable", true):
				continue
			if absi(state.map.height_at(n) - state.map.height_at(c)) > u.jump:
				continue
			dist[n] = int(dist[c]) + 1
			open.append(n)
	return dist


static func _guard_ability(state: BattleState, u: BattleUnit) -> String:
	for ability_id in u.abilities:
		var ab := state.ability(ability_id)
		if str(ab.get("kind")) == "guard" and u.mp >= int(ab.get("mp_cost", 0)):
			return ability_id
	return ""


static func _foe_within(state: BattleState, u: BattleUnit, c: Vector2i, dist: int) -> bool:
	for o in state.units:
		if o.is_alive() and o.is_enemy_of(u) and Pathfinder.distance(c, o.cell) <= dist:
			return true
	return false
