@tool
class_name WorldTravel
extends RefCounted
## One journey. The chart, route preview and walking all use the same road vertices.
## Only finishing the next story event can expand the network. Passing through a
## settlement or winning a repeatable encounter never completes its story event.
## to_dict() and from_dict() hold what a save slot keeps (see SaveGame). Saving happens only
## between trips in a large town, so the walk and any pending encounter are never saved.

const OPENING := "res://battles/opening_ambush.json"
const START := "westhaven"
const SIZE := Vector2(1672, 941)  # pixels in the chart, before zoom
const WINS_PER_LEVEL := 3
const VERSION := 1  # the journey part of a save file
## Random road battles use these map sizes. Large and extra large maps are kept for special
## encounters and boss fights.
const ROAD_MAP_SIZES: PackedStringArray = ["small", "medium"]

var db: GameData
var party: Party
var completed := 0
var current := START  # most recent settlement, including intermediate stops
var position: Vector2
var steps: Array[Dictionary] = []
var encounter := {}  # held unchanged through a restart, until the result is accepted
var road_wins := 0
var rng := RandomNumberGenerator.new()
var playtime := 0  # whole seconds played before this session's clock started
var _clock := Time.get_ticks_msec()


func _init(data: GameData, world_seed: int = 1) -> void:
	db = data
	party = Party.load_start(db, OPENING)
	position = point(current)
	rng.seed = world_seed


func point(id: String) -> Vector2:
	var place := db.get_record("settlements", id)
	return Vector2(place.x, place.y)


func unlocked(event: String) -> bool:
	return event == "" or db.get_record("world_story", event).order <= completed


func kingdoms() -> PackedStringArray:
	var ids := PackedStringArray()
	for id: String in db.table("kingdoms"):
		if unlocked(db.get_record("kingdoms", id).after):
			ids.append(id)
	return ids


func settlements() -> PackedStringArray:
	var known := kingdoms()
	var ids := PackedStringArray()
	for id: String in db.table("settlements"):
		if db.get_record("settlements", id).kingdom in known:
			ids.append(id)
	return ids


func roads() -> PackedStringArray:
	var ids := PackedStringArray()
	for id: String in db.table("roads"):
		if unlocked(db.get_record("roads", id).after):
			ids.append(id)
	return ids


func next_event() -> Dictionary:
	for event: Dictionary in db.table("world_story").values():
		if event.order == completed + 1:
			return event
	return {}


func story_here() -> bool:
	return steps.is_empty() and encounter.is_empty() and next_event().get("place", "") == current


## The opening requires a victory. The following scenes finish when the player
## reads and confirms them at the right settlement, in order.
func complete_scene() -> bool:
	if completed == 0 or not story_here():
		return false
	completed += 1
	return true


## Endpoints are settlements. Interior vertices are [x, y] bends or [x, y, chance]
## battle spots. The position of a spot is the same in either direction.
func vertices(id: String) -> Array[Dictionary]:
	var road := db.get_record("roads", id)
	var points: Array[Dictionary] = [{"at": point(road.from), "place": road.from, "chance": 0, "road": id}]
	for v: Array in road.path:
		points.append({"at": Vector2(v[0], v[1]), "place": "", "chance": int(v[2]) if v.size() == 3 else 0, "road": id})
	points.append({"at": point(road.to), "place": road.to, "chance": 0, "road": id})
	return points


## Dijkstra by distance along the painted road, not by hops or encounter count.
## A stable iteration order breaks ties without consuming an encounter roll.
func route_to(target: String) -> Array[Dictionary]:
	var pending := settlements()
	if target == current or target not in pending:
		return []
	var edges := {}
	var lengths := {}
	for id in roads():
		var path := vertices(id)
		edges[id] = path
		var length := 0.0
		for i in range(1, path.size()):
			length += path[i - 1].at.distance_to(path[i].at)
		lengths[id] = length
	var distance := {current: 0.0}
	var previous := {}
	while not pending.is_empty():
		var best := ""
		for id in pending:
			if distance.get(id, INF) < distance.get(best, INF):
				best = id
		if best == "":
			return []
		if best == target:
			break
		pending.remove_at(pending.find(best))
		for id: String in edges:
			var path: Array = edges[id]
			var other: String = path.back().place if path.front().place == best else path.front().place
			if other not in pending or (path.front().place != best and path.back().place != best):
				continue
			var cost: float = distance[best] + lengths[id]
			if cost < distance.get(other, INF):
				distance[other] = cost
				previous[other] = id
	var result: Array[Dictionary] = []
	while target != current:
		var part: Array[Dictionary] = edges[previous[target]]
		if part.front().place == target:
			part.reverse()
		target = part.pop_front().place
		part.append_array(result)
		result = part
	return result


func depart(target: String) -> bool:
	if not steps.is_empty() or not encounter.is_empty():
		return false
	steps = route_to(target)
	return not steps.is_empty()


