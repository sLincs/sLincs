@tool
class_name BattleState
extends RefCounted
## A battle's rules without nodes: units on a map, scripted damage rules, story events, the
## party inventory, things to pick up and seeded RNGs. The battle scene asks this what is legal,
## tells it what the player chose, and animates the result. Tests run whole battles through it
## headlessly.
##
## Battle files (res://battles/*.json) put a story on top of a map:
##   map        "res://maps/x.json"
##   objective  optional public victory text. Special unit survival is checked separately.
##   seed       RNG seed for combat rolls and a separate stream for tied AI routes
##   party      ["unit_id", ...] placed on the map's player spawns in order
##   inventory  {"item_id": count} shared by the party, used with Item and Throw Item
##   chests     [{"loot": "loot_id", "cell": [x, z]}] treasure chests. Without a cell a chest lands
##              on a random free tile (seeded), so every seed scatters them differently.
##   lucky      optional loot id for one hidden lucky tile. Omit or leave empty for none.
##   rewards    ["loot_id", ...] each rolled once when the battle is won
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
##              commands: {"say": speaker, "text": "...", "mood": one of MOODS (how the
##                        speaker's portrait acts the line, default "neutral"; see DialogEmotes in
##                        src/battle/dialog_emotes.gd)}, {"wait": seconds}, {"focus": unit}
##                        (scene only), {"steal": item, "from": unit, "by": unit},
##                        {"flee": unit}, {"arrive": unit_id, "cell": [x, z]}, {"flag": name}
##              unit refs: a unit id, or for "ko:" events "$attacker", "$victim" and "$enemy"
##              (the attacker if it was the victim's foe, else the victim's nearest standing foe,
##              so a friendly-fire knockout still has a culprit). Speakers can also be "tip" or
##              "narrator".
##
## Pickups: a unit that perishes leaves a floating gem holding its unit's `loot` table. Gems,
## chests and the lucky tile wait on their tiles without blocking anyone. A party member who walks
## over or onto one picks it up: its table rolls once with loot_rng and any item joins the
## inventory at once. Enemies walk past them.

const COMMANDS: PackedStringArray = ["say", "wait", "focus", "steal", "flee", "arrive", "flag"]
const CONTEXT_REFS: PackedStringArray = ["$attacker", "$victim", "$enemy"]  # only in "ko:" events
## Dialogue moods, each a portrait emote in src/battle/dialog_emotes.gd.
const MOODS: PackedStringArray = [
	"neutral", "calm", "serious", "determined", "confident", "proud", "smug", "thinking", "curious",
	"joy", "laugh", "excited", "cheer", "relieved", "warm", "wink", "taunt", "cackle", "evil_laugh",
	"worry", "sad", "cry", "pleading", "embarrassed", "ashamed", "nervous", "scared", "pain",
	"exhausted", "weak", "sleepy", "sigh",
	"annoyed", "angry", "furious", "menace", "disgust", "shout",
	"surprised", "shocked", "confused", "skeptical", "dizzy",
	"nod", "shake", "shrug", "whisper", "bow", "look_around",
]
const SELECTOR_KEYWORDS: PackedStringArray = ["any", "ally", "enemy"]
const NOWHERE := Vector2i(-1, -1)
const ITEM_COMMANDS: PackedStringArray = ["item", "throw"]  # battle commands a passive unlocks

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
var loot_rng := RandomNumberGenerator.new()  # Place chests and roll loot apart from combat rolls.
var appearance_rng := RandomNumberGenerator.new()  # Neither combat nor loot depends on appearances.
var pickups: Array[Dictionary] = []  # {"id", "kind": "gem" | "chest" | "lucky", "cell", "loot", "from", "team"}
var rewards := PackedStringArray()  # loot tables rolled on victory
var found := PackedStringArray()  # item ids the party picked up during this battle
var perished: Array[BattleUnit] = []
var fled: Array[BattleUnit] = []
var lost_items := PackedStringArray()  # equipment that perished with its owner
var stolen := PackedStringArray()
var _fired := {}  # event index -> true
var turns_taken := {}  # unit id -> turns finished, knocked-out countdown turns included
var _joined_late := {}  # unit ids that arrived mid-battle; rounds count the starting units
var _rounds_done := 0
var _order := 0
var _pickup_count := 0


