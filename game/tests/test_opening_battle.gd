extends TestCase
## The opening battle as designed: real data, the real map and battles/opening_ambush.json.
## See docs/design/opening-battle.md.

const BATTLE := "res://battles/opening_ambush.json"
const SQUIRE_GEAR: PackedStringArray = ["cloth_tunic", "leather_cap", "leather_gloves", "leather_boots"]


func _state(rng_seed: int = -1) -> BattleState:
	return BattleState.from_battle(GameData.load_all(), BattleState.load_battle(BATTLE), rng_seed)


func _unit(st: BattleState, data_id: String) -> BattleUnit:
	for u in st.units:
		if u.data_id == data_id:
			return u
	return null


func test_forest_road_ambush_spacing_and_paths() -> void:
	var st := _state()
	var map := st.map
	check_eq(Vector2i(map.width, map.depth), Vector2i(28, 27))
	check_eq(map.cells().size(), 716, "ten removed from each corner")
	for z in map.depth:
		for x in map.width:
			var distance := mini(x, map.width - 1 - x) + mini(z, map.depth - 1 - z)
			check_eq(map.in_bounds(Vector2i(x, z)), distance >= 4, "corner cut at %d,%d" % [x, z])
	var distances: Array[int] = []
	for enemy in map.enemies:
		var nearest := map.width + map.depth
		for c in map.player_spawns:
			nearest = mini(nearest, Pathfinder.distance(c, enemy.cell))
		distances.append(nearest)
	check_eq(distances, [2, 3, 4, 1], "each goblin starts a tile closer to the party")
	var terrain := st.db.table("terrain")
	var lincs := st.find_unit("lincs")
	var reach := Pathfinder.reachable(map, terrain, lincs.cell, 2 * map.width * map.depth, lincs.jump)
	for c in map.cells():
		check_eq(reach.has(c), terrain[map.terrain_at(c)].walkable, "squire route to %s" % c)


func test_party_goblins_and_gear() -> void:
	var st := _state()
	var party := st.units.filter(func(u: BattleUnit) -> bool: return u.team == "player")
	var goblins := st.units.filter(func(u: BattleUnit) -> bool: return u.team == "enemy")
	check_eq(party.map(func(u: BattleUnit) -> String: return u.data_id), ["lincs", "imani", "pip", "lys"])
	check_eq(goblins.size(), 4)
	for u in party:
		check_eq(u.special, u.data_id == "lincs", "only the hero is special among the squires")
		check(u.level == 1 and u.job == "squire", "%s is a Lv 1 Squire" % u.id)
		check(u.move == 2 and u.move_pattern == "line" and u.jump == 1, "%s moves 2 in a straight line" % u.id)
		for item in SQUIRE_GEAR:
			check(u.equipment.has(item), "%s wears %s" % [u.id, item])
		var sword := "grandfathers_sword" if u.data_id == "lincs" else "practice_sword"
		check(u.equipment.has(sword), "%s carries %s" % [u.id, sword])
	for g in goblins:
		check(g.level == 2 and g.move == 3 and g.jump == 2, "goblins: Lv 2, move 3, jump one higher than a Squire")
	var lincs := _unit(st, "lincs")
	var north := goblins.filter(func(g: BattleUnit) -> bool: return g.cell.y < lincs.cell.y)
	check_eq(north.size(), 3, "three goblins in front, one behind")
	check(_unit(st, "odran") == null, "Odran isn't on the field at the start")


func test_odran_is_a_level_50_white_knight_in_epic_armor() -> void:
	var db := GameData.load_all()
	var odran := BattleUnit.from_data(db, "odran")
	check(odran.level == 50 and odran.job == "white_knight" and odran.special and odran.ai_controlled)
	var epic := Array(odran.equipment).filter(func(i: String) -> bool: return db.get_record("items", i).rarity == "epic")
	check(epic.has("dawnsworn_plate"), "epic armor")


