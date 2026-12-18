@tool
class_name BattleState
extends RefCounted
## A battle's rules without nodes: units on a map, scripted damage rules, story events, the
## party inventory and a seeded RNG. The battle scene asks this what is legal, tells it what the
## player chose, and animates the result. Tests run whole battles through it headlessly.
##
## Battle files (res://battles/*.json) put a story on top of a map:
##   map        "res://maps/x.json"
##   objective  optional public victory text. Special unit survival is checked separately.
##   seed       RNG seed for combat rolls and a separate stream for tied AI routes
##   party      ["unit_id", ...] placed on the map's player spawns in order
##   inventory  {"item_id": count} shared by the party, used with the Item command
##   required_flags ["flag", ...] optional objectives that must be set before victory
##   rules      scripted damage, first match wins (see Combat.forecast and Combat.match_rule)
##   ai         {"save_for_last": ["unit_id"]} AI leaves these units until no one else who started
##              the battle on their side still stands
##              {"hold_back": {"unit_id": "flag"}} until the flag is set, that AI unit only guards
##              and revives allies about to perish (no attacks or heals)
##   events     [{"on": trigger, "do": [command, ...]}], each runs once
##              triggers: "start", "round:<n>" (every unit that started the battle has
##              finished n turns; knocked-out countdown turns count), "ko:<unit_id>",
##              "victory", "defeat"
##              commands: {"say": speaker, "text": "...", "mood": one of MOODS (the speaker's
##                        face, default "neutral")}, {"wait": seconds}, {"focus": unit}
##                        (scene only), {"steal": item, "from": unit, "by": unit},
##                        {"flee": unit}, {"arrive": unit_id, "cell": [x, z]}, {"flag": name}
##              unit refs: a unit id, or for "ko:" events "$attacker", "$victim" and "$enemy"
##              (the attacker if it was the victim's foe, else the victim's nearest standing foe,
##              so a friendly-fire knockout still has a culprit). Speakers can also be "tip" or
##              "narrator".

const COMMANDS: PackedStringArray = ["say", "wait", "focus", "steal", "flee", "arrive", "flag"]
const CONTEXT_REFS: PackedStringArray = ["$attacker", "$victim", "$enemy"]  # only in "ko:" events
const MOODS: PackedStringArray = ["neutral", "joy", "worry"]  # dialogue faces
const SELECTOR_KEYWORDS: PackedStringArray = ["any", "ally", "enemy"]
const NOWHERE := Vector2i(-1, -1)

var db: GameData
var map: BattleMap
var name := ""
var objective := ""
var units: Array[BattleUnit] = []
var rules: Array = []
var events: Array = []
var inventory := {}  # item id -> count
var save_for_last := PackedStringArray()
var hold_back := {}  # unit data id -> story flag that releases it
var flags := {}
var required_flags := PackedStringArray()
var rng := RandomNumberGenerator.new()
var ai_rng := RandomNumberGenerator.new()  # Break route ties independently of damage rolls.
var perished: Array[BattleUnit] = []
var fled: Array[BattleUnit] = []
var lost_items := PackedStringArray()  # equipment that perished with its owner
var stolen := PackedStringArray()
var _fired := {}  # event index -> true
var turns_taken := {}  # unit id -> turns finished, knocked-out countdown turns included
var _joined_late := {}  # unit ids that arrived mid-battle; rounds count the starting units
var _rounds_done := 0
var _order := 0


# --- setup -----------------------------------------------------------------

static func load_battle(path: String) -> Dictionary:
	var d: Variant = JsonUtil.load_file(path)
	return d if d is Dictionary else {}


