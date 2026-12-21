extends TestCase
## BattleState rules: command menus, knockouts, items and story events. Real content tables.


func test_enemy_appearances_are_seeded_independent_and_stable() -> void:
	var db := GameData.load_all()
	var map := make_map(["000000"])
	map.player_spawns.append(Vector2i.ZERO)
	for id: String in ["enemy_fletcher", "wolf", "enemy_fletcher"]:
		map.enemies.append({"unit": id, "cell": Vector2i(1+map.enemies.size(), 0)})
	var pairs := {}
	for battle_seed in 32:
		var st := BattleState.from_map(db, map, battle_seed)
		var empty := BattleState.from_map(db, make_map(["000000"]), battle_seed)
		var rolls := RandomNumberGenerator.new()
		rolls.seed = battle_seed + 3
		check_eq(st.units[0].gender, "male", "Rhen keeps his identity")
		check_eq(st.units[2].gender, "none")
		var elf := st.arrive("elf", Vector2i(4, 0))
		var ally := st.arrive("imani", Vector2i(5, 0))
		check_eq(ally.gender, "female")
		for unit: BattleUnit in [st.units[1], st.units[3], elf]:
			var expected := "female" if rolls.randi_range(0, 1) else "male"
			check_eq(unit.gender, expected, "one fair roll per enemy character")
			unit.refresh_stats(db)
			unit.knock_out()
			unit.revive(1)
			check_eq(unit.gender, expected, "appearance survives refresh and revival")
		pairs[st.units[1].gender + "/" + st.units[3].gender] = true
		check_eq(st.rng.state, empty.rng.state)
		check_eq(st.ai_rng.state, empty.ai_rng.state)
		check_eq(st.loot_rng.state, empty.loot_rng.state)
	check_eq(pairs.size(), 4, "matching and mixed pairs are both possible")
	check_eq(db.get_record("units", "enemy_fletcher").gender, "female", "template stays intact")


func test_squire_and_knight_menus() -> void:
	var st := make_state(["0000"])
	var odran := place(st, "odran", Vector2i(1, 0))
	var pip := place(st, "pip", Vector2i(2, 0))
	check_eq(ids(st.commands_for(pip, false, false)), ["move", "attack", "swap", "skip"], "a Lv 1 Squire has no skills yet")
	check_eq(ids(st.commands_for(odran, false, false)), ["move", "attack", "skill", "shield", "swap", "skip"], "White Knights never learn Item")
	var swap: Dictionary = st.commands_for(pip, false, false)[2]
	check(not swap.enabled and "later" in swap.reason, "Swap is greyed out until the story unlocks it")
	check("Special" in st.commands_for(odran, false, false)[4].reason, "special characters can't be swapped out")
	var after := st.commands_for(pip, true, true)
	check(not after[0].enabled and not after[1].enabled and not after[2].enabled, "used commands grey out")
	check(after[3].enabled, "Skip always works")


func test_knight_skills_follow_his_level() -> void:
	var st := make_state(["00"])
	var odran := place(st, "odran", Vector2i(0, 0))
	var skills := ids(st.options_for(odran, "skill"))
	check(skills.has("second_dawn") and skills.has("verdict"), "Lv 8 and 9 skills are learned at Job Lv 9")
	check(not skills.has("sanctuary"), "the Job Lv 10 skill isn't learned yet")
	check_eq(ids(st.options_for(odran, "shield")), ["bulwark", "shield_bash"])
	check_eq(st.options_for(odran, "item"), [], "no Item command, no Item menu")
	odran.mp = 5
	var verdict: Dictionary = st.options_for(odran, "skill").filter(func(o: Dictionary) -> bool: return o.id == "verdict")[0]
	check(not verdict.enabled and verdict.reason == "Not enough MP.")