func test_damage_matches_the_design() -> void:
	var st := _state()
	var lincs := _unit(st, "lincs")
	var pip := _unit(st, "pip")
	var lys := _unit(st, "lys")
	var gob: BattleUnit = st.units.filter(func(u: BattleUnit) -> bool: return u.team == "enemy")[0]
	var hit := st.forecast(gob, pip, "strike")
	check_eq([hit["min"], hit.crit_amount], [Combat.percent_of(40, 52), Combat.percent_of(40, 55)], "goblins hit squires for 52%, 55% on a critical")
	check(hit["max"] <= Combat.percent_of(40, 54) and hit["max"] < hit.crit_amount, "an ordinary hit stays below a critical")
	check(hit["min"] * 2 >= pip.max_hp, "two goblin hits always knock a squire out")
	check_eq(st.forecast(pip, gob, "strike").hit, 0, "squires can't hit goblins")
	check_eq(st.forecast(pip, lys, "strike")["min"], Combat.percent_of(40, 50), "squire friendly fire: 50%")
	var lincs_hit := st.forecast(lincs, gob, "strike")
	check(lincs_hit.hit == 100 and lincs_hit["min"] == lincs_hit["max"] and lincs_hit["min"] == Combat.percent_of(gob.max_hp, 48), "Lincs: 48%, never misses")
	check(lincs_hit["min"] * 2 < gob.max_hp and lincs_hit["min"] * 3 >= gob.max_hp, "two of Lincs' hits leave a goblin standing; three knock it out")
	check_eq(st.forecast(lincs, pip, "strike")["min"], Combat.percent_of(40, 60), "Lincs friendly fire: 60%")
	run_events(st, "round:1")
	var odran := st.find_unit("odran")
	for ability_id in odran.abilities:
		var ab := st.ability(ability_id)
		if str(ab.kind) in ["physical", "magical"]:
			var worst := Combat.compute(odran, gob, ab, -10, "front")
			check(worst >= gob.max_hp, "%s one-shots a goblin even from low ground (%d)" % [ability_id, worst])
	check_eq(st.forecast(gob, odran, "strike")["min"], 1, "goblins barely scratch Odran")


func test_scripted_outcome_with_the_ai_playing_the_party() -> void:
	var st := _state()
	var run := simulate(st, "ai")
	_check_story(st, run)
	check_eq(run.summary.recovered.size(), 4, "victory brings back all four squires without a revival turn")
	check(not run.log.any(func(line: String) -> bool: return "second_dawn" in line))


func test_scripted_outcome_holds_for_other_seeds_and_players() -> void:
	for policy in ["ai", "skip", "wander", "flee"]:
		for s in 12:
			var st := _state(100 + s)
			# A party that only runs drags the fight on until Odran is out of MP: then the timer
			# can take someone, as the owner wants. Everyone else keeps the whole party.
			_check_story(st, simulate(st, policy), "%s seed %d: " % [policy, 100 + s], policy == "flee")


func test_odran_arrives_after_round_one_and_holds_back_until_the_theft() -> void:
	var st := _state()
	run_events(st, "start")
	var first_round := st.units.size()
	for i in first_round:
		var u := st.next_actor()
		st.begin_turn(u)
		st.end_turn(u, false, false, u.facing)
		check(st.find_unit("odran") == null, "not before everyone has had a turn")
		for trigger in st.round_triggers():
			run_events(st, trigger)
	var odran := st.find_unit("odran")
	check(odran != null and st.next_actor() == odran, "arrives after round 1 and acts next")
	check_eq(odran.cell, Vector2i(26, 3))
	check(st.map.is_edge(odran.cell))
	# From the opening camera, up the screen is northeast (+X, -Z).
	for c in st.map.cells():
		check(c.x - c.y <= odran.cell.x - odran.cell.y, "Odran is on the far Camera North edge")
	check(st.held_back(odran), "holds back while the squires fight")
	st.flags["grandfathers_sword_stolen"] = true
	check(not st.held_back(odran), "the theft releases him")