## A scripted battle from a battle file's contents. Null if its map can't load.
static func from_battle(data: GameData, def: Dictionary, seed_override: int = -1) -> BattleState:
	var m := BattleMap.load_file(str(def.get("map", "")))
	if m == null:
		return null
	var st := BattleState.new()
	st.db = data
	st.map = m
	st.name = str(def.get("name", m.name))
	st.objective = str(def.get("objective", ""))
	st.rules = def.get("rules", [])
	st.events = def.get("events", [])
	st.required_flags = PackedStringArray(def.get("required_flags", []))
	var inv: Dictionary = def.get("inventory", {})
	for item_id in inv:
		st.inventory[str(item_id)] = int(inv[item_id])
	var ai: Dictionary = def.get("ai", {})
	st.save_for_last = PackedStringArray(ai.get("save_for_last", []))
	st.hold_back = ai.get("hold_back", {})
	st.rng.seed = seed_override if seed_override >= 0 else int(def.get("seed", 0))
	st.ai_rng.seed = st.rng.seed + 1
	st._spawn(PackedStringArray(def.get("party", [])))
	return st


## A plain skirmish on a map: player units from data/units.json in table order fill the spawns.
static func from_map(data: GameData, m: BattleMap, rng_seed: int = 0) -> BattleState:
	var st := BattleState.new()
	st.db = data
	st.map = m
	st.name = m.name
	st.rng.seed = rng_seed
	st.ai_rng.seed = rng_seed + 1
	var party := PackedStringArray()
	for id in data.table("units"):
		if data.table("units")[id].get("team") == "player":
			party.append(id)
	st._spawn(party)
	return st


func _spawn(party: PackedStringArray) -> void:
	for i in mini(party.size(), map.player_spawns.size()):
		add_unit(BattleUnit.from_data(db, party[i], _instance_id(party[i])), map.player_spawns[i])
	for e in map.enemies:
		var u := BattleUnit.from_data(db, e.unit, "%s_%d" % [e.unit, _count_data_id(e.unit) + 1])
		u.team = "enemy"
		add_unit(u, e.cell)
	for u in units:
		u.facing = facing_toward_foes(u)


func add_unit(u: BattleUnit, c: Vector2i) -> BattleUnit:
	u.cell = c
	u.order = _order
	_order += 1
	units.append(u)
	return u


func _count_data_id(data_id: String) -> int:
	return units.filter(func(o: BattleUnit) -> bool: return o.data_id == data_id).size()


func _instance_id(data_id: String) -> String:
	var n := _count_data_id(data_id)
	return data_id if n == 0 else "%s_%d" % [data_id, n + 1]


## Axis direction toward the middle of u's standing foes.
func facing_toward_foes(u: BattleUnit) -> Vector2i:
	var sum := Vector2.ZERO
	var n := 0
	for o in units:
		if o.is_alive() and o.is_enemy_of(u):
			sum += Vector2(o.cell)
			n += 1
	if n == 0:
		return u.facing
	var d := sum / n - Vector2(u.cell)
	if d.is_zero_approx():
		return u.facing
	return axis_toward(d)


static func axis_toward(d: Vector2) -> Vector2i:
	if absf(d.x) > absf(d.y):
		return Vector2i(1 if d.x > 0.0 else -1, 0)
	return Vector2i(0, 1 if d.y > 0.0 else -1)


# --- queries ---------------------------------------------------------------

func ability(ability_id: String) -> Dictionary:
	return db.get_record("abilities", ability_id)


func is_submerged(c: Vector2i) -> bool:
	return bool(db.get_record("terrain", map.terrain_at(c)).get("submerges", false))


## The standing or knocked-out unit on a cell, if any.
func unit_at(c: Vector2i) -> BattleUnit:
	for u in units:
		if u.on_field() and u.cell == c:
			return u
	return null


func find_unit(ref: String) -> BattleUnit:
	for u in units:
		if u.id == ref:
			return u
	for u in units:
		if u.data_id == ref and u.on_field():
			return u
	return null