func test_items_come_from_the_party_inventory() -> void:
	var st := make_state(["00"])
	var chemist := place(st, "practice_chemist", Vector2i(0, 0))
	st.db.tables["items"]["unusable"] = {"name": "Unused", "slot": "consumable", "ability": ""}
	st.inventory = {"unusable": 1, "healing_tonic": 2, "iron_blade": 1}
	var opts := st.options_for(chemist, "item")
	check_eq(ids(opts), ["unusable", "healing_tonic"], "Item lists potions only")
	check(not opts[0].enabled and opts[0].reason == "No effect in battle yet.", "an item with no ability can't be used yet")
	check(not st.can_use_item(chemist, chemist.cell, "unusable", "item"))
	chemist.hp = 10
	var mp := chemist.mp
	var out := st.use_item(chemist, chemist.cell, "healing_tonic", "item")
	check(out.valid and out.results[0].unit == chemist and out.results[0].change > 0, "the tonic heals")
	check_eq(chemist.mp, mp, "items cost no MP")
	check_eq(st.inventory.get("healing_tonic"), 1, "one used up")
	st.use_item(chemist, chemist.cell, "healing_tonic", "item")
	check(not st.inventory.has("healing_tonic"), "the last one leaves the inventory")


func test_knockout_countdown_and_perishing() -> void:
	var st := make_state(["000"])
	var pip := place(st, "pip", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(1, 0))
	pip.hp = 1
	st.rules = [{"hit": 100}]
	var out := st.perform(gob, pip, "strike")
	check(out.ko and pip.is_down(), "knocked out, not dead")
	check_eq(pip.ko_turns, 5, "the countdown shows 5")
	check(st.unit_at(Vector2i(0, 0)) == pip, "the body keeps its cell")
	check(not st.can_target(gob, pip, st.ability("strike")), "no hitting a body")
	for shown in [4, 3, 2, 1, 0]:
		check(not st.tick_knockout(pip), "still counting down")
		check_eq(pip.ko_turns, shown, "ticks after each of Pip's turns")
	check(pip.is_down(), "at 0 Pip can still be revived")
	check(st.tick_knockout(pip), "the tick after 0: Pip perishes")
	check(pip.equipment.is_empty() and st.lost_items.has("practice_sword"), "their equipment is gone with them")
	check(st.unit_at(Vector2i(0, 0)) == null, "a perished unit leaves the field")
	check_eq(st.outcome(), "defeat")


func test_heals_only_help_your_own_side() -> void:
	var st := make_state(["0000"])
	var wren := place(st, "wren", Vector2i(0, 0))
	var pip := place(st, "pip", Vector2i(1, 0), "player")
	var gob := place(st, "goblin", Vector2i(2, 0))
	pip.hp -= 10
	gob.hp -= 10
	var mend := st.ability("mend")
	check(st.can_target(wren, pip, mend), "heals an ally")
	check(not st.can_target(wren, gob, mend), "Mend cannot target a living enemy")


func test_healing_and_revival_skills_damage_standing_undead_on_either_side() -> void:
	var st := make_state(["0000"])
	st.db.get_record("jobs", "goblin").undead = true
	var mage := place(st, "wren", Vector2i.ZERO)
	var ally := place(st, "lys", Vector2i.RIGHT)
	var knight := place(st, "odran", Vector2i(2, 0))
	var foe := place(st, "goblin", Vector2i(3, 0))
	ally.status_effects["undead"] = true
	var healing: int = st.forecast(mage, mage, "mend")["min"]
	for target in [ally, foe]:
		target.max_hp = 100
		target.hp = 100
		for id in ["mend", "second_dawn"]:
			var caster := mage if id == "mend" else knight
			var amount := healing if id == "mend" else 50
			check(st.can_target(caster, target, st.ability(id)), id)
			var f := st.forecast(caster, target, id)
			check_eq([f.kind, f["min"], f["max"]], ["harm", amount, amount], id)
			var mp := caster.mp
			check_eq(st.perform(caster, target, id).change, -amount, id)
			check_eq(caster.mp, mp - int(st.ability(id).mp_cost), id)


func test_revival_can_knock_out_undead_and_cannot_raise_them() -> void:
	var st := make_state(["00"])
	var knight := place(st, "odran", Vector2i.ZERO)
	var ally := place(st, "lys", Vector2i.RIGHT)
	ally.status_effects["undead"] = true
	ally.hp = 20
	check_eq(Combat.ko_chance(st.forecast(knight, ally, "second_dawn"), ally.hp), 1.0)
	check(st.perform(knight, ally, "second_dawn").ko and ally.is_down())
	ally.ko_turns = 0
	var mp := knight.mp
	for id in ["mending_light", "second_dawn"]:
		check(not st.can_target(knight, ally, st.ability(id)), id)
		check(not st.perform(knight, ally, id).valid, id)
	check(ally.is_down() and knight.mp == mp)
	ally.status_effects.erase("undead")
	check(st.perform(knight, ally, "second_dawn").valid and ally.is_alive() and ally.hp == 20)


