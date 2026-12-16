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


func test_party_goblins_and_gear() -> void:
	var st := _state()
	var party := st.units.filter(func(u: BattleUnit) -> bool: return u.team == "player")
	var goblins := st.units.filter(func(u: BattleUnit) -> bool: return u.team == "enemy")
	check_eq(party.map(func(u: BattleUnit) -> String: return u.data_id), ["ren", "imani", "pip", "lys"])
	check_eq(goblins.size(), 4)
	for u in party:
		check(u.level == 1 and u.job == "squire", "%s is a Lv 1 Squire" % u.id)
		check(u.move == 2 and u.move_pattern == "line" and u.jump == 1, "%s moves 2 in a straight line" % u.id)
		for item in SQUIRE_GEAR:
			check(u.equipment.has(item), "%s wears %s" % [u.id, item])
		var sword := "grandfathers_sword" if u.data_id == "ren" else "practice_sword"
		check(u.equipment.has(sword), "%s carries %s" % [u.id, sword])
	for g in goblins:
		check(g.level == 2 and g.move == 3 and g.jump == 2, "goblins: Lv 2, move 3, jump one higher than a Squire")
	var ren := _unit(st, "ren")
	var north := goblins.filter(func(g: BattleUnit) -> bool: return g.cell.y < ren.cell.y)
	check_eq(north.size(), 3, "three goblins in front, one behind")
	check(ren.special and not _unit(st, "pip").special, "Ren is special")
	check(_unit(st, "odran") == null, "Odran isn't on the field at the start")


func test_odran_is_a_level_50_white_knight_in_epic_armor() -> void:
	var db := GameData.load_all()
	var odran := BattleUnit.from_data(db, "odran")
	check(odran.level == 50 and odran.job == "white_knight" and odran.special and odran.ai_controlled)
	var epic := Array(odran.equipment).filter(func(i: String) -> bool: return db.get_record("items", i).rarity == "epic")
	check(epic.has("dawnsworn_plate"), "epic armor")


func test_damage_matches_the_design() -> void:
	var st := _state()
	var ren := _unit(st, "ren")
	var pip := _unit(st, "pip")
	var lys := _unit(st, "lys")
	var gob: BattleUnit = st.units.filter(func(u: BattleUnit) -> bool: return u.team == "enemy")[0]
	var hit := st.forecast(gob, pip, "strike")
	check_eq([hit["min"], hit.crit_amount], [Combat.percent_of(40, 52), Combat.percent_of(40, 55)], "goblins hit squires for 52%, 55% on a critical")
	check(hit["max"] <= Combat.percent_of(40, 54) and hit["max"] < hit.crit_amount, "an ordinary hit stays below a critical")
	check(hit["min"] * 2 >= pip.max_hp, "two goblin hits always knock a squire out")
	check_eq(st.forecast(pip, gob, "strike").hit, 0, "squires can't hit goblins")
	check_eq(st.forecast(pip, lys, "strike")["min"], Combat.percent_of(40, 50), "squire friendly fire: 50%")
	var ren_hit := st.forecast(ren, gob, "strike")
	check(ren_hit.hit == 100 and ren_hit["min"] == ren_hit["max"] and ren_hit["min"] == Combat.percent_of(gob.max_hp, 48), "Ren: 48%, never misses")
	check(ren_hit["min"] * 2 < gob.max_hp and ren_hit["min"] * 3 >= gob.max_hp, "two of Ren's hits leave a goblin standing; three knock it out")
	check_eq(st.forecast(ren, pip, "strike")["min"], Combat.percent_of(40, 60), "Ren friendly fire: 60%")
	var odran := st.arrive("odran", Vector2i(0, 0))
	for ability_id in odran.abilities:
		var ab := st.ability(ability_id)
		if str(ab.kind) in ["physical", "magical"]:
			var worst := Combat.compute(odran, gob, ab, -10, "front")
			check(worst >= gob.max_hp, "%s one-shots a goblin even from low ground (%d)" % [ability_id, worst])
	check_eq(st.forecast(gob, odran, "strike")["min"], 1, "goblins barely scratch Odran")


func test_scripted_outcome_with_the_ai_playing_the_party() -> void:
	var st := _state()
	check(not st.can_perish, "nobody can be lost for good in the opening, even if the party runs")
	var run := simulate(st, "ai")
	_check_story(st, run)


func test_scripted_outcome_holds_for_other_seeds_and_players() -> void:
	for policy in ["ai", "skip", "wander", "flee"]:
		for s in 12:
			var st := _state(100 + s)
			_check_story(st, simulate(st, policy), "%s seed %d: " % [policy, 100 + s])


func _check_story(st: BattleState, run: Dictionary, where: String = "") -> void:
	check_eq(run.result, "victory", where + "Odran wins it")
	var first_kos: Array[String] = []
	for id in run.ko_order:
		if id in ["ren", "imani", "pip", "lys"] and not id in first_kos:
			first_kos.append(id)
	check_eq(first_kos.size(), 4, where + "the goblins knock out the whole party")
	check(first_kos.size() > 0 and first_kos[first_kos.size() - 1] == "ren", where + "Ren falls last: %s" % [first_kos])
	check(st.stolen.has("grandfathers_sword") and st.flags.has("grandfathers_sword_stolen"), where + "the sword is stolen")
	check_eq(st.fled.size(), 1, where + "the thief runs off")
	check(st.fled.size() == 1 and st.fled[0].equipment.has("grandfathers_sword"), where + "with the sword")
	check(st.find_unit("odran") != null, where + "Odran arrived")
	var lost := st.perished.filter(func(u: BattleUnit) -> bool: return u.team == "player")
	check(lost.is_empty(), where + "no party member perished: %s" % [lost.map(func(u: BattleUnit) -> String: return u.id)])
