class_name TestCase
extends RefCounted
## Base for tests. Write methods named test_*; use check()/check_eq().

var failures := PackedStringArray()


func check(condition: bool, message: String = "check failed") -> void:
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if actual != expected:
		failures.append("%sexpected %s, got %s" % [message + ": " if message != "" else "", expected, actual])


## Flat map helper: rows of heights as strings, e.g. ["000", "010"].
func make_map(rows: PackedStringArray, terrain_rows: PackedStringArray = []) -> BattleMap:
	var m := BattleMap.create(rows[0].length(), rows.size())
	for z in rows.size():
		for x in rows[z].length():
			m.set_height(Vector2i(x, z), rows[z][x].to_int())
			if terrain_rows.size() > z:
				m.set_terrain(Vector2i(x, z), terrain_rows[z][x])
	return m


func make_unit(stats: Dictionary = {}) -> BattleUnit:
	var u := BattleUnit.new()
	u.max_hp = 50
	u.hp = 50
	u.atk = 10
	u.def = 5
	u.mag = 10
	u.res = 5
	u.spd = 6
	for k in stats:
		u.set(k, stats[k])
	return u


## A battle on a test map with the real content tables. Add units with place().
func make_state(rows: PackedStringArray, terrain_rows: PackedStringArray = []) -> BattleState:
	return BattleState.from_map(GameData.load_all(), make_map(rows, terrain_rows))


## A unit from data/units.json placed on a cell (team overrides its data team).
func place(st: BattleState, unit_id: String, c: Vector2i, team: String = "") -> BattleUnit:
	var u := BattleUnit.from_data(st.db, unit_id, "%s_%d" % [unit_id, st.units.size()])
	if team != "":
		u.team = team
	return st.add_unit(u, c)


## Runs the rules side of every event for a trigger, as the battle scene would.
func run_events(st: BattleState, trigger: String, ctx: Dictionary = {}) -> void:
	for ev in st.take_events(trigger):
		for cmd in ev.get("do", []):
			st.apply_command(cmd, ctx)


## Plays a battle to the end with the AI on both sides. player_policy: "ai" (autoplay),
## "skip" (the party never acts), "wander" (the party moves at random and never attacks) or
## "flee" (the party runs from the nearest foe and never attacks).
## Returns {"result", "turns", "ko_order": [unit ids], "log": [lines], "summary"}.
func simulate(st: BattleState, player_policy: String = "ai", max_turns: int = 400) -> Dictionary:
	var ko_order: Array[String] = []
	var lines: Array[String] = []
	var wander := RandomNumberGenerator.new()
	wander.seed = st.rng.seed + 99
	run_events(st, "start")
	var turns := 0
	var result := ""
	while turns < max_turns:
		for trigger in st.round_triggers():
			run_events(st, trigger)
		result = st.outcome()
		if result != "":
			break
		turns += 1
		var u := st.next_actor()
		if u.is_down():
			if st.tick_knockout(u):
				lines.append("%s perished" % u.id)
			continue
		if not st.begin_turn(u):
			st.end_turn(u, false, false, u.facing)
			continue
		var plan: Dictionary
		if u.team == "player" and not u.ai_controlled and player_policy != "ai" and not u.statuses.has("charm"):
			plan = {"cell": u.cell, "ability": "", "target": null}
			if player_policy == "wander":
				var stops := st.stop_cells(u).keys()
				plan.cell = stops[wander.randi_range(0, stops.size() - 1)]
			elif player_policy == "flee":
				plan.cell = _farthest_from_foes(st, u)
		else:
			plan = BattleAI.plan(st, u)
		var moved: bool = plan.cell != u.cell
		if moved:
			st.move_unit(u, Pathfinder.path_to(st.full_reach(u), plan.cell))
		var acted := false
		if plan.target != null:
			var target: BattleUnit = plan.target
			var out := st.perform(u, target, plan.ability)
			acted = true
			check(out.valid, "AI picked an illegal action for %s" % u.id)
			lines.append("%s %s -> %s %s" % [u.id, plan.ability, target.id, out.change if out.hit else out.outcome])
			if out.ko:
				ko_order.append(target.data_id)
				run_events(st, "ko:" + target.data_id, st.knockout_context(u, target))
				# A finishing blow closes combat before another facing choice or round event.
				result = st.outcome()
				if result != "":
					break
		st.end_turn(u, moved, acted, st.facing_toward_foes(u))
	if result == "":
		result = "draw"
	var summary := st.end_battle(result)
	run_events(st, result)
	return {"result": result, "turns": turns, "ko_order": ko_order, "log": lines, "summary": summary}


func _farthest_from_foes(st: BattleState, u: BattleUnit) -> Vector2i:
	var best := u.cell
	var best_dist := -1
	for c in st.stop_cells(u):
		var dist := 1 << 20
		for o in st.units:
			if o.is_alive() and o.is_enemy_of(u):
				dist = mini(dist, Pathfinder.distance(c, o.cell))
		if dist > best_dist:
			best_dist = dist
			best = c
	return best


static func ids(entries: Array) -> Array:
	return entries.map(func(e: Dictionary) -> String: return e.id)