func _check_story(st: BattleState, run: Dictionary, where: String = "", may_lose_someone: bool = false) -> void:
	check_eq(run.result, "victory", where + "Odran wins it")
	var first_kos: Array[String] = []
	for id in run.ko_order:
		if id in ["lincs", "imani", "pip", "lys"] and not id in first_kos:
			first_kos.append(id)
	check_eq(first_kos.size(), 4, where + "the goblins knock out the whole party")
	check(first_kos.size() > 0 and first_kos[first_kos.size() - 1] == "lincs", where + "Lincs falls last: %s" % [first_kos])
	check(st.stolen.has("grandfathers_sword") and st.flags.has("grandfathers_sword_stolen"), where + "the sword is stolen")
	check_eq(st.fled.size(), 1, where + "the thief runs off")
	check(st.fled.size() == 1 and st.fled[0].equipment.has("grandfathers_sword"), where + "with the sword")
	check(st.find_unit("odran") != null, where + "Odran arrived")
	check(not st.find_unit("lincs").equipment.has("grandfathers_sword"), "victory preserves the theft")
	for u in st.units:
		if u.team == "player" and u.on_field():
			check(u.is_alive() and u.hp == u.max_hp and u.mp == u.max_mp, where + "fully restored " + u.id)
			check(u.status_effects.is_empty(), where + "effects cleared " + u.id)
	var lost := st.perished.filter(func(u: BattleUnit) -> bool: return u.team == "player")
	check(may_lose_someone or lost.is_empty(), where + "no party member perished: %s" % [lost.map(func(u: BattleUnit) -> String: return u.id)])
	check(not lost.any(func(u: BattleUnit) -> bool: return u.special), where + "Lincs never perishes")


func test_squire_losses_allow_victory_but_losing_odran_is_game_over() -> void:
	var st := _state()
	for id in ["imani", "pip", "lys"]:
		var squire := st.find_unit(id)
		squire.knock_out()
		for tick in BattleUnit.KO_TURNS + 1:
			st.tick_knockout(squire)
		check_eq(st.outcome(), "", "%s can be lost" % id)
	for unit in st.units:
		if unit.team == "enemy":
			unit.knock_out()
	check_eq(st.outcome(), "victory")
	check_eq(st.end_battle("victory").perished.size(), 3)
	for id in ["imani", "pip", "lys"]:
		var lost := _unit(st, id)
		check(lost.state == BattleUnit.State.PERISHED and lost.hp == 0 and lost.equipment.is_empty())
	st = _state()
	run_events(st, "round:1")
	var odran := st.find_unit("odran")
	odran.knock_out()
	for tick in BattleUnit.KO_TURNS:
		st.tick_knockout(odran)
	check_eq(odran.ko_turns, 0)
	check_eq(st.outcome(), "", "Odran can still be revived at zero")
	st.tick_knockout(odran)
	check_eq(st.outcome(), "defeat", "Odran perishes with Lincs still standing")


func test_special_characters_at_zero_are_survivors_on_victory() -> void:
	var st := _state()
	run_events(st, "round:1")
	var lincs := st.find_unit("lincs")
	var odran := st.find_unit("odran")
	for u in [lincs, odran]:
		u.knock_out()
		u.ko_turns = 0
		u.mp = 0
	for enemy in st.units:
		if enemy.team == "enemy":
			check_eq(st.outcome(), "", "a standing enemy prevents victory")
			enemy.knock_out()
	check_eq(st.outcome(), "victory", "survival permits a knockout even at zero")
	var summary := st.end_battle(st.outcome())
	check_eq(summary.recovered, PackedStringArray(["Lincs", "Odran"]))
	for u in [lincs, odran]:
		check(u.is_alive() and u.hp == u.max_hp and u.mp == u.max_mp)