func test_special_character_perishing_is_game_over() -> void:
	var st := make_state(["0000"])
	var lincs := place(st, "lincs", Vector2i(0, 0))
	place(st, "pip", Vector2i(1, 0))
	place(st, "goblin", Vector2i(3, 0))
	lincs.knock_out()
	check_eq(st.outcome(), "", "a knocked-out hero can still be saved")
	for i in BattleUnit.KO_TURNS:
		st.tick_knockout(lincs)
	check_eq(st.outcome(), "", "the count shows 0: still time")
	st.tick_knockout(lincs)
	check_eq(st.outcome(), "defeat", "Pip still stands, but Lincs is gone")


func test_victory_restores_the_standing_and_the_fallen_at_zero() -> void:
	var st := make_state(["000"])
	var pip := place(st, "pip", Vector2i(0, 0))
	var imani := place(st, "imani", Vector2i(1, 0))
	var gob := place(st, "goblin", Vector2i(2, 0))
	pip.hp -= 10
	pip.guarding = true
	var speed := pip.spd
	pip.status_effects["slow"] = true
	pip.status_effects["poisoned"] = true
	pip.spd = 1
	imani.knock_out()
	imani.ko_turns = 0
	for effect in ["sleep", "charmed", "burn"]:
		imani.status_effects[effect] = true
	for u in [pip, imani]:
		u.mp = 0
		u.ct = TurnQueue.READY
	gob.knock_out()
	check_eq(st.outcome(), "victory")
	check(st.next_actor() == null, "no extra turns after the last knockout")
	var summary := st.end_battle("victory")
	check_eq(summary.recovered, PackedStringArray(["Imani"]))
	for u in [pip, imani]:
		check(u.is_alive() and u.ko_turns == 0)
		check_eq(u.hp, u.max_hp)
		check_eq(u.mp, u.max_mp)
		check(not u.guarding and u.ct == 0)
		check(u.status_effects.is_empty())
	check_eq(pip.spd, speed, "temporary stat changes cleared")
	check(gob.is_down(), "a defeated enemy stays down")


func test_defeat_and_draw_do_not_restore_the_party() -> void:
	for result in ["defeat", "draw"]:
		var st := make_state(["000"])
		var pip := place(st, "pip", Vector2i.ZERO)
		var imani := place(st, "imani", Vector2i.RIGHT)
		place(st, "goblin", Vector2i(2, 0))
		pip.hp = 2
		pip.mp = 1
		pip.status_effects["burn"] = true
		imani.knock_out()
		var summary := st.end_battle(result)
		check(summary.recovered.is_empty() and imani.is_down())
		check(pip.status_effects.has("burn"))
		check_eq([pip.hp, pip.mp], [2, 1])


func test_revive_and_guard() -> void:
	var st := make_state(["000"])
	var odran := place(st, "odran", Vector2i(0, 0))
	var pip := place(st, "pip", Vector2i(1, 0))
	pip.knock_out()
	check(st.can_target(odran, pip, st.ability("second_dawn")), "revive targets the knocked out")
	var mp := odran.mp
	var out := st.perform(odran, pip, "second_dawn")
	check(out.revived and pip.is_alive(), "back on their feet")
	check_eq(pip.hp, 20, "with half their HP")
	check_eq(odran.mp, mp - 12)
	st.perform(odran, odran, "bulwark")
	check(odran.guarding, "shield raised")
	st.begin_turn(odran)
	check(not odran.guarding, "lowered at the start of their next turn")


