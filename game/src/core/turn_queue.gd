@tool
class_name TurnQueue
extends RefCounted
## Charge-time turn order: every tick each living unit gains its speed in CT.
## A unit acts when it reaches READY. Acting spends CT, so fast units act more often.

const READY := 100
const COST_BASE := 60
const COST_MOVED := 20
const COST_ACTED := 20
const MAX_TICKS := 10000


## Advances time until someone is ready and returns them. Null if nobody can act.
static func next_actor(units: Array) -> BattleUnit:
	var alive := units.filter(func(u: BattleUnit) -> bool: return u.is_alive())
	if alive.is_empty():
		return null
	for _tick in MAX_TICKS:
		var ready := alive.filter(func(u: BattleUnit) -> bool: return u.ct >= READY)
		if not ready.is_empty():
			ready.sort_custom(_before)
			return ready[0]
		for u in alive:
			u.ct += u.spd
	return null


static func end_turn(u: BattleUnit, moved: bool, acted: bool) -> void:
	var cost := COST_BASE + (COST_MOVED if moved else 0) + (COST_ACTED if acted else 0)
	u.ct = maxi(0, u.ct - cost)


## The next `count` turns, assuming every turn costs a full move + act. Does not change units.
static func preview(units: Array, count: int) -> Array[BattleUnit]:
	var sims: Array = []
	for u in units:
		if u.is_alive():
			sims.append({"unit": u, "ct": u.ct})
	var out: Array[BattleUnit] = []
	if sims.is_empty():
		return out
	var guard := 0
	while out.size() < count and guard < MAX_TICKS:
		guard += 1
		var ready := sims.filter(func(s: Dictionary) -> bool: return s.ct >= READY)
		if ready.is_empty():
			for s in sims:
				s.ct += s.unit.spd
			continue
		ready.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.ct > b.ct if a.ct != b.ct else a.unit.order < b.unit.order)
		out.append(ready[0].unit)
		ready[0].ct -= COST_BASE + COST_MOVED + COST_ACTED
	return out


static func _before(a: BattleUnit, b: BattleUnit) -> bool:
	if a.ct != b.ct:
		return a.ct > b.ct
	return a.order < b.order
