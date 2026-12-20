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
const REVIVE_URGENT := {0: 120.0, 1: 75.0}  # by countdown shown (0 = perishes after its next turn); a last-moment revive beats a knockout
const REVIVE_SCORE := 40.0
const GUARD_NEAR := 5  # raise a shield after moving if a foe stands this close
const UNREACHABLE := 10000  # walk distance for cells with no path to a foe
const HELD_REVIVE_AT := 1  # a held-back unit revives only allies whose countdown shows this or less
const RESCUE_AT := 1  # with nothing in reach, walk to a fallen ally whose countdown shows this or less
const FRIENDLY_FIRE_WEIGHT := 1.5  # an area attack that also hits allies counts their damage this much against it
const STATUS_VALUE := {"taunt": 22.0, "stop": 30.0, "sleep": 25.0, "charm": 30.0, "slow": 15.0, "haste": 18.0, "protect": 12.0, "shell": 10.0, "ward": 8.0}
const POINTLESS := 0.05  # an attack under this share of the target's max HP, with no KO chance, wastes the turn


## {"cell": Vector2i, "ability": String, "menu": String, "target": BattleUnit}. With no
## target in reach, "cell" walks toward a fallen ally about to perish (if u can revive) or the
## nearest foe worth hitting, and "ability" may be a shield guard.
## A unit the battle holds back (BattleState.held_back) only guards and saves allies about to perish.
static func plan(state: BattleState, u: BattleUnit) -> Dictionary:
	var stops := state.stop_cells(u)
	var home := u.cell
	var best := {"cell": home, "ability": "", "menu": "", "target": null}
	var best_score := -INF
	var caster := state.taunt_target(u)
	var held := caster == null and state.held_back(u)
	for ability_id in u.abilities:
		var ab := state.ability(ability_id)
		var kind := str(ab.get("kind"))
		if state.ability_problem(u, ability_id) != "" or kind == "guard":
			continue
		if held and kind != "revive":
			continue
		for c in stops:
			if state.is_submerged(c):
				continue
			u.cell = c
			for t in state.units:
				if not state.can_target(u, t, ab, c):
					continue
				var s := score(state, u, t, ability_id)
				if s == -INF:
					continue
				s += area_score(state, u, t, ability_id)
				s -= float(stops[c]["cost"]) * MOVE_COST_WEIGHT
				if s > best_score:
					best_score = s
					best = {"cell": c, "ability": ability_id, "menu": state.menu_of(u, ability_id), "target": t}
		u.cell = home
	if best.target != null:
		return best
	if caster != null:
		best.cell = closest_stop(state, u, stops, [caster])
		return best
	var fallen := _ally_to_rescue(state, u)
	best.cell = closest_stop(state, u, stops, [fallen]) if fallen != null else approach_cell(state, u, stops)
	if best.cell == home and state.is_submerged(home):
		# A unit with no useful attack in the water can still step ashore.
		var cheapest := INF
		for c in stops:
			if not state.is_submerged(c) and float(stops[c].cost) < cheapest:
				cheapest = float(stops[c].cost)
				best.cell = c
	var guard := _guard_ability(state, u)
	if guard != "" and not state.is_submerged(best.cell) and _foe_within(state, u, best.cell, GUARD_NEAR):
		best.ability = guard
		best.menu = state.menu_of(u, guard)
		best.target = u
	return best


## How much the AI wants to use an ability on target from u's current cell. -INF means never.
static func score(state: BattleState, u: BattleUnit, t: BattleUnit, ability_id: String) -> float:
	var caster := state.taunt_target(u)
	if caster != null and (caster != t or not state.affects(u, t, state.ability(ability_id))):
		return -INF
	var f := state.forecast(u, t, ability_id)
	var hit := float(f.hit) / 100.0
	if hit <= 0:
		return -INF
	match str(f.kind):
		"heal":
			if u.is_enemy_of(t) or t.hp >= t.max_hp * HEAL_BELOW:
				return -INF
			return minf(float(f["min"]), float(t.max_hp - t.hp)) * HEAL_WEIGHT * hit
		"revive":
			if u.is_enemy_of(t) or not t.is_down():
				return -INF
			if state.held_back(u) and t.ko_turns > HELD_REVIVE_AT:
				return -INF
			return float(REVIVE_URGENT.get(t.ko_turns, REVIVE_SCORE)) * hit
		"guard":
			return -INF
		"status":
			return status_score(state, u, t, f)
		"harm":
			if state.held_back(u) and caster == null:
				return -INF  # A revival against an undead foe would be an attack.
	var forced := caster == t
	if not u.is_enemy_of(t) or (not forced and state.saved_for_last(t)):
		return -INF
	var crit := float(f.crit) / 100.0
	var avg := (1.0 - crit) * (float(f["min"]) + float(f["max"])) * 0.5 + crit * float(f.crit_amount)
	var ko := Combat.ko_chance(f, t.hp)
	if not forced and ko <= 0.0 and avg < float(t.max_hp) * POINTLESS:
		return -INF  # a scratch on a tank: better to go after someone it can hurt
	var extra := status_score(state, u, t, f)
	return minf(avg, float(t.hp)) * hit + KO_BONUS * ko + (extra if extra != -INF else 0.0)


