@tool
class_name Combat
extends RefCounted
## Damage and range rules. compute() is the deterministic stat formula.
## forecast() adds hit chance, damage spread and critical hits from a battle's scripted
## rules (battles/*.json "rules"); roll() resolves a forecast with a seeded RNG.

const HEIGHT_BONUS_PER_STEP := 0.1
const MAX_HEIGHT_BONUS := 0.3
const FACING_MULT := {"front": 1.0, "side": 1.25, "back": 1.5}
const DEFENSE_MULT := {"front": 1.0, "side": 0.75, "back": 0.5}
const OFFENSE_SCALE := 2.0
const HEAL_SCALE := 1.5
const MAX_DODGE := 80  # no attack is dodged more often than this
const PROTECT_MULT := 2.0 / 3.0  # Protect (physical) and Shell (magical) damage
const PATH_CLEARANCE := 2  # height steps a throw clears above the straight line between tile tops


## Which side of the defender an attack from attacker_cell lands on.
static func facing_side(attacker_cell: Vector2i, defender_cell: Vector2i, defender_facing: Vector2i) -> String:
	var d := attacker_cell - defender_cell
	if d == Vector2i.ZERO:
		return "front"
	var dir := Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
	if dir == defender_facing:
		return "front"
	if dir == -defender_facing:
		return "back"
	return "side"


static func in_range(map: BattleMap, from: Vector2i, to: Vector2i, ability: Dictionary) -> bool:
	if not map.in_bounds(from) or not map.in_bounds(to):
		return false
	var dist := Pathfinder.distance(from, to)
	if dist < int(ability.get("min_range", 1)) or dist > int(ability.get("range", 1)):
		return false
	return absi(map.height_at(from) - map.height_at(to)) <= int(ability.get("vertical", 99))


## Whether a throw from one tile reaches another unblocked: no tree or rock (unwalkable terrain)
## and no ground rising more than PATH_CLEARANCE steps above the straight line between the two
## tile tops. Units and gaps in the map don't block. Abilities with `clear_path` check this.
static func clear_path(map: BattleMap, terrain_db: Dictionary, from: Vector2i, to: Vector2i) -> bool:
	var samples := Pathfinder.distance(from, to) * 4
	var h_from := float(map.height_at(from))
	var h_to := float(map.height_at(to))
	for i in range(1, samples):
		var t := float(i) / samples
		var p := Vector2(from).lerp(Vector2(to), t)
		var c := Vector2i(roundi(p.x), roundi(p.y))
		if c == from or c == to or not map.in_bounds(c):
			continue
		if not terrain_db.get(map.terrain_at(c), {}).get("walkable", true):
			return false
		if map.height_at(c) > lerpf(h_from, h_to, t) + PATH_CLEARANCE:
			return false
	return true


## Keep the original formula, but turn healing and revival into damage on undead.
## Only items set restore_hp. A zero there means the potion restores MP alone.
static func effect_kind(target: BattleUnit, ability: Dictionary) -> String:
	var kind := str(ability.get("kind", "physical"))
	if kind in ["heal", "revive"] and target.is_undead():
		if not ability.has("restore_hp") or int(ability.restore_hp) > 0:
			return "harm"
	return kind


## Damage (positive) or healing amount for an ability.
## height_diff = attacker height - defender height. side = "front" | "side" | "back".
## An "offense" entry in the ability replaces the attacker's ATK or MAG (a thrown weapon).
## A restorative item's fixed HP replaces the skill formula, including zero for MP-only potions.
static func compute(attacker: BattleUnit, defender: BattleUnit, ability: Dictionary, height_diff: int = 0, side: String = "front") -> int:
	var kind := str(ability.get("kind", "physical"))
	if ability.has("restore_hp"):
		return int(ability.restore_hp)
	if kind == "revive":
		return maxi(1, roundi(defender.max_hp * float(ability.get("power", 0.5))))
	var power := float(ability.get("power", 1.0))
	if kind == "heal":
		return maxi(1, roundi(attacker.mag * power * HEAL_SCALE))
	var physical := kind == "physical"
	var offense := int(ability.get("offense", attacker.atk if physical else attacker.mag))
	var defense := defender.def if physical else defender.res
	var base := offense * power * OFFENSE_SCALE - defense
	var height_mult := 1.0 + clampf(height_diff * HEIGHT_BONUS_PER_STEP, -MAX_HEIGHT_BONUS, MAX_HEIGHT_BONUS)
	var facing_mult: float = FACING_MULT.get(side, 1.0) if physical else 1.0
	return maxi(1, roundi(base * height_mult * facing_mult))