func test_steal_flee_and_arrive() -> void:
	var st := make_state(["00000", "00000", "00000"])
	var lincs := place(st, "lincs", Vector2i(2, 1))
	var gob := place(st, "goblin", Vector2i(3, 1))
	var atk := lincs.atk
	lincs.knock_out()
	check(st.steal("grandfathers_sword", lincs, gob), "the goblin takes the sword")
	check(not lincs.equipment.has("grandfathers_sword") and gob.equipment.has("grandfathers_sword"))
	check_eq(lincs.atk, atk - 4, "Lincs loses the sword's attack bonus")
	check(not st.steal("grandfathers_sword", lincs, gob), "can't steal it twice")
	var res := st.apply_command({"flee": "$enemy"}, st.knockout_context(gob, lincs))
	check_eq(res.path, [Vector2i(3, 1), Vector2i(4, 1)], "runs for the nearest edge")
	check(gob.state == BattleUnit.State.FLED and st.unit_at(Vector2i(3, 1)) == null, "gone from the battle")
	place(st, "goblin", Vector2i(0, 0))
	var odran: BattleUnit = st.apply_command({"arrive": "odran", "cell": [2, 1]}).unit
	check(odran.cell != Vector2i(2, 1) and st.unit_at(odran.cell) == odran, "a body is in the way, so he lands beside it")
	check(st.next_actor() == odran, "an arrival takes the next turn")


func test_rounds_finish_when_everyone_has_had_a_turn() -> void:
	var st := make_state(["00000"])
	var pip := place(st, "pip", Vector2i(0, 0))
	var lys := place(st, "lys", Vector2i(1, 0))
	place(st, "goblin", Vector2i(4, 0))
	lys.knock_out()
	st.end_turn(pip, false, false, pip.facing)
	check(st.round_triggers().is_empty(), "two units still to go")
	st.tick_knockout(lys)
	check(st.round_triggers().is_empty(), "a countdown turn counts, but the goblin hasn't gone")
	st.end_turn(st.find_unit("goblin_2"), false, false, Vector2i.LEFT)
	check_eq(st.round_triggers(), PackedStringArray(["round:1"]), "everyone has had a turn")
	check(st.round_triggers().is_empty(), "each round is announced once")
	var odran := st.arrive("odran", Vector2i(2, 0))
	for u in [pip, lys, st.find_unit("goblin_2")]:
		if u.is_down():
			st.tick_knockout(u)
		else:
			st.end_turn(u, false, false, u.facing)
	check_eq(st.round_triggers(), PackedStringArray(["round:2"]), "a late arrival doesn't hold up the count")
	check_eq(st.turns_taken.get(odran.id, 0), 0)


func test_late_arrivals_dont_shield_the_hero() -> void:
	var st := make_state(["00000"])
	st.save_for_last = PackedStringArray(["lincs"])
	var lincs := place(st, "lincs", Vector2i(0, 0))
	var pip := place(st, "pip", Vector2i(1, 0))
	check(st.saved_for_last(lincs), "Pip still stands")
	pip.knock_out()
	st.arrive("odran", Vector2i(3, 0))
	check(not st.saved_for_last(lincs), "Odran joined late, so Lincs is next")


func test_no_room_means_no_arrival() -> void:
	var st := make_state(["00"])
	place(st, "pip", Vector2i(0, 0))
	place(st, "goblin", Vector2i(1, 0))
	check(st.arrive("odran", Vector2i(0, 0)) == null, "a full map has no cell to land on")
	check_eq(st.units.size(), 2, "and nobody is stacked on top of anyone")


func test_events_fire_once_and_find_a_culprit() -> void:
	var st := make_state(["0000"])
	var lincs := place(st, "lincs", Vector2i(1, 0))
	var pip := place(st, "pip", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(3, 0))
	st.events = [{"on": "ko:lincs", "do": [{"flag": "x"}]}, {"on": "start", "do": []}]
	check_eq(st.take_events("ko:lincs").size(), 1)
	check_eq(st.take_events("ko:lincs").size(), 0, "each event runs once")
	lincs.knock_out()
	var ctx := st.knockout_context(pip, lincs)
	check(ctx.enemy == gob, "friendly fire: the nearest goblin still grabs the chance")
	check_eq(st.speaker_name("$enemy", ctx), "Goblin")
	check_eq(st.speaker_name("odran"), "Odran", "speakers not on the field use their data name")
	check_eq(st.speaker_name("tip"), "")