# --- setup -----------------------------------------------------------------

static func load_battle(path: String) -> Dictionary:
	var d: Variant = JsonUtil.load_file(path)
	return d if d is Dictionary else {}


## A scripted battle from a battle file's contents. Null if its map can't load.
static func from_battle(data: GameData, def: Dictionary, seed_override: int = -1, travelers: Party = null) -> BattleState:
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
	var inv: Dictionary = travelers.inventory if travelers != null else def.get("inventory", {})
	for item_id in inv:
		st.inventory[str(item_id)] = int(inv[item_id])
	var ai: Dictionary = def.get("ai", {})
	st.save_for_last = PackedStringArray(ai.get("save_for_last", []))
	st.hold_back = ai.get("hold_back", {})
	st.rewards = PackedStringArray(def.get("rewards", []))
	st.rng.seed = seed_override if seed_override >= 0 else int(def.get("seed", 0))
	st.ai_rng.seed = st.rng.seed + 1
	st.loot_rng.seed = st.rng.seed + 2
	# Road battles keep the terrain and spawn positions but field smaller patrols.
	if travelers != null and def.has("enemies"):
		m.enemies.resize(def.enemies.size())
		for i in m.enemies.size():
			m.enemies[i].unit = def.enemies[i]
	st._spawn(PackedStringArray(def.get("party", [])), travelers)
	st._place_pickups(def.get("chests", []), str(def.get("lucky", "")))
	return st


## A plain skirmish on a map: player units from data/units.json in table order fill the spawns.
static func from_map(data: GameData, m: BattleMap, rng_seed: int = 0) -> BattleState:
	var st := BattleState.new()
	st.db = data
	st.map = m
	st.name = m.name
	st.rng.seed = rng_seed
	st.ai_rng.seed = rng_seed + 1
	st.loot_rng.seed = rng_seed + 2
	var party := PackedStringArray()
	for id in data.table("units"):
		if data.table("units")[id].get("team") == "player":
			party.append(id)
	st._spawn(party)
	return st


func _spawn(party: PackedStringArray, travelers: Party = null) -> void:
	appearance_rng.seed = rng.seed + 3
	if travelers != null:
		for i in mini(travelers.members.size(), map.player_spawns.size()):
			add_unit(travelers.battle_unit(db, travelers.members[i]), map.player_spawns[i])
	else:
		for i in mini(party.size(), map.player_spawns.size()):
			add_unit(BattleUnit.from_data(db, party[i], _instance_id(party[i])), map.player_spawns[i])
	for e in map.enemies:
		var u := BattleUnit.from_data(db, e.unit, "%s_%d" % [e.unit, _count_data_id(e.unit) + 1])
		u.team = "enemy"
		add_unit(u, e.cell)
	for u in units:
		u.facing = facing_toward_foes(u)


## Chests and the lucky tile go on free tiles. A chest without a cell, and the lucky tile, pick
## theirs with the loot RNG, so combat rolls stay the same.
func _place_pickups(chests: Array, lucky: String) -> void:
	for chest: Variant in chests:
		if not chest is Dictionary:
			continue
		var c: Variant = chest.get("cell")
		var cell := Vector2i(int(c[0]), int(c[1])) if c is Array and c.size() == 2 else random_free_cell()
		if cell != NOWHERE:
			add_pickup("chest", cell, str(chest.get("loot", "")))
	if lucky != "":
		var cell := random_free_cell()
		if cell != NOWHERE:
			add_pickup("lucky", cell, lucky)