static func compute_on_map(map: BattleMap, attacker: BattleUnit, defender: BattleUnit, ability: Dictionary) -> int:
	var dh := map.height_at(attacker.cell) - map.height_at(defender.cell)
	return compute(attacker, defender, ability, dh, facing_side(attacker.cell, defender.cell, defender.facing))


## Applies the result and returns the signed HP change (negative = damage).
static func apply(attacker: BattleUnit, defender: BattleUnit, ability: Dictionary, amount: int) -> int:
	attacker.mp = maxi(0, attacker.mp - int(ability.get("mp_cost", 0)))
	return change_hp(defender, amount, effect_kind(defender, ability) == "heal")


## Heals or hurts by amount, kept between 0 and max HP. Returns the signed HP change.
static func change_hp(defender: BattleUnit, amount: int, heal: bool) -> int:
	var before := defender.hp
	if heal:
		defender.hp = mini(defender.max_hp, defender.hp + amount)
	else:
		defender.hp = maxi(0, defender.hp - amount)
	return defender.hp - before


## Percent chance target dodges ability from attacker on that side. Only attacks that can be
## dodged (a `dodge` above 0) qualify: the ability's dodge plus target's EVA minus attacker's ACC,
## then cut for side and back attacks, capped at MAX_DODGE. Spells and heals with 0 stay at 0.
static func dodge_chance(attacker: BattleUnit, target: BattleUnit, ability: Dictionary, side: String = "front") -> int:
	var base := int(ability.get("dodge", 0))
	if base <= 0:
		return 0
	var chance := maxi(0, base + target.eva - attacker.acc)
	return mini(MAX_DODGE, roundi(chance * float(DEFENSE_MULT[side])))


## What an ability will do to a target, before any dice: the numbers the HUD shows and the AI scores.
## rules: scripted damage rules from a battle file; the first matching rule wins. A rule can set
## "hit" (0-100), "pct" ([min, max] damage as % of the target's max HP), "crit" (chance 0-100),
## "crit_pct" and a "note" for the forecast. An ordinary hit always stays below crit_pct's amount.
## Without a rule, damage comes from compute().
static func forecast(map: BattleMap, attacker: BattleUnit, target: BattleUnit, ability: Dictionary, rules: Array = []) -> Dictionary:
	var kind := effect_kind(target, ability)
	var side := facing_side(attacker.cell, target.cell, target.facing)
	var f := {
		"kind": kind, "hit": 100, "min": 0, "max": 0, "crit": 0, "crit_amount": 0, "note": "",
		"side": side, "restore_mp": 0,
		"friendly": attacker != target and not attacker.is_enemy_of(target),
	}
	# One mutually exclusive percentage per outcome. The remainder is a successful hit.
	for outcome in GameData.FAILED_OUTCOMES:
		var chance := int(ability.get(outcome, 0))
		if outcome == "dodge":
			chance = dodge_chance(attacker, target, ability, side)
		elif outcome == "block":
			chance = roundi(chance * float(DEFENSE_MULT[side]))
		f[outcome] = clampi(chance, 0, f.hit)
		f.hit -= f[outcome]
	match kind:
		"heal", "revive", "harm":
			f["min"] = compute(attacker, target, ability)
			if kind == "harm":
				f.note = "Healing and revival damage the undead."
			else:
				f.restore_mp = int(ability.get("restore_mp", 0))
		"guard", "steal", "status":
			pass
		_:
			f["min"] = compute_on_map(map, attacker, target, ability)
			var rule := match_rule(rules, attacker, target)
			if not rule.is_empty():
				if rule.has("hit"):
					# A scripted hit rate is final, including guaranteed misses in the ambush.
					f.hit = clampi(int(rule.hit), 0, 100)
					for outcome in GameData.FAILED_OUTCOMES:
						f[outcome] = 100 - f.hit if outcome == "miss" else 0
				var pct: Array = rule.get("pct", [])
				if pct.size() > 0:
					f["min"] = percent_of(target.max_hp, float(pct[0]))
					f["max"] = percent_of(target.max_hp, float(pct[pct.size() - 1]))
				f.crit = clampi(int(rule.get("crit", 0)), 0, 100)
				if rule.has("crit_pct"):
					f.crit_amount = percent_of(target.max_hp, float(rule.crit_pct))
					if f.crit_amount > f["min"]:  # rounding must not let an ordinary hit equal a critical
						f["max"] = mini(int(f["max"]), f.crit_amount - 1)
				f.note = str(rule.get("note", ""))
	f["max"] = maxi(int(f["max"]), int(f["min"]))
	if f.crit > 0 and f.crit_amount <= 0:
		f.crit_amount = f["max"]
	if target.guarding and (kind == "physical" or kind == "magical"):
		for k in ["min", "max", "crit_amount"]:
			if int(f[k]) > 0:
				f[k] = maxi(1, floori(float(f[k]) / 2.0))
	var shield_status := {"physical": "protect", "magical": "shell"}
	if shield_status.has(kind) and target.statuses.has(shield_status[kind]):
		for k in ["min", "max", "crit_amount"]:
			if int(f[k]) > 0:
				f[k] = maxi(1, floori(float(f[k]) * PROTECT_MULT))
	var status := str(ability.get("status", ""))
	f["status"] = status
	f["status_chance"] = 0
	if status != "" and not (status in BattleUnit.HARMFUL_STATUSES and target.statuses.has("ward")):
		f.status_chance = clampi(int(ability.get("status_chance", 100)), 0, 100)
	if status != "":
		var line := "%s %d%%" % [status.capitalize(), f.status_chance]
		f.note = line if f.note == "" else "%s · %s" % [f.note, line]
	return f