## Consume before rolling. Returning from a battle resumes at the next bend. A fight picks one
## of the road's battles at random; a road with a single battle uses no extra roll.
func reach_vertex(rolls: RandomNumberGenerator) -> void:
	if steps.is_empty() or not encounter.is_empty():
		return
	var step: Dictionary = steps.pop_front()
	position = step.at
	if step.place != "":
		current = step.place
	elif step.chance > 0 and rolls.randi_range(1, 100) <= step.chance:
		var road := db.get_record("roads", step.road)
		var choices: Array = road.battles
		if choices.is_empty():
			return
		var pick: String = choices[rolls.randi_range(0, choices.size() - 1) if choices.size() > 1 else 0]
		var battle := db.get_record("road_battles", pick)
		encounter = {
			"name": "%s · %s" % [road.name, battle.name], "map": battle.map, "seed": rolls.randi(),
			"enemies": battle.enemies, "rewards": battle.rewards, "chests": [{"loot": battle.chest}],
		}


## Why the party can't save right now, or "" when it can. Only large towns keep records.
func save_problem() -> String:
	if not steps.is_empty() or not encounter.is_empty():
		return "You can't save while traveling."
	if not db.get_record("settlements", current).get("major", false):
		return "You can only save in a large town."
	return ""


## Seconds played on this journey, counting menus and battles.
func playtime_seconds() -> int:
	return playtime + int((Time.get_ticks_msec() - _clock) / 1000.0)


func make_battle() -> BattleState:
	if completed == 0 and story_here():
		return BattleState.from_battle(db, BattleState.load_battle(OPENING), rng.seed)
	if encounter.is_empty():
		return null
	return BattleState.from_battle(db, encounter, -1, party)


## Road wins count toward a party level separately from job progress.
func level_up_on_win() -> bool:
	return not encounter.is_empty() and (road_wins + 1) % WINS_PER_LEVEL == 0


## BattleState has already rolled loot and restored survivors. Commit only on
## accepting the result so a replay cannot duplicate spoils or change the roster.
func accept_result(state: BattleState, summary: Dictionary) -> void:
	var opening := completed == 0
	if not opening and encounter.is_empty():
		return
	var level_up := level_up_on_win()
	encounter = {}
	if summary.result != "victory":
		steps.clear()
		position = point(current)
		return
	if opening:
		completed += 1
	else:
		road_wins += 1
	party.inventory.assign(state.inventory)
	for lost in state.perished:
		if lost.team == "player":
			party.perish(lost.data_id)
	for member in party.members:
		var u := state.find_unit(member.unit_id)
		if u == null:
			continue
		for slot: String in member.gear.keys():
			if member.gear[slot] not in u.equipment:
				member.gear.erase(slot)
		if level_up and not u.ai_controlled:
			member.level = mini(member.level + 1, Party.MAX_LEVEL)
	party.award_jp(summary.jp)


# --- saving ----------------------------------------------------------------

## RNG values are text: JSON numbers are doubles and would round 64-bit states.
func to_dict() -> Dictionary:
	return {
		"version": VERSION, "completed": completed, "current": current, "road_wins": road_wins,
		"seed": str(rng.seed), "state": str(rng.state), "playtime": playtime_seconds(), "party": party.to_dict(),
	}


## A journey from to_dict() output, often parsed back from JSON. Null when validate_dict() finds
## problems, so a bad save never half-loads. The seed is restored before the state it resets.
static func from_dict(data: GameData, saved: Variant) -> WorldTravel:
	if not validate_dict(data, saved).is_empty():
		return null
	var w := WorldTravel.new(data)
	w.completed = int(saved.completed)
	w.current = saved.current
	w.position = w.point(w.current)
	w.road_wins = int(saved.road_wins)
	w.playtime = int(saved.playtime)
	w.rng.seed = String(saved.seed).to_int()
	w.rng.state = String(saved.state).to_int()
	w.party = Party.from_dict(data, saved.party)
	return w


## Why saved data can't load as a journey. Empty means from_dict() accepts it.
static func validate_dict(data: GameData, saved: Variant) -> PackedStringArray:
	if not saved is Dictionary:
		return PackedStringArray(["journey: expected an object"])
	var errors := PackedStringArray()
	var version: Variant = saved.get("version")
	if not _whole(version) or version < 1:
		errors.append("journey.version: expected a whole number")
	elif version > VERSION:
		errors.append("journey.version %d is newer than this game reads (%d)" % [version, VERSION])
	var done: Variant = saved.get("completed")
	if not _whole(done) or done < 0 or done > data.table("world_story").size():
		errors.append("journey.completed: expected a story position from 0 to %d" % data.table("world_story").size())
		done = 0
	var place: Variant = saved.get("current")
	var town := data.get_record("settlements", str(place)) if place is String else {}
	if town.is_empty():
		errors.append("journey.current: unknown settlement '%s'" % [place])
	else:
		var gate: String = data.get_record("kingdoms", town.kingdom).get("after", "")
		if gate != "" and data.get_record("world_story", gate).order > done:
			errors.append("journey.current: %s isn't visible yet" % place)
		if done == 0 and place != START:
			errors.append("journey.current: the journey starts at %s" % START)
	for key: String in ["road_wins", "playtime"]:
		if not _whole(saved.get(key)) or saved.get(key) < 0:
			errors.append("journey.%s: expected a whole number from 0 up" % key)
	for key: String in ["seed", "state"]:
		if not saved.get(key) is String or not String(saved.get(key)).is_valid_int():
			errors.append("journey.%s: expected a whole number as text" % key)
	for e in Party.validate_dict(data, saved.get("party")):
		errors.append("journey.party: " + e)
	return errors