## Puts a gem, chest or lucky tile on a cell. A gem names who left it (`from`) and their team.
func add_pickup(kind: String, c: Vector2i, loot: String, from: String = "", team: String = "") -> Dictionary:
	_pickup_count += 1
	var p := {"id": _pickup_count, "kind": kind, "cell": c, "loot": loot, "from": from, "team": team}
	pickups.append(p)
	return p


## A random walkable, dry tile with no unit, player spawn or pickup on it. NOWHERE if none is left.
func random_free_cell() -> Vector2i:
	var terrain := db.table("terrain")
	var options: Array[Vector2i] = []
	for c in map.cells():
		if not terrain.get(map.terrain_at(c), {}).get("walkable", true) or is_submerged(c):
			continue
		if unit_at(c) == null and not c in map.player_spawns and pickups_at(c).is_empty():
			options.append(c)
	if options.is_empty():
		return NOWHERE
	return options[loot_rng.randi_range(0, options.size() - 1)]


func add_unit(u: BattleUnit, c: Vector2i) -> BattleUnit:
	# Both map spawns and later story arrivals come through here.
	if u.team == "enemy" and u.gender != "none":
		u.gender = "female" if appearance_rng.randi_range(0, 1) else "male"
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


## Ground paths can cross allies. Flight can cross any intervening cell.
func full_reach(u: BattleUnit) -> Dictionary:
	var terrain := db.table("terrain")
	if u.move_pattern == "fly":
		return Pathfinder.reachable_flight(map, terrain, u.cell, u.move)
	var blocked := {}
	for o in units:
		if o.is_alive() and o.is_enemy_of(u):
			blocked[o.cell] = true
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
	# Only the square around `from` can be in range (Combat.in_range). Rows, then columns, like map.cells().
	var r := int(ab.get("range", 1))
	for z in range(maxi(0, from.y - r), mini(map.depth, from.y + r + 1)):
		for x in range(maxi(0, from.x - r), mini(map.width, from.x + r + 1)):
			if in_reach(from, Vector2i(x, z), ab):
				out.append(Vector2i(x, z))
	return out


## Range and height limits from one tile to another, plus a clear throw for abilities with
## `clear_path` (Combat.clear_path).
func in_reach(from: Vector2i, to: Vector2i, ab: Dictionary) -> bool:
	if not Combat.in_range(map, from, to, ab):
		return false
	return not bool(ab.get("clear_path", false)) or Combat.clear_path(map, db.table("terrain"), from, to)


## A challenge ends early if the caster falls, flees or is no longer an enemy.
func taunt_target(u: BattleUnit) -> BattleUnit:
	if not u.statuses.has("taunt"):
		return null
	var caster := find_unit(u.taunted_by)
	if caster != null and caster.is_alive() and u.is_enemy_of(caster):
		return caster
	return null


func _clear_broken_taunts() -> void:
	for u in units:
		if u.statuses.has("taunt") and taunt_target(u) == null:
			u.clear_taunt()


## A taunted unit can move or wait, but only attacks against the caster are legal.
func _obeys_taunt(u: BattleUnit, t: BattleUnit, ab: Dictionary) -> bool:
	var caster := taunt_target(u)
	return caster == null or (t == caster and Combat.effect_kind(t, ab) in ["physical", "magical", "harm"])


## Whether u, standing at `from` (default: its own cell), may use the ability on target.
## Attacks can hit anyone standing in range, allies included: that's friendly fire.
## Healing and revival target standing undead on either side for damage.
func can_target(u: BattleUnit, target: BattleUnit, ab: Dictionary, from: Vector2i = NOWHERE) -> bool:
	var origin := u.cell if from == NOWHERE else from
	if target == null or not u.is_alive() or is_submerged(origin):
		return false
	if not in_reach(origin, target.cell, ab):
		return false
	return affects(u, target, ab)


