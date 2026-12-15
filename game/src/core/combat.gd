@tool
class_name Combat
extends RefCounted
## Damage and range rules. Deterministic on purpose so balance is testable.
## Add hit chance / crits on top of compute() later, behind a seeded RNG.

const HEIGHT_BONUS_PER_STEP := 0.1
const MAX_HEIGHT_BONUS := 0.3
const FACING_MULT := {"front": 1.0, "side": 1.25, "back": 1.5}
const OFFENSE_SCALE := 2.0
const HEAL_SCALE := 1.5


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
	var dist := Pathfinder.distance(from, to)
	if dist < int(ability.get("min_range", 1)) or dist > int(ability.get("range", 1)):
		return false
	return absi(map.height_at(from) - map.height_at(to)) <= int(ability.get("vertical", 99))


## Damage (positive) or healing amount for an ability.
## height_diff = attacker height - defender height. side = "front" | "side" | "back".
static func compute(attacker: BattleUnit, defender: BattleUnit, ability: Dictionary, height_diff: int = 0, side: String = "front") -> int:
	var kind := str(ability.get("kind", "physical"))
	var power := float(ability.get("power", 1.0))
	if kind == "heal":
		return maxi(1, roundi(attacker.mag * power * HEAL_SCALE))
	var physical := kind == "physical"
	var offense := attacker.atk if physical else attacker.mag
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
	var before := defender.hp
	if str(ability.get("kind", "")) == "heal":
		defender.hp = mini(defender.max_hp, defender.hp + amount)
	else:
		defender.hp = maxi(0, defender.hp - amount)
	return defender.hp - before