## JSON numbers load as floats, so 3.0 counts as whole.
static func _whole(v: Variant) -> bool:
	return v is int or (v is float and is_finite(v) and v == floorf(v))


## Called after GameData's field types and references pass.
static func problems(data: GameData) -> PackedStringArray:
	var errors := PackedStringArray()
	var orders := {}
	var quarters := {}
	for id: String in data.table("kingdoms"):
		var quarter: String = data.get_record("kingdoms", id).quarter
		if quarters.has(quarter):
			errors.append("kingdoms.%s: two rulers in %s" % [id, quarter])
		quarters[quarter] = id
	for id: String in data.table("world_story"):
		var n: float = data.get_record("world_story", id).order
		if n < 1 or n > data.table("world_story").size() or n != int(n) or orders.has(int(n)):
			errors.append("world_story.%s: need unique consecutive orders starting at 1" % id)
		orders[int(n)] = id
	for table in ["settlements", "kingdoms"]:
		for id: String in data.table(table):
			var rec := data.get_record(table, id)
			if not Rect2(Vector2.ZERO, SIZE).has_point(Vector2(rec.x, rec.y)):
				errors.append("%s.%s: outside the world chart" % [table, id])
	for id: String in data.table("road_battles"):
		var battle := data.get_record("road_battles", id)
		if not FileAccess.file_exists(battle.map):
			errors.append("road_battles.%s: missing map" % id)
			continue
		var map := BattleMap.load_file(battle.map)
		if map == null or battle.enemies.is_empty() or battle.enemies.size() > map.enemies.size():
			errors.append("road_battles.%s: enemy group must fit the map" % id)
		elif map.size not in ROAD_MAP_SIZES:
			errors.append("road_battles.%s: random battles need a small or medium map, not %s" % [id, map.size if map.size != "" else "an unclassed one"])
		for unit: String in battle.enemies:
			if data.get_record("units", unit).team != "enemy":
				errors.append("road_battles.%s: %s is not an enemy" % [id, unit])
	for id: String in data.table("roads"):
		var road := data.get_record("roads", id)
		if road.from == road.to:
			errors.append("roads.%s: need distinct endpoints" % id)
		if road.battles.is_empty():
			errors.append("roads.%s: needs a road battle" % id)
		for place: String in [road.from, road.to]:
			var kingdom := data.get_record("kingdoms", data.get_record("settlements", place).kingdom)
			if kingdom.after != "" and data.get_record("world_story", kingdom.after).order > data.get_record("world_story", road.after).order:
				errors.append("roads.%s: opens before %s is visible" % [id, place])
		var spots := 0
		for v: Variant in road.path:
			if not v is Array or v.size() not in [2, 3] or not v.all(func(n: Variant) -> bool: return n is float or n is int):
				errors.append("roads.%s: expected [x, y] or [x, y, chance]" % id)
				continue
			if not Rect2(Vector2.ZERO, SIZE).has_point(Vector2(v[0], v[1])):
				errors.append("roads.%s: outside the world chart" % id)
			if v.size() == 3:
				spots += 1
				if v[2] < 1 or v[2] > 100 or v[2] != int(v[2]):
					errors.append("roads.%s: expected a whole chance from 1 to 100" % id)
		if spots == 0:
			errors.append("roads.%s: needs a battle spot" % id)
	if errors.is_empty() and not orders.is_empty():
		_check_progression(data, orders, errors)
	return errors


## Check for circular gates such as a court opening its own only access road.
static func _check_progression(data: GameData, orders: Dictionary, errors: PackedStringArray) -> void:
	var start := data.get_record("settlements", START)
	if start.is_empty() or data.get_record("kingdoms", start.kingdom).after != "":
		errors.append("settlements.%s: missing or hidden starting settlement" % START)
	var open := {START: []}
	var reached := {START: true}
	for i in range(1, orders.size() + 1):
		var event := data.get_record("world_story", orders[i])
		if not reached.has(event.place):
			errors.append("world_story.%s: no road to %s before this event" % [orders[i], event.place])
		for road: Dictionary in data.table("roads").values():
			if road.after == orders[i]:
				open.get_or_add(road.from, []).append(road.to)
				open.get_or_add(road.to, []).append(road.from)
		var queue := reached.keys()
		while not queue.is_empty():
			for other: String in open[queue.pop_back()]:
				if not reached.has(other):
					reached[other] = true
					queue.append(other)
	for place: String in data.table("settlements"):
		if not reached.has(place):
			errors.append("settlements.%s: never reachable" % place)