## Whether ab would act on t, wherever t stands: the targeting rules of can_target() without the
## reach. An area ability touches every unit in its area that this allows. Steal needs a foe
## wearing something.
func affects(u: BattleUnit, t: BattleUnit, ab: Dictionary) -> bool:
	if not _obeys_taunt(u, t, ab):
		return false
	match Combat.effect_kind(t, ab):
		"harm":
			return t.is_alive()
		"revive":
			return t.is_down() and not u.is_enemy_of(t)
		"guard", "heal":
			return t.is_alive() and not u.is_enemy_of(t)
		"steal":
			return t.is_alive() and u.is_enemy_of(t) and not t.equipment.is_empty()
		"status":
			if ab.get("status") == "taunt":
				return t.is_alive() and u.is_enemy_of(t)
			if str(ab.get("target", "enemy")) == "ally":
				return t.is_alive() and not u.is_enemy_of(t)
	return t.is_alive() and t != u


## Tiles within radius of center (Manhattan distance), center first, then ring by ring.
## While taunted, even a splash is confined to the caster's tile.
func area_cells(center: Vector2i, radius: int, user: BattleUnit = null) -> Array[Vector2i]:
	var out: Array[Vector2i] = [center]
	if user != null and taunt_target(user) != null:
		return out
	for dist in range(1, radius + 1):
		for c in map.cells():
			if Pathfinder.distance(c, center) == dist:
				out.append(c)
	return out


## Everyone an ability aimed at target would touch: target first, then the others in its `area`
## that affects() allows, ring by ring. Attacks hit allies in the area too (friendly fire), never
## the user.
func ability_targets(u: BattleUnit, target: BattleUnit, ab: Dictionary) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = [target]
	for c in area_cells(target.cell, int(ab.get("area", 0)), u).slice(1):
		var t := unit_at(c)
		if t != null and t != u and affects(u, t, ab):
			out.append(t)
	return out


func _taunt_problem(u: BattleUnit, ab: Dictionary) -> String:
	var caster := taunt_target(u)
	if caster != null and not _obeys_taunt(u, caster, ab):
		return "Taunted. Attack %s." % caster.display_name
	return ""


## Why u cannot use ability_id right now, or "" if available.
func ability_problem(u: BattleUnit, ability_id: String) -> String:
	var ab := ability(ability_id)
	if u.mp < int(ab.get("mp_cost", 0)):
		return "Not enough MP."
	if ab.get("needs_free_hand", false) and u.hands_full(db):
		return "Needs a free hand."
	return _taunt_problem(u, ab)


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
## appear once the unit has learned something for them, Item and Throw Item once its job has taught
## them (a passive with that `command`). Swap stays greyed out until the story unlocks it, and
## always for special characters.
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
	for command in ITEM_COMMANDS:
		var learned := u.command_ability(db, command)
		if learned != "":
			out.append(_command(command, str(ability(learned).get("name", command.capitalize())), not acted, used))
	out.append(_command("swap", "Swap", false, "Special characters can't be swapped out." if u.special else "Unlocks later in the story."))
	out.append(_command("skip", "Skip", true, ""))
	return out


static func _command(id: String, label: String, enabled: bool, reason: String) -> Dictionary:
	return {"id": id, "label": label, "enabled": enabled, "reason": "" if enabled else reason}