## Roll one outcome, then critical and damage only on success. Certain results use no RNG.
static func roll(f: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var hit_chance := int(f.get("hit", 100))
	if hit_chance < 100:
		var die := 0
		for outcome in GameData.FAILED_OUTCOMES:
			var chance := int(f.get(outcome, 100 - hit_chance if outcome == "miss" else 0))
			if chance == 0:
				continue
			if die == 0:
				die = 1 if chance == 100 else rng.randi_range(1, 100)
			if die <= chance:
				return {"outcome": outcome, "hit": false, "crit": false, "amount": 0}
			die -= chance
	var crit_chance := int(f.get("crit", 0))
	var crit := crit_chance >= 100 or (crit_chance > 0 and rng.randi_range(1, 100) <= crit_chance)
	var amount := int(f.get("min", 0))
	if crit:
		amount = int(f.crit_amount)
	elif int(f["max"]) > amount:
		amount = rng.randi_range(amount, int(f["max"]))
	return {"outcome": "hit", "hit": true, "crit": crit, "amount": amount}


## Chance (0.0-1.0) that a forecast knocks out a target that has `hp` left.
static func ko_chance(f: Dictionary, hp: int) -> float:
	if not str(f.get("kind", "physical")) in ["physical", "magical", "harm"]:
		return 0.0
	var lo := int(f.get("min", 0))
	var hi := int(f["max"])
	var normal := clampf(float(hi - maxi(lo, hp) + 1) / float(hi - lo + 1), 0.0, 1.0)
	var crit := float(f.get("crit", 0)) / 100.0
	var crit_ko := 1.0 if int(f.get("crit_amount", 0)) >= hp else 0.0
	return float(f.get("hit", 100)) / 100.0 * (crit * crit_ko + (1.0 - crit) * normal)


## The first rule whose "attacker" and "target" selectors match. Selectors: a unit id from
## data/units.json, a job id, "any", or (target only) "ally" / "enemy" relative to the attacker.
## An optional "wielding" item id also requires the attacker to have that item equipped.
static func match_rule(rules: Array, attacker: BattleUnit, target: BattleUnit) -> Dictionary:
	for r in rules:
		if not r is Dictionary:
			continue
		if r.has("wielding") and not attacker.equipment.has(str(r.wielding)):
			continue
		if _selects(str(r.get("attacker", "any")), attacker, null) and _selects(str(r.get("target", "any")), target, attacker):
			return r
	return {}


static func percent_of(max_hp: int, pct: float) -> int:
	return maxi(1, roundi(max_hp * pct / 100.0))


static func _selects(selector: String, u: BattleUnit, relative_to: BattleUnit) -> bool:
	match selector:
		"any":
			return true
		"ally":
			return relative_to != null and u != relative_to and not u.is_enemy_of(relative_to)
		"enemy":
			return relative_to != null and u.is_enemy_of(relative_to)
	return selector == u.data_id or selector == u.job