## What a status is worth on t: a harmful one on a foe that doesn't have it yet, a helpful one on an
## ally (or u) with a foe in sight that doesn't have it yet. Scaled by the chance it takes.
static func status_score(state: BattleState, u: BattleUnit, t: BattleUnit, f: Dictionary) -> float:
	var status := str(f.get("status", ""))
	var chance := float(f.get("status_chance", 0)) / 100.0 * float(f.hit) / 100.0
	if status == "" or chance <= 0.0 or t.statuses.has(status):
		return -INF
	var harmful := status in BattleUnit.HARMFUL_STATUSES
	if harmful != u.is_enemy_of(t) or (harmful and state.saved_for_last(t)):
		return -INF
	if not harmful and not _foe_within(state, t, t.cell, GUARD_NEAR + t.move):
		return -INF
	return float(STATUS_VALUE.get(status, 10.0)) * chance


## What an area ability adds beyond its target: the score for each other unit it would touch that
## the AI wants to touch, minus the damage it would do to its own side.
static func area_score(state: BattleState, u: BattleUnit, t: BattleUnit, ability_id: String) -> float:
	var ab := state.ability(ability_id)
	if int(ab.get("area", 0)) <= 0:
		return 0.0
	var total := 0.0
	for o in state.ability_targets(u, t, ab).slice(1):
		var s := score(state, u, o, ability_id)
		if s != -INF:
			total += s
		elif not u.is_enemy_of(o) and str(ab.get("kind")) in ["physical", "magical"]:
			var f := state.forecast(u, o, ability_id)
			total -= FRIENDLY_FIRE_WEIGHT * minf(float(f["max"]), float(o.hp)) * float(f.hit) / 100.0
	return total


## The stop cell closest to the nearest foe worth chasing: one u's basic attack can hurt and the
## battle doesn't save for last. Stays put if there is none.
static func approach_cell(state: BattleState, u: BattleUnit, stops: Dictionary) -> Vector2i:
	var foes: Array[BattleUnit] = []
	for o in state.units:
		if o.is_alive() and o.is_enemy_of(u) and not state.saved_for_last(o) and score(state, u, o, u.attack) != -INF:
			foes.append(o)
	return closest_stop(state, u, stops, foes)


## The stop cell closest to any of `targets`, in steps around walls, trees and cliffs (then
## straight-line distance, then the shorter walk). u's own cell if targets is empty.
static func closest_stop(state: BattleState, u: BattleUnit, stops: Dictionary, targets: Array) -> Vector2i:
	if targets.is_empty():
		return u.cell
	var typed: Array[BattleUnit] = []
	typed.assign(targets)
	# Fliers can approach across a ridge or a gap that has no walking route.
	var steps := {} if u.move_pattern == "fly" else walk_distances(state, u, typed)
	var best: Array[Vector2i] = []
	var best_score := INF
	for c in stops:
		var straight := INF
		for t in typed:
			straight = minf(straight, float(Pathfinder.distance(c, t.cell)))
		var s := float(steps.get(c, UNREACHABLE)) * 100.0 + straight + float(stops[c]["cost"]) * 0.01
		if s < best_score:
			best_score = s
			best.clear()
		if s == best_score:
			best.append(c)
	if best.is_empty():
		return u.cell
	# Break exact route ties without consuming any combat rolls.
	return best[0] if best.size() == 1 else best[state.ai_rng.randi_range(0, best.size() - 1)]


## A fallen ally whose countdown is nearly out, if u has a revive it can pay for. Lowest count first.
static func _ally_to_rescue(state: BattleState, u: BattleUnit) -> BattleUnit:
	var can_revive := false
	for ability_id in u.abilities:
		var ab := state.ability(ability_id)
		if str(ab.get("kind")) == "revive" and state.ability_problem(u, ability_id) == "":
			can_revive = true
	if not can_revive:
		return null
	var pick: BattleUnit = null
	for o in state.units:
		if o.is_down() and not o.is_undead() and not u.is_enemy_of(o) and o.ko_turns <= RESCUE_AT:
			if pick == null or o.ko_turns < pick.ko_turns:
				pick = o
	return pick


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
		if str(ab.get("kind")) == "guard" and u.mp >= int(ab.get("mp_cost", 0)) and state.forecast(u, u, ability_id).hit > 0:
			return ability_id
	return ""


static func _foe_within(state: BattleState, u: BattleUnit, c: Vector2i, dist: int) -> bool:
	for o in state.units:
		if o.is_alive() and o.is_enemy_of(u) and Pathfinder.distance(c, o.cell) <= dist:
			return true
	return false