## Entries for the Skill, Shield, Item or Throw Item submenu: [{"id", "label", "enabled", "reason",
## "ability", "description"}]. Item lists potions. Throw Item lists everything the party can
## throw (Items.fits_command). Items cost no MP.
func options_for(u: BattleUnit, menu: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not u.is_alive() or is_submerged(u.cell):
		return out
	if menu in ITEM_COMMANDS:
		if u.command_ability(db, menu) == "":
			return out
		for item_id in inventory:
			var count := int(inventory[item_id])
			var item := db.get_record("items", item_id)
			if count <= 0 or not Items.fits_command(item, menu):
				continue
			var reason := Items.command_problem(item, menu)
			if reason == "" and u.statuses.has("taunt"):
				reason = _taunt_problem(u, item_effect(u, item_id, menu))
			out.append({
				"id": item_id, "label": "%s ×%d" % [item.get("name", item_id), count],
				"enabled": reason == "", "reason": reason,
				"ability": str(item.get("ability", "")), "description": str(item.get("description", "")),
			})
		return out
	for ability_id in u.menu_abilities(db, menu):
		var ab := ability(ability_id)
		var cost := int(ab.get("mp_cost", 0))
		var problem := ability_problem(u, ability_id)
		out.append({
			"id": ability_id, "label": str(ab.get("name", ability_id)) + (" (%d MP)" % cost if cost > 0 else ""),
			"enabled": problem == "", "reason": problem,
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


## Starts u's turn: the shield comes down and statuses except Taunt tick. False when u sleeps or
## is stopped: the turn passes without acting (end it with end_turn, nothing moved or done).
func begin_turn(u: BattleUnit) -> bool:
	u.guarding = false
	var skip := u.skips_turns()
	u.tick_statuses(db)
	_clear_broken_taunts()
	return not skip


## Only a map direction can finish a standing unit's turn. Camera yaw never enters the rules.
func end_turn(u: BattleUnit, moved: bool, acted: bool, facing: Vector2i) -> bool:
	if u.is_alive():
		if not facing in BattleMap.DIRS:
			return false
		u.facing = facing
	if u.statuses.has("taunt"):
		u.statuses.taunt -= 1
		if u.statuses.taunt <= 0:
			u.clear_taunt()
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
## perished, which takes its equipment with it. The body leaves a gem on its tile.
func tick_knockout(u: BattleUnit) -> bool:
	var gone := u.tick_knockout()
	if gone:
		perished.append(u)
		lost_items.append_array(u.equipment)
		u.equipment.clear()
		add_pickup("gem", u.cell, str(db.get_record("units", u.data_id).get("loot", "")), u.display_name, u.team)
	TurnQueue.end_turn(u, false, false)
	_count_turn(u)
	return gone


## Moves u along a path from full_reach(); it ends facing its last step. A party member touches
## every tile it walks over or onto and picks up what lies there (see pick_up). Returns what it
## found, in path order.
func move_unit(u: BattleUnit, path: Array[Vector2i]) -> Array[Dictionary]:
	if path.size() >= 2:
		u.facing = axis_toward(Vector2(path[-1] - path[-2]))
	if path.size() > 0:
		u.cell = path[path.size() - 1]
	var picked: Array[Dictionary] = []
	for i in range(1, path.size()):
		picked.append_array(pick_up(u, path[i]))
	return picked


## Pickups on a tile: gems and chests in sight, the lucky tile hidden until someone finds it.
func pickups_at(c: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in pickups:
		if p.cell == c:
			out.append(p)
	return out


## u touches tile c. A party member picks up every gem, chest or lucky tile there: each rolls its
## loot table once, leaves the field, and any item joins the inventory. Enemies leave them be.
## Returns [{"unit", "pickup", "item"}], "item" "" when nothing turned up.
func pick_up(u: BattleUnit, c: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if u.team != "player":
		return out
	for p in pickups_at(c):
		pickups.erase(p)
		var item := Loot.roll(db, str(p.loot), loot_rng)
		if item != "":
			_add_item(item)
			found.append(item)
		out.append({"unit": u, "pickup": p, "item": item})
	return out


func _add_item(item_id: String) -> void:
	inventory[item_id] = int(inventory.get(item_id, 0)) + 1


func _take_item(item_id: String) -> void:
	var left := int(inventory.get(item_id, 0)) - 1
	if left > 0:
		inventory[item_id] = left
	else:
		inventory.erase(item_id)


## Invalid attempts consume nothing. A legal attempt spends the MP even if it fails. Returns the
## target's _resolve() result plus "results" (one per unit touched, target first: see
## ability_targets), "drain" (HP life steal gave back to u) and "stole" (the item a steal took).
func perform(u: BattleUnit, target: BattleUnit, ability_id: String) -> Dictionary:
	var ab := ability(ability_id)
	var invalid := {"valid": false, "outcome": "invalid", "hit": false, "change": 0, "ko": false, "results": []}
	if ab.is_empty() or not can_target(u, target, ab):
		return invalid
	if not u.abilities.has(ability_id) or ability_problem(u, ability_id) != "":
		return invalid
	if target.cell != u.cell:
		u.facing = axis_toward(Vector2(target.cell - u.cell))
	var forecasts: Array[Dictionary] = []
	for t in ability_targets(u, target, ab):
		forecasts.append({"unit": t, "forecast": Combat.forecast(map, u, t, ab, rules)})
	u.mp = maxi(0, u.mp - int(ab.get("mp_cost", 0)))
	var results: Array[Dictionary] = []
	var dealt := 0
	for e in forecasts:
		var res := _resolve(e.unit, e.forecast)
		res["status"] = ""
		var chance := int(e.forecast.status_chance)
		if res.hit and chance > 0 and e.unit.is_alive() and (chance >= 100 or rng.randi_range(1, 100) <= chance):
			if e.unit.add_status(db, str(ab.status), int(ab.get("status_turns", 3)), u.id):
				res.status = str(ab.status)
		results.append(res)
		if str(res.kind) in ["physical", "magical", "harm"]:
			dealt -= int(res.change)
	_clear_broken_taunts()
	var out: Dictionary = results[0].duplicate()
	out["results"] = results
	out["drain"] = 0
	out["stole"] = ""
	var steal_pct := int(ab.get("life_steal", 0))
	if steal_pct > 0 and dealt > 0 and u.is_alive():
		out.drain = Combat.change_hp(u, floori(dealt * steal_pct / 100.0), true)
	if str(out.kind) == "steal" and out.hit:
		out.stole = _steal_from(target, u)
	return out


## A successful steal: one item target wears, picked with the battle's RNG. A player's thief puts
## it in the party stash; anyone else carries it off as if the story stole it (steal()).
func _steal_from(target: BattleUnit, by: BattleUnit) -> String:
	if target.equipment.is_empty():
		return ""
	var item_id := target.equipment[rng.randi_range(0, target.equipment.size() - 1)]
	if by.team != "player":
		steal(item_id, target, by)
		return item_id
	target.equipment.remove_at(target.equipment.find(item_id))
	target.refresh_stats(db)
	_add_item(item_id)
	return item_id


## Rolls a forecast against target and applies it: {"valid", "unit", "outcome", "kind", "hit",
## "crit", "amount", "change" (signed HP change), "mp_change", "ko", "revived", "guard", "friendly", "note",
## "side"}.
func _resolve(target: BattleUnit, f: Dictionary) -> Dictionary:
	var r := Combat.roll(f, rng)
	var out := {
		"valid": true, "unit": target, "outcome": r.outcome,
		"kind": f.kind, "hit": r.hit, "crit": r.crit, "amount": r.amount, "change": 0, "ko": false,
		"revived": false, "guard": false, "friendly": f.friendly, "note": f.note,
		"side": f.side, "mp_change": 0,
	}
	if not r.hit:
		return out
	if f.restore_mp > 0:
		out.mp_change = mini(f.restore_mp, target.max_mp - target.mp)
		target.mp += out.mp_change
	match str(f.kind):
		"revive":
			if target.is_down():
				target.revive(r.amount)
				out.revived = true
				out.change = target.hp
		"guard":
			target.guarding = true
			out.guard = true
		"steal", "status":
			pass  # perform() takes the item or adds the status
		_:
			out.change = Combat.change_hp(target, r.amount, f.kind == "heal")
			if out.change < 0:
				target.shake_off(db)
			if f.kind != "heal" and target.hp <= 0 and target.state == BattleUnit.State.ACTIVE:
				target.knock_out()
				out.ko = true
	return out


# --- items -----------------------------------------------------------------

## Tiles u can aim an item at with a command ("item" or "throw"): the range and height limit of the
## passive that taught it, from u's tile. A throw also needs a clear path (Combat.clear_path).
func item_cells(u: BattleUnit, command: String) -> Array[Vector2i]:
	var learned := u.command_ability(db, command)
	if learned == "" or not u.is_alive():
		return []
	return cells_in_range(u.cell, ability(learned))


## Tiles an item covers aimed at center: the center, then every tile within its `area` (Manhattan
## distance). A potion's area of 1 adds the tiles north, south, east and west of the target.
func item_area(center: Vector2i, item_id: String, user: BattleUnit = null) -> Array[Vector2i]:
	return area_cells(center, int(db.get_record("items", item_id).get("area", 0)), user)


## The ability an item acts with, at no MP cost. A potion or flask uses its own `ability`. A
## thrown weapon or throwing item without one hits as if the thrower wielded it: physical, with
## the Throw Item passive's power and outcome chances. Empty when the item can't act this way.
func item_effect(u: BattleUnit, item_id: String, command: String) -> Dictionary:
	var item := db.get_record("items", item_id)
	var learned := u.command_ability(db, command)
	if learned == "" or Items.command_problem(item, command) != "":
		return {}
	var effect_id := str(item.get("ability", ""))
	var ab := ability(effect_id if effect_id != "" else learned).duplicate()
	if ab.is_empty():
		return {}
	if effect_id == "":
		ab["kind"] = "physical"
		ab["offense"] = thrown_offense(u, item)
	elif ab.kind in ["heal", "revive"]:
		# Keep the effect's outcome chances, but the bottle supplies the amounts.
		ab["restore_hp"] = int(item.restore_hp)
		ab["restore_mp"] = int(item.restore_mp)
	ab["mp_cost"] = 0
	return ab


## ATK for a thrown weapon: the thrower's ATK with the thrown item's ATK in place of the weapon
## they wield.
func thrown_offense(u: BattleUnit, item: Dictionary) -> int:
	var atk := u.atk + int(item.get("atk", 0))
	for worn_id in u.equipment:
		var worn := db.get_record("items", worn_id)
		if worn.get("slot") == "weapon":
			atk -= int(worn.get("atk", 0))
	return maxi(0, atk)


## Items affect either side. Only a revival that still raises its target touches a fallen unit.
static func item_touches(ab: Dictionary, t: BattleUnit) -> bool:
	return t.is_down() if Combat.effect_kind(t, ab) == "revive" else t.is_alive()


## The units an item aimed at center would touch, in item_area order.
func item_targets(u: BattleUnit, center: Vector2i, item_id: String, command: String) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	var ab := item_effect(u, item_id, command)
	if ab.is_empty():
		return out
	for c in item_area(center, item_id, u):
		var t := unit_at(c)
		if t != null and item_touches(ab, t) and _obeys_taunt(u, t, ab):
			out.append(t)
	return out


## Whether u may use (command "item") or throw (command "throw") one item_id at the unit on
## center: u stands on dry land and has learned the command, the party owns the item, center
## holds a unit within reach, and the item would touch someone.
func can_use_item(u: BattleUnit, center: Vector2i, item_id: String, command: String) -> bool:
	if not u.is_alive() or is_submerged(u.cell) or int(inventory.get(item_id, 0)) < 1:
		return false
	var learned := u.command_ability(db, command)
	if learned == "" or unit_at(center) == null or not in_reach(u.cell, center, ability(learned)):
		return false
	return not item_targets(u, center, item_id, command).is_empty()


## [{"unit", "forecast"}] for everyone the item would touch. Empty when it can't be used there.
func forecast_item(u: BattleUnit, center: Vector2i, item_id: String, command: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not can_use_item(u, center, item_id, command):
		return out
	var ab := item_effect(u, item_id, command)
	for t in item_targets(u, center, item_id, command):
		out.append({"unit": t, "forecast": Combat.forecast(map, u, t, ab, rules)})
	return out


## Uses or throws one item_id at the unit on center. Invalid attempts change nothing. A legal one
## uses up the item even if every roll fails. Each touched unit rolls on its own, in item_area
## order. Returns {"valid", "item", "command", "center", "results": [one _resolve() per unit]}.
func use_item(u: BattleUnit, center: Vector2i, item_id: String, command: String) -> Dictionary:
	var entries := forecast_item(u, center, item_id, command)
	if entries.is_empty():
		return {"valid": false, "results": []}
	_take_item(item_id)
	if center != u.cell:
		u.facing = axis_toward(Vector2(center - u.cell))
	var results: Array[Dictionary] = []
	for e in entries:
		results.append(_resolve(e.unit, e.forecast))
	_clear_broken_taunts()
	return {"valid": true, "item": item_id, "command": command, "center": center, "results": results}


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


## Resolve the battle before the closing dialogue. Recovery never uses a turn or a skill. A
## victory rolls each reward table once ("spoils") and gives every party member still on the field
## JP in the job they fought as ("jp": [{"unit", "name", "job", "jp"}], for Party.award_jp). Guests
## under AI control earn none. "found" lists what the party picked up.
func end_battle(result: String) -> Dictionary:
	var recovered := PackedStringArray()
	var spoils := PackedStringArray()
	var jp: Array[Dictionary] = []
	if result == "victory":
		for u in units:
			if u.team != "player":
				continue
			if u.is_down():
				recovered.append(u.display_name)
			u.restore_after_victory(db)
			if u.on_field() and not u.ai_controlled:
				jp.append({"unit": u.data_id, "name": u.display_name, "job": u.job, "jp": Jobs.JP_PER_VICTORY})
		for table_id in rewards:
			var item := Loot.roll(db, table_id, loot_rng)
			if item != "":
				_add_item(item)
				spoils.append(item)
	var gone := PackedStringArray()
	for u in perished:
		gone.append(u.display_name)
	return {
		"result": result, "recovered": recovered, "perished": gone,
		"lost_items": lost_items, "stolen": stolen, "flags": PackedStringArray(flags.keys()),
		"found": found, "spoils": spoils, "jp": jp,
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
		_clear_broken_taunts()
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
	var terrain := db.table("terrain")
	var reach: Dictionary
	if u.move_pattern == "fly":
		reach = Pathfinder.reachable_flight(map, terrain, u.cell, 999)
	else:
		reach = Pathfinder.reachable(map, terrain, u.cell, 999, u.jump, blocked)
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
	errors.append_array(_validate_loot(data, def, m))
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


## Chests, the lucky tile and rewards name loot tables. A chest's optional cell must be walkable.
static func _validate_loot(data: GameData, def: Dictionary, m: BattleMap) -> PackedStringArray:
	var errors := PackedStringArray()
	var chests: Variant = def.get("chests", [])
	for chest: Variant in chests if chests is Array else []:
		if not chest is Dictionary or data.get_record("loot", str(chest.get("loot", ""))).is_empty():
			errors.append("chests: each chest needs a known loot table, got %s" % JSON.stringify(chest))
			continue
		var c: Variant = chest.get("cell")
		if c == null or m == null:
			continue
		if not c is Array or c.size() != 2:
			errors.append("chests: a cell is [x, z], got %s" % JSON.stringify(c))
			continue
		var cell := Vector2i(int(c[0]), int(c[1]))
		if not m.in_bounds(cell) or not data.get_record("terrain", m.terrain_at(cell)).get("walkable", true):
			errors.append("chests: cell %s is not a walkable tile on the map" % cell)
	if not chests is Array:
		errors.append("chests must be a list")
	var lucky := str(def.get("lucky", ""))
	if lucky != "" and data.get_record("loot", lucky).is_empty():
		errors.append("lucky: unknown loot table '%s'" % lucky)
	for table_id: Variant in def.get("rewards", []):
		if data.get_record("loot", str(table_id)).is_empty():
			errors.append("rewards: unknown loot table '%s'" % table_id)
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
