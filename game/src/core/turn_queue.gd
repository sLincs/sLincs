@tool
class_name TurnQueue
extends RefCounted
## Charge-time turn order: every tick each living unit gains its speed in CT.
## A unit acts when it reaches READY. Acting spends CT, so fast units act more often.
## Knocked-out units keep charging: each of their turns ticks the knockout countdown.

const READY := 100
const COST_BASE := 60
const COST_MOVED := 20
const COST_ACTED := 20
const COST_KNOCKED_OUT := COST_BASE + COST_MOVED + COST_ACTED  # countdown turns come at a full turn's pace
const MAX_TICKS := 10000


## Advances time until someone is ready and returns them. Null if nobody can act.
static func next_actor(units: Array) -> BattleUnit:
	var alive := units.filter(func(u: BattleUnit) -> bool: return takes_turns(u))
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
	if u.is_down():
		cost = COST_KNOCKED_OUT
	u.ct = maxi(0, u.ct - cost)


## The next `count` turns, assuming every turn costs a full move + act. Does not change units.
## can_perish false: knocked-out units keep their place (their countdown stops at 1).
static func preview(units: Array, count: int, can_perish: bool = true) -> Array[BattleUnit]:
	var sims: Array = []
	for u in units:
		if takes_turns(u):
			sims.append({"unit": u, "ct": u.ct, "left": u.ko_turns if u.is_down() and can_perish else -1})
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
		var next: Dictionary = ready[0]
		out.append(next.unit)
		next.ct -= COST_KNOCKED_OUT if next.unit.is_down() else COST_BASE + COST_MOVED + COST_ACTED
		if next.left > 0:
			next.left -= 1
			if next.left == 0:
				sims.erase(next)  # that countdown turn is the one it perishes on
				if sims.is_empty():
					break
	return out


## Standing units act; knocked-out units count down. Perished and fled units are out.
static func takes_turns(u: BattleUnit) -> bool:
	return u.is_alive() or u.is_down()


static func _before(a: BattleUnit, b: BattleUnit) -> bool:
	if a.ct != b.ct:
		return a.ct > b.ct
	return a.order < b.order