## Every cell u could walk to, with path data. Allies may be crossed; standing foes block.
func full_reach(u: BattleUnit) -> Dictionary:
	var blocked := {}
	for o in units:
		if o.is_alive() and o.is_enemy_of(u):
			blocked[o.cell] = true
	var terrain := db.table("terrain")
	if u.move_pattern == "line":
		return Pathfinder.reachable_line(map, terrain, u.cell, u.move, u.jump, blocked)
	return Pathfinder.reachable(map, terrain, u.cell, u.move, u.jump, blocked)


## Cells u can end its move on: reachable and empty (knocked-out bodies take up a cell too).
func stop_cells(u: BattleUnit) -> Dictionary:
	var stops := full_reach(u)
	for o in units:
		if o != u and o.on_field():
			stops.erase(o.cell)
	return stops


func cells_in_range(from: Vector2i, ab: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if is_submerged(from):
		return out
	for c in map.cells():
		if Combat.in_range(map, from, c, ab):
			out.append(c)
	return out


## Whether u, standing at `from` (default: its own cell), may use the ability on target.
## Attacks can hit anyone standing in range, allies included: that's friendly fire.
## Heals, revives and guards only help u's own side.
func can_target(u: BattleUnit, target: BattleUnit, ab: Dictionary, from: Vector2i = NOWHERE) -> bool:
	var origin := u.cell if from == NOWHERE else from
	if target == null or not u.is_alive() or is_submerged(origin):
		return false
	if not Combat.in_range(map, origin, target.cell, ab):
		return false
	match str(ab.get("kind", "physical")):
		"revive":
			return target.is_down() and not u.is_enemy_of(target)
		"guard":
			return target.is_alive() and not u.is_enemy_of(target)
		"heal":
			return target.is_alive() and not u.is_enemy_of(target)
	return target.is_alive() and target != u


func forecast(u: BattleUnit, target: BattleUnit, ability_id: String) -> Dictionary:
	return Combat.forecast(map, u, target, ability(ability_id), rules)


## True while u's battle file holds it back (see the header) and its flag isn't set yet.
func held_back(u: BattleUnit) -> bool:
	return hold_back.has(u.data_id) and not flags.has(str(hold_back[u.data_id]))


## True while someone else from the starting roster of target's side still stands: the AI goes
## after them first. Units that joined mid-battle (a rescuer) don't shield target.
func saved_for_last(target: BattleUnit) -> bool:
	if not save_for_last.has(target.data_id):
		return false
	for o in units:
		if o != target and o.team == target.team and o.is_alive() and not save_for_last.has(o.data_id) and not _joined_late.has(o.id):
			return true
	return false


# --- menus -----------------------------------------------------------------

## u's command menu this turn: [{"id", "label", "enabled", "reason"}]. Skill and Shield only
## appear once the unit has learned something for them. Swap stays greyed out until the story
## unlocks it, and always for special characters.
func commands_for(u: BattleUnit, moved: bool, acted: bool) -> Array[Dictionary]:
	if not u.is_alive():
		return []
	if is_submerged(u.cell):
		if moved:
			return []
		return [_command("move", "Move", true, "")]
	var used := "Already acted this turn."
	var out: Array[Dictionary] = [
		_command("move", "Move", not moved, "Already moved this turn."),
		_command("attack", "Attack", not acted, used),
	]
	for menu in ["skill", "shield"]:
		if not u.menu_abilities(db, menu).is_empty():
			out.append(_command(menu, menu.capitalize(), not acted, used))
	out.append(_command("item", "Item", not acted, used))
	out.append(_command("swap", "Swap", false, "Special characters can't be swapped out." if u.special else "Unlocks later in the story."))
	out.append(_command("skip", "Skip", true, ""))
	return out


static func _command(id: String, label: String, enabled: bool, reason: String) -> Dictionary:
	return {"id": id, "label": label, "enabled": enabled, "reason": "" if enabled else reason}


## Entries for the Skill, Shield or Item submenu: [{"id", "label", "enabled", "reason",
## "ability", "description"}]. Items come from the party inventory and cost no MP.
func options_for(u: BattleUnit, menu: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not u.is_alive() or is_submerged(u.cell):
		return out
	if menu == "item":
		for item_id in inventory:
			var count := int(inventory[item_id])
			if count <= 0:
				continue
			var item := db.get_record("items", item_id)
			if item.get("slot") != "consumable":
				continue
			var ability_id := str(item.get("ability", ""))
			out.append({
				"id": item_id, "label": "%s ×%d" % [item.get("name", item_id), count],
				"enabled": ability_id != "", "reason": "" if ability_id != "" else "Can't be used in battle.",
				"ability": ability_id, "description": str(item.get("description", "")),
			})
		return out
	for ability_id in u.menu_abilities(db, menu):
		var ab := ability(ability_id)
		var cost := int(ab.get("mp_cost", 0))
		out.append({
			"id": ability_id, "label": str(ab.get("name", ability_id)) + (" (%d MP)" % cost if cost > 0 else ""),
			"enabled": u.mp >= cost, "reason": "" if u.mp >= cost else "Not enough MP.",
			"ability": ability_id, "description": str(ab.get("description", "")),
		})
	return out


## Which command menu an ability lives under for u.
func menu_of(u: BattleUnit, ability_id: String) -> String:
	if ability_id == u.attack:
		return "attack"
	return str(ability(ability_id).get("menu", "skill"))


# --- actions ---------------------------------------------------------------

func next_actor() -> BattleUnit:
	if outcome() != "":
		return null
	return TurnQueue.next_actor(units)


## The next `count` turns for the turn order panel.
func timeline(count: int = 9) -> Array[BattleUnit]:
	return TurnQueue.preview(units, count)


func begin_turn(u: BattleUnit) -> void:
	u.guarding = false


## Only a map direction can finish a standing unit's turn. Camera yaw never enters the rules.
func end_turn(u: BattleUnit, moved: bool, acted: bool, facing: Vector2i) -> bool:
	if u.is_alive():
		if not facing in BattleMap.DIRS:
			return false
		u.facing = facing
	TurnQueue.end_turn(u, moved, acted)
	_count_turn(u)
	return true


func _count_turn(u: BattleUnit) -> void:
	turns_taken[u.id] = int(turns_taken.get(u.id, 0)) + 1


## Full rounds so far: round n is done once every unit that started the battle, and still takes
## turns, has finished n turns.
func completed_rounds() -> int:
	var done := -1
	for u in units:
		if _joined_late.has(u.id) or not TurnQueue.takes_turns(u):
			continue
		var n := int(turns_taken.get(u.id, 0))
		done = n if done < 0 else mini(done, n)
	return maxi(done, 0)


## Event triggers for rounds that just finished ("round:1", "round:2", ...), each given once.
func round_triggers() -> PackedStringArray:
	var out := PackedStringArray()
	var done := completed_rounds()
	while _rounds_done < done:
		_rounds_done += 1
		out.append("round:%d" % _rounds_done)
	return out


## A knocked-out unit's turn: its countdown ticks and the turn ends. Returns true if it
## perished, which takes its equipment with it.
func tick_knockout(u: BattleUnit) -> bool:
	var gone := u.tick_knockout()
	if gone:
		perished.append(u)
		lost_items.append_array(u.equipment)
		u.equipment.clear()
	TurnQueue.end_turn(u, false, false)
	_count_turn(u)
	return gone


## Moves u along a path from full_reach(); it ends facing its last step.
func move_unit(u: BattleUnit, path: Array[Vector2i]) -> void:
	if path.size() >= 2:
		u.facing = path[path.size() - 1] - path[path.size() - 2]
	if path.size() > 0:
		u.cell = path[path.size() - 1]


## Invalid attempts consume nothing. A legal attempt spends the item or MP even if it fails.
func perform(u: BattleUnit, target: BattleUnit, ability_id: String, item_id: String = "") -> Dictionary:
	var ab := ability(ability_id).duplicate()
	var invalid := {"valid": false, "outcome": "invalid", "hit": false, "change": 0, "ko": false}
	if ab.is_empty() or not can_target(u, target, ab):
		return invalid
	if item_id != "":
		var item := db.get_record("items", item_id)
		if int(inventory.get(item_id, 0)) < 1 or item.get("slot") != "consumable" or item.get("ability", "") != ability_id:
			return invalid
		ab["mp_cost"] = 0
		var left := int(inventory.get(item_id, 0)) - 1
		if left > 0:
			inventory[item_id] = left
		else:
			inventory.erase(item_id)
	elif not u.abilities.has(ability_id) or u.mp < int(ab.get("mp_cost", 0)):
		return invalid
	if target.cell != u.cell:
		u.facing = axis_toward(Vector2(target.cell - u.cell))
	var f := Combat.forecast(map, u, target, ab, rules)
	var r := Combat.roll(f, rng)
	var out := {
		"valid": true, "outcome": r.outcome,
		"kind": f.kind, "hit": r.hit, "crit": r.crit, "amount": r.amount, "change": 0, "ko": false,
		"revived": false, "guard": false, "friendly": f.friendly, "note": f.note,
		"side": f.side,
	}
	if not r.hit:
		u.mp = maxi(0, u.mp - int(ab.get("mp_cost", 0)))
		return out
	match str(f.kind):
		"revive":
			u.mp = maxi(0, u.mp - int(ab.get("mp_cost", 0)))
			if target.is_down():
				target.revive(r.amount)
				out.revived = true
				out.change = target.hp
		"guard":
			u.mp = maxi(0, u.mp - int(ab.get("mp_cost", 0)))
			target.guarding = true
			out.guard = true
		_:
			out.change = Combat.apply(u, target, ab, r.amount)
			if f.kind != "heal" and target.hp <= 0 and target.state == BattleUnit.State.ACTIVE:
				target.knock_out()
				out.ko = true
	return out


## "victory", "defeat" or "" while the battle goes on. A special character perishing is a
## defeat even if others still stand.
func outcome() -> String:
	var player_in_battle := false
	var enemy_up := false
	for u in units:
		if u.team == "player" and u.special and u.state == BattleUnit.State.PERISHED:
			return "defeat"
		if u.team == "player":
			# A fallen hero still gets the full countdown, even as the last ally.
			if u.is_alive() or (u.special and u.is_down()):
				player_in_battle = true
		elif u.is_alive():
			enemy_up = true
	if not enemy_up:
		return "victory" if missing_objectives().is_empty() else "defeat"
	if not player_in_battle:
		return "defeat"
	return ""


func missing_objectives() -> PackedStringArray:
	var missing := PackedStringArray()
	for flag in required_flags:
		if not flags.get(flag, false):
			missing.append(flag)
	return missing


## Resolve the battle before the closing dialogue. Recovery never uses a turn or a skill.
func end_battle(result: String) -> Dictionary:
	var recovered := PackedStringArray()
	if result == "victory":
		for u in units:
			if u.team != "player":
				continue
			if u.is_down():
				recovered.append(u.display_name)
			u.restore_after_victory(db)
	var gone := PackedStringArray()
	for u in perished:
		gone.append(u.display_name)
	return {
		"result": result, "recovered": recovered, "perished": gone,
		"lost_items": lost_items, "stolen": stolen, "flags": PackedStringArray(flags.keys()),
	}


# --- story events ----------------------------------------------------------

## Events for a trigger that haven't run yet. Marks them as run.
func take_events(trigger: String) -> Array:
	var out := []
	for i in events.size():
		var ev: Variant = events[i]
		if not _fired.has(i) and ev is Dictionary and str(ev.get("on", "")) == trigger:
			_fired[i] = true
			out.append(ev)
	return out


## Runs the rules side of one event command and returns what happened, for the scene to show:
## {"type": "steal" | "flee" | "arrive" | "flag", ...}. say, wait and focus change nothing here.
## ctx: {"attacker": BattleUnit, "victim": BattleUnit} from the knockout that fired the event.
func apply_command(cmd: Dictionary, ctx: Dictionary = {}) -> Dictionary:
	if cmd.has("steal"):
		var item_id := str(cmd.steal)
		var from := resolve_unit(str(cmd.get("from", "$victim")), ctx)
		var by := resolve_unit(str(cmd.get("by", "$attacker")), ctx)
		return {"type": "steal", "ok": steal(item_id, from, by), "item": item_id, "from": from, "by": by}
	if cmd.has("flee"):
		var u := resolve_unit(str(cmd.flee), ctx)
		if u == null or not u.on_field():
			return {}
		var path := flee_path(u)
		u.state = BattleUnit.State.FLED
		fled.append(u)
		return {"type": "flee", "unit": u, "path": path}
	if cmd.has("arrive"):
		var c: Array = cmd.get("cell", [0, 0])
		return {"type": "arrive", "unit": arrive(str(cmd.arrive), Vector2i(int(c[0]), int(c[1])))}
	if cmd.has("flag"):
		flags[str(cmd.flag)] = true
		return {"type": "flag", "flag": str(cmd.flag)}
	return {}


## Context for "ko:<unit>" events. See the unit refs in the header.
func knockout_context(attacker: BattleUnit, victim: BattleUnit) -> Dictionary:
	var culprit: BattleUnit = attacker if attacker != null and attacker.is_alive() and attacker.is_enemy_of(victim) else null
	if culprit == null:
		var best := 1 << 30
		for o in units:
			if o.is_alive() and o.is_enemy_of(victim) and Pathfinder.distance(o.cell, victim.cell) < best:
				best = Pathfinder.distance(o.cell, victim.cell)
				culprit = o
	return {"attacker": attacker, "victim": victim, "enemy": culprit}


func resolve_unit(ref: String, ctx: Dictionary = {}) -> BattleUnit:
	if ref.begins_with("$"):
		var u: Variant = ctx.get(ref.substr(1))
		return u if u is BattleUnit else null
	return find_unit(ref)


## Display name for a "say" speaker. Units not on the field use their data name.
## Empty for "tip" and "narrator".
func speaker_name(ref: String, ctx: Dictionary = {}) -> String:
	var u := resolve_unit(ref, ctx)
	if u != null:
		return u.display_name
	return str(db.get_record("units", ref).get("name", ""))


func steal(item_id: String, from: BattleUnit, by: BattleUnit) -> bool:
	if from == null or by == null or not from.equipment.has(item_id):
		return false
	from.equipment.remove_at(from.equipment.find(item_id))
	from.refresh_stats(db)
	by.equipment.append(item_id)
	by.refresh_stats(db)
	stolen.append(item_id)
	return true


## The shortest way off the map for u: a path to the nearest edge cell it can reach.
## Just its own cell when it is boxed in.
func flee_path(u: BattleUnit) -> Array[Vector2i]:
	var blocked := {}
	for o in units:
		if o.is_alive() and o.is_enemy_of(u):
			blocked[o.cell] = true
	var reach := Pathfinder.reachable(map, db.table("terrain"), u.cell, 999, u.jump, blocked)
	var best := NOWHERE
	var best_cost := 1 << 30
	for c in reach:
		var taken := unit_at(c)
		if map.is_edge(c) and (taken == null or taken == u) and int(reach[c]["cost"]) < best_cost:
			best = c
			best_cost = int(reach[c]["cost"])
	if best == NOWHERE:
		return [u.cell]
	return Pathfinder.path_to(reach, best)


## A unit joins mid-battle at cell, or the nearest free walkable cell. It takes the next turn.
## A unit joins on c, or the nearest free cell, and acts next. Null if the map is full.
func arrive(unit_id: String, c: Vector2i) -> BattleUnit:
	var cell := free_cell_near(c)
	if cell == NOWHERE:
		return null
	var u := BattleUnit.from_data(db, unit_id, _instance_id(unit_id))
	add_unit(u, cell)
	_joined_late[u.id] = true
	u.facing = facing_toward_foes(u)
	var top := TurnQueue.READY
	for o in units:
		if o != u and TurnQueue.takes_turns(o):
			top = maxi(top, o.ct + 1)
	u.ct = top
	return u


## The walkable, empty cell nearest to c (c itself if free). NOWHERE if there is none.
func free_cell_near(c: Vector2i) -> Vector2i:
	if not map.in_bounds(c):
		return NOWHERE
	var terrain := db.table("terrain")
	var seen := {c: true}
	var queue: Array[Vector2i] = [c]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if map.in_bounds(cur) and terrain.get(map.terrain_at(cur), {}).get("walkable", true) and unit_at(cur) == null:
			return cur
		for dir in BattleMap.DIRS:
			var nxt: Vector2i = cur + dir
			if map.in_bounds(nxt) and not seen.has(nxt):
				seen[nxt] = true
				queue.append(nxt)
	return NOWHERE


# --- validation ------------------------------------------------------------

## Problems in a battle file. Empty means it is consistent with the data and its map.
static func validate_battle(data: GameData, def: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	if def.has("objective") and (not def.objective is String or def.objective.strip_edges().is_empty()):
		errors.append("objective must be nonempty text")
	var map_path := str(def.get("map", ""))
	var m: BattleMap = BattleMap.load_file(map_path) if FileAccess.file_exists(map_path) else null
	if m == null:
		errors.append("map '%s' not found" % map_path)
	else:
		for e in m.validate(data):
			errors.append("map: %s" % e)
	var party: Array = def.get("party", [])
	if party.is_empty():
		errors.append("party is empty")
	if m != null and party.size() > m.player_spawns.size():
		errors.append("party has %d units but the map has %d player spawns" % [party.size(), m.player_spawns.size()])
	for id in party:
		var rec := data.get_record("units", str(id))
		if rec.is_empty():
			errors.append("party: unknown unit '%s'" % id)
		elif rec.get("team") != "player":
			errors.append("party: '%s' is not on the player team" % id)
	var inv: Dictionary = def.get("inventory", {})
	for item_id in inv:
		if data.get_record("items", str(item_id)).is_empty():
			errors.append("inventory: unknown item '%s'" % item_id)
	var ai: Dictionary = def.get("ai", {})
	for id in ai.get("save_for_last", []):
		if data.get_record("units", str(id)).is_empty():
			errors.append("ai.save_for_last: unknown unit '%s'" % id)
	var set_flags := {}
	for ev in def.get("events", []):
		if ev.get("on", "") in ["victory", "defeat"]:
			continue
		for cmd in ev.get("do", []):
			if cmd.has("flag"):
				set_flags[str(cmd.flag)] = true
	var required: Variant = def.get("required_flags", [])
	if not required is Array:
		errors.append("required_flags must be an array of event flags")
	else:
		for flag in required:
			if not flag is String or flag.strip_edges() == "" or not set_flags.has(flag):
				errors.append("required_flags: no event sets '%s' before battle completion" % str(flag))
	var held: Dictionary = ai.get("hold_back", {})
	for id in held:
		if data.get_record("units", str(id)).is_empty():
			errors.append("ai.hold_back: unknown unit '%s'" % id)
		if not set_flags.has(str(held[id])):
			errors.append("ai.hold_back: no event sets flag '%s', so %s is never released" % [held[id], id])
	for r in def.get("rules", []):
		for key in ["attacker", "target"]:
			var sel := str(r.get(key, "any"))
			if not sel in SELECTOR_KEYWORDS and data.get_record("units", sel).is_empty() and data.get_record("jobs", sel).is_empty():
				errors.append("rules: %s '%s' is not a unit, a job, any, ally or enemy" % [key, sel])
		if r.has("wielding") and data.get_record("items", str(r.wielding)).is_empty():
			errors.append("rules: wielding unknown item '%s'" % r.wielding)
	for ev in def.get("events", []):
		errors.append_array(_validate_event(data, ev, m))
	return errors


## A unit reference in an event: a unit id, or $attacker, $victim or $enemy inside a "ko:" event.
static func _check_ref(data: GameData, on: String, what: String, ref: String) -> PackedStringArray:
	var errors := PackedStringArray()
	if ref.begins_with("$"):
		if not ref in CONTEXT_REFS:
			errors.append("event '%s': %s '%s' must be %s" % [on, what, ref, ", ".join(CONTEXT_REFS)])
		elif not on.begins_with("ko:"):
			errors.append("event '%s': %s '%s' only works in ko: events" % [on, what, ref])
	elif data.get_record("units", ref).is_empty():
		errors.append("event '%s': %s unknown unit '%s'" % [on, what, ref])
	return errors


static func _validate_event(data: GameData, ev: Dictionary, m: BattleMap) -> PackedStringArray:
	var errors := PackedStringArray()
	var on := str(ev.get("on", ""))
	if on.begins_with("ko:"):
		if data.get_record("units", on.trim_prefix("ko:")).is_empty():
			errors.append("event '%s': unknown unit" % on)
	elif on.begins_with("round:"):
		var n := on.trim_prefix("round:")
		if not n.is_valid_int() or int(n) < 1:
			errors.append("event '%s': round needs a number from 1 up" % on)
	elif not on in ["start", "victory", "defeat"]:
		errors.append("event '%s': trigger must be start, round:<n>, victory, defeat or ko:<unit>" % on)
	for cmd in ev.get("do", []):
		var keys: Array = cmd.keys().filter(func(k: Variant) -> bool: return str(k) in COMMANDS)
		if keys.size() != 1:
			errors.append("event '%s': each command needs exactly one of %s" % [on, ", ".join(COMMANDS)])
			continue
		match str(keys[0]):
			"say":
				var who := str(cmd.say)
				if who != "tip" and who != "narrator":
					errors.append_array(_check_ref(data, on, "say", who))
				if str(cmd.get("text", "")).strip_edges() == "":
					errors.append("event '%s': say needs text" % on)
				if not str(cmd.get("mood", "neutral")) in MOODS:
					errors.append("event '%s': say mood must be %s" % [on, ", ".join(MOODS)])
			"steal":
				if data.get_record("items", str(cmd.steal)).is_empty():
					errors.append("event '%s': steal unknown item '%s'" % [on, cmd.steal])
				errors.append_array(_check_ref(data, on, "steal from", str(cmd.get("from", "$victim"))))
				errors.append_array(_check_ref(data, on, "steal by", str(cmd.get("by", "$attacker"))))
			"flee", "focus":
				errors.append_array(_check_ref(data, on, str(keys[0]), str(cmd[keys[0]])))
			"wait":
				if not (cmd.wait is float or cmd.wait is int) or float(cmd.wait) < 0.0:
					errors.append("event '%s': wait needs a number of seconds" % on)
			"arrive":
				if data.get_record("units", str(cmd.arrive)).is_empty():
					errors.append("event '%s': arrive unknown unit '%s'" % [on, cmd.arrive])
				var c: Array = cmd.get("cell", [])
				if c.size() != 2 or (m != null and not m.in_bounds(Vector2i(int(c[0]), int(c[1])))):
					errors.append("event '%s': arrive needs a cell [x, z] on the map" % on)
	return errors