func test_battle_validation_catches_mistakes() -> void:
	var db := GameData.load_all()
	var bad := {
		"map": "res://maps/forest_road.json",
		"party": ["lincs", "goblin", "nobody"],
		"objective": ["poorly formatted"],
		"inventory": {"no_such_item": 1},
		"rules": [{"attacker": "dragon"}],
		"events": [
			{"on": "sunrise", "do": []},
			{"on": "ko:lincs", "do": [{"say": "stranger", "text": "hi"}, {"steal": "nothing"}, {"arrive": "odran", "cell": [99, 0]}]},
			{"on": "ko:pip", "do": [{"steal": "grandfathers_sword", "from": "lincs", "by": "$enemey"}, {"flee": "no_such_unit"}, {"wait": "soon"}]},
			{"on": "start", "do": [{"flee": "$attacker"}]},
			{"on": "round:0", "do": [{"say": "lincs", "text": "Ow.", "mood": "grumpy"}]},
		],
		"ai": {"hold_back": {"odran": "never_set"}},
	}
	var errors := "\n".join(BattleState.validate_battle(db, bad))
	for expected in ["objective must be nonempty text", "not on the player team", "unknown unit 'nobody'", "unknown item 'no_such_item'", "dragon", "sunrise", "stranger", "steal unknown item", "arrive needs a cell", "'$enemey' must be", "flee unknown unit 'no_such_unit'", "wait needs a number", "'$attacker' only works in ko: events", "round needs a number", "say mood must be", "no event sets flag 'never_set'"]:
		check(expected in errors, "reports: " + expected)


func test_submerged_units_can_only_move_but_can_be_attacked() -> void:
	var st := make_state(["0000"], ["gwgg"])
	var odran := place(st, "odran", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(2, 0))
	var water := Vector2i(1, 0)
	st.inventory = {"healing_tonic": 1}
	st.move_unit(odran, Pathfinder.path_to(st.full_reach(odran), water))
	check_eq(odran.cell, water)
	check_eq(ids(st.commands_for(odran, false, false)), ["move"])
	check(st.commands_for(odran, true, false).is_empty(), "landing in water ends actions")
	for menu in ["item", "skill", "shield"]:
		check(st.options_for(odran, menu).is_empty(), menu)
	var mp := odran.mp
	var before := st.rng.state
	for id in [odran.attack, "shield_bash", "verdict", "bulwark", "mending_light"]:
		var target := odran if id in ["bulwark", "mending_light"] else gob
		check(st.cells_in_range(water, st.ability(id)).is_empty())
		check(not st.can_target(odran, target, st.ability(id)))
		var out := st.perform(odran, target, id)
		check(not out.valid and out.change == 0, "no %s in water" % id)
	check_eq(st.rng.state, before)
	check_eq(odran.mp, mp)
	check_eq(st.inventory, {"healing_tonic": 1})
	check(not odran.guarding and gob.hp == gob.max_hp)
	st.rules = [{"hit": 100}]
	check(st.can_target(gob, odran, st.ability(gob.attack)))
	check(st.perform(gob, odran, gob.attack).change < 0, "a submerged target can take damage")
	st.move_unit(odran, Pathfinder.path_to(st.full_reach(odran), Vector2i.ZERO))
	check("attack" in ids(st.commands_for(odran, true, false)))
	check(st.perform(odran, odran, "mending_light").change > 0, "can act once ashore")


func test_failed_skills_and_items_spend_their_cost_without_applying_effects() -> void:
	var st := make_state(["000", "000"])
	var odran := place(st, "odran", Vector2i.ZERO)
	var gob := place(st, "goblin", Vector2i.RIGHT)
	var chemist := place(st, "practice_chemist", Vector2i(2, 1))
	gob.facing = Vector2i.LEFT
	var mp := odran.mp
	var bash := st.ability("shield_bash")
	bash.merge({"miss": 0, "dodge": 0, "block": 100}, true)
	var out := st.perform(odran, gob, "shield_bash")
	check(out.valid and not out.hit and out.outcome == "block")
	check_eq(gob.hp, gob.max_hp)
	check_eq(odran.mp, mp - int(bash.mp_cost))
	st.inventory = {"rejuvenation_potion": 1}
	st.ability("mend").resist = 100
	chemist.hp = 1
	chemist.mp = 1
	var used := st.use_item(chemist, chemist.cell, "rejuvenation_potion", "item")
	check(used.valid and not used.results[0].hit and used.results[0].outcome == "resist")
	check_eq([chemist.hp, chemist.mp], [1, 1])
	check(st.inventory.is_empty(), "a failed item is still used up")
	check(not st.use_item(chemist, chemist.cell, "rejuvenation_potion", "item").valid)


func test_end_turn_needs_a_map_direction() -> void:
	var st := make_state(["00"])
	var pip := place(st, "pip", Vector2i.ZERO)
	pip.ct = TurnQueue.READY
	var facing := pip.facing
	for invalid in [Vector2i.ZERO, Vector2i(1, -1), Vector2i(0, 2)]:
		check(not st.end_turn(pip, true, true, invalid))
	check_eq(pip.ct, TurnQueue.READY)
	check_eq(pip.facing, facing)
	check_eq(st.turns_taken.get(pip.id, 0), 0)
	for dir in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		pip.ct = TurnQueue.READY
		check(st.end_turn(pip, true, true, dir))
		check_eq(pip.facing, dir)
		check_eq(pip.ct, 0)


func test_objectives_are_checked_when_combat_ends() -> void:
	var db := GameData.load_all()
	var def := BattleState.load_battle("res://battles/opening_ambush.json")
	def.required_flags = ["grandfathers_sword_stolen"]
	check(BattleState.validate_battle(db, def).is_empty())
	var st := BattleState.from_battle(db, def)
	check_eq(st.outcome(), "", "an unmet objective does not end a running battle")
	for unit in st.units:
		if unit.team == "enemy":
			unit.knock_out()
	check_eq(st.outcome(), "defeat")
	check_eq(st.missing_objectives(), PackedStringArray(["grandfathers_sword_stolen"]))
	st.apply_command({"flag": "grandfathers_sword_stolen"})
	check_eq(st.outcome(), "victory")
	def.events = [{"on": "victory", "do": [{"flag": "grandfathers_sword_stolen"}]}]
	check("required_flags" in "\n".join(BattleState.validate_battle(db, def)), "a victory event is too late")


func test_last_hero_still_gets_the_whole_countdown() -> void:
	var st := make_state(["00"])
	var lincs := place(st, "lincs", Vector2i.ZERO)
	place(st, "goblin", Vector2i.RIGHT)
	lincs.knock_out()
	for i in BattleUnit.KO_TURNS + 1:
		check_eq(st.outcome(), "", "still revivable at %d" % lincs.ko_turns)
		st.tick_knockout(lincs)
	check_eq(st.outcome(), "defeat")


func test_opening_stash_is_inaccessible_to_squires() -> void:
	var db := GameData.load_all()
	var st := BattleState.from_battle(db, BattleState.load_battle("res://battles/opening_ambush.json"))
	var pip := st.resolve_unit("pip")
	check(st.options_for(pip, "item").is_empty())
	check(not st.use_item(pip, pip.cell, "healing_potion", "item").valid)
	check_eq(st.inventory.healing_potion, 99)
	var chemist := BattleUnit.from_data(db, "practice_chemist")
	var options := st.options_for(chemist, "item")
	check_eq(options.size(), 8)
	for o in options:
		check_eq(db.get_record("items", o.id).slot, "consumable")
		check(o.label.ends_with("×99"), o.label)
	check_eq(st.inventory.glory_helm, 1)


func test_victory_gives_party_members_on_the_field_jp_in_their_job() -> void:
	var st := make_state(["00000"])
	place(st, "lincs", Vector2i(0, 0))
	var imani := place(st, "imani", Vector2i(1, 0))
	var pip := place(st, "pip", Vector2i(2, 0))
	place(st, "odran", Vector2i(3, 0))
	place(st, "goblin", Vector2i(4, 0)).knock_out()
	imani.knock_out()
	pip.state = BattleUnit.State.PERISHED
	var summary := st.end_battle("victory")
	check_eq(summary.jp.map(func(e: Dictionary) -> Array: return [e.unit, e.name, e.job, e.jp]),
		[["lincs", "Lincs", "squire", Jobs.JP_PER_VICTORY], ["imani", "Imani", "squire", Jobs.JP_PER_VICTORY]],
		"the fallen get back up and share it; the perished and AI guests don't")
	var battle: GDScript = load("res://src/battle/battle.gd")
	check_eq(battle.jp_line(st.db, summary.jp), "JP +100 · Squire: Lincs, Imani")
	summary.jp[1].job = "chemist"
	check_eq(battle.jp_line(st.db, summary.jp), "JP +100 · Squire: Lincs · Chemist: Imani")
	check(st.end_battle("defeat").jp.is_empty(), "no JP for a defeat")
