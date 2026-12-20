extends TestCase
## Ability mechanics beyond a single hit: area, life steal, steal and skills that need a free hand.


## Adds a test ability to the battle's tables and teaches it to u.
func _teach(st: BattleState, u: BattleUnit, id: String, fields: Dictionary) -> void:
	var rec := GameData.new_record("abilities")
	rec.merge(fields, true)
	st.db.tables["abilities"][id] = rec
	u.skills.append(id)
	u.abilities.append(id)


func _units(results: Array) -> Array:
	return results.map(func(r: Dictionary) -> String: return r.unit.id)


func test_an_area_skill_hits_everyone_around_its_target_but_the_user() -> void:
	var st := make_state(["00000"])
	var odran := place(st, "odran", Vector2i(0, 0))
	var pip := place(st, "pip", Vector2i(2, 0))
	var near := place(st, "goblin", Vector2i(3, 0))
	var far := place(st, "goblin", Vector2i(4, 0))
	for u: BattleUnit in [pip, near, far]:
		u.max_hp = 999
		u.hp = 999
	_teach(st, odran, "burst", {"name": "Burst", "kind": "magical", "range": 4, "area": 1})
	check_eq(_units(st.ability_targets(odran, near, st.ability("burst")).map(func(t: BattleUnit) -> Dictionary: return {"unit": t})), [near.id, pip.id, far.id], "target first, then ring by ring")
	var out := st.perform(odran, near, "burst")
	check(out.valid and out.unit == near)
	check_eq(_units(out.results), [near.id, pip.id, far.id])
	check(out.results.all(func(r: Dictionary) -> bool: return r.change < 0), "friendly fire included")
	check(out.results[1].friendly, "the ally's hit is friendly fire")
	check_eq(_units(st.perform(odran, pip, "burst").results), [pip.id, near.id], "never the user, even standing in the area")
	far.knock_out()
	check(BattleAI.area_score(st, odran, near, "burst") < 0.0, "the AI counts an ally in the blast against it")


func test_life_steal_heals_the_user_for_part_of_the_damage() -> void:
	var st := make_state(["00"])
	var odran := place(st, "odran", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(1, 0))
	gob.max_hp = 999
	gob.hp = 999
	_teach(st, odran, "drain_cut", {"name": "Drain Cut", "kind": "physical", "life_steal": 50})
	odran.hp = 10
	var out := st.perform(odran, gob, "drain_cut")
	check(out.hit and out.change < 0)
	check_eq(out.drain, floori(-out.change * 0.5))
	check_eq(odran.hp, 10 + out.drain)
	check_eq(st.perform(odran, gob, "strike").drain, 0, "only skills with life_steal")


func test_a_thief_steals_worn_gear_into_the_stash() -> void:
	var st := make_state(["000"])
	var pip := place(st, "pip", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(1, 0))
	_teach(st, pip, "pilfer", {"name": "Pilfer", "kind": "steal"})
	check_eq(st.forecast(pip, gob, "pilfer").kind, "steal")
	check(not st.can_target(pip, st.unit_at(Vector2i(0, 0)), st.ability("pilfer")), "only foes")
	var atk := gob.atk
	var out := st.perform(pip, gob, "pilfer")
	check(out.hit and out.change == 0)
	check_eq(out.stole, "rusty_knife")
	check_eq(st.inventory.get("rusty_knife", 0), 1, "into the party's stash")
	check(gob.equipment.is_empty() and gob.atk < atk, "the goblin lost its knife and its ATK")
	check(not st.can_target(pip, gob, st.ability("pilfer")), "nothing left to steal")
	check_eq(BattleAI.score(st, pip, gob, "pilfer"), -INF)



func test_a_foe_who_steals_carries_the_item_off() -> void:
	var st := make_state(["00"])
	var pip := place(st, "pip", Vector2i(0, 0))
	var thief := place(st, "goblin", Vector2i(1, 0))
	_teach(st, thief, "pilfer", {"name": "Pilfer", "kind": "steal"})
	var worn := pip.equipment.size()
	var robbed := st.perform(thief, pip, "pilfer")
	check(robbed.stole != "" and robbed.stole in thief.equipment and pip.equipment.size() == worn - 1, "a foe carries it off")
	check(robbed.stole in st.stolen, "and the party loses it")


func test_free_hand_skills_need_an_empty_hand() -> void:
	var st := make_state(["00"])
	var pip := place(st, "pip", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(1, 0))
	_teach(st, pip, "edge_rite", {"name": "Edge Rite", "kind": "magical", "needs_free_hand": true})
	check(not pip.hands_full(st.db), "one sword")
	check(st.options_for(pip, "skill")[0].enabled)
	for gear: Array in [["iron_dagger", "iron_dagger"], ["iron_blade", "bronze_square_shield"], ["bronze_two_handed_sword"], ["ash_bow"]]:
		pip.equipment = PackedStringArray(gear)
		pip.refresh_stats(st.db)
		check(pip.hands_full(st.db), str(gear))
		var opt: Dictionary = st.options_for(pip, "skill").filter(func(o: Dictionary) -> bool: return o.id == "edge_rite")[0]
		check_eq([opt.enabled, opt.reason], [false, "Needs a free hand."], str(gear))
		check(not st.perform(pip, gob, "edge_rite").valid, str(gear))
	pip.equipment = PackedStringArray(["iron_crossbow"])
	pip.refresh_stats(st.db)
	check(not pip.hands_full(st.db), "a crossbow leaves a hand free")
	check(st.perform(pip, gob, "edge_rite").valid)


func test_statuses_last_their_turns_and_change_the_fight() -> void:
	var st := make_state(["000"])
	var odran := place(st, "odran", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(1, 0))
	_teach(st, odran, "quicken", {"name": "Quicken", "kind": "status", "target": "ally", "range": 3, "min_range": 0, "status": "haste", "status_turns": 2})
	_teach(st, odran, "drag", {"name": "Drag", "kind": "status", "range": 3, "status": "slow"})
	var spd := odran.spd
	check(not st.can_target(odran, gob, st.ability("quicken")), "an ally status skips foes")
	var out := st.perform(odran, odran, "quicken")
	check_eq([out.valid, out.status, out.change], [true, "haste", 0])
	check_eq(odran.spd, roundi(spd * 1.5))
	check(st.begin_turn(odran) and odran.statuses.haste == 1, "a turn ticks it down")
	st.begin_turn(odran)
	check(not odran.statuses.has("haste") and odran.spd == spd, "gone after its turns")
	var gspd := gob.spd
	st.perform(odran, gob, "drag")
	check_eq(gob.spd, maxi(1, roundi(gspd * 0.5)))
	gob.add_status(st.db, "haste", 2)
	check(not gob.statuses.has("slow") and gob.spd == roundi(gspd * 1.5), "Haste cancels Slow")


func test_sleep_and_stop_skip_turns_and_damage_wakes_a_sleeper() -> void:
	var st := make_state(["00"])
	var pip := place(st, "pip", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(1, 0))
	gob.max_hp = 999
	gob.hp = 999
	_teach(st, pip, "lull", {"name": "Lull", "kind": "status", "status": "sleep", "status_turns": 2, "status_chance": 60})
	check_eq(st.forecast(pip, gob, "lull").note, "Sleep 60%")
	st.ability("lull").status_chance = 100
	st.rules = [{"hit": 100}]
	st.perform(pip, gob, "lull")
	check(gob.skips_turns())
	check(not st.begin_turn(gob), "asleep: no action this turn")
	check(gob.statuses.sleep == 1)
	st.perform(pip, gob, "strike")
	check(not gob.statuses.has("sleep"), "damage wakes it")
	gob.add_status(st.db, "stop", 1)
	st.perform(pip, gob, "strike")
	check(not st.begin_turn(gob), "stopped: damage doesn't help")
	check(st.begin_turn(gob), "acts again after its turns")


func test_charm_switches_sides_until_hit_and_ward_blocks_it() -> void:
	var st := make_state(["000"])
	var pip := place(st, "pip", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(1, 0))
	var lys := place(st, "lys", Vector2i(2, 0))
	st.rules = [{"hit": 100}]
	gob.add_status(st.db, "charm", 3)
	check(not pip.is_enemy_of(gob), "charmed: it fights for the party")
	var plan := BattleAI.plan(st, gob)
	check(plan.target == null or plan.target.team == "enemy", "the AI plays it against its old side")
	check(st.perform(pip, gob, "strike").valid)
	check(gob.is_enemy_of(pip), "a hit breaks the charm")
	lys.add_status(st.db, "ward", 2)
	check(not lys.add_status(st.db, "charm", 2) and not lys.statuses.has("charm"), "Ward keeps harmful statuses off")
	check(lys.add_status(st.db, "haste", 2), "but not helpful ones")
	_teach(st, gob, "beguile", {"name": "Beguile", "kind": "status", "status": "charm", "range": 2})
	check_eq(st.forecast(gob, lys, "beguile").status_chance, 0, "the forecast shows Ward")


func test_protect_and_shell_cut_damage_by_a_third() -> void:
	var st := make_state(["00"])
	var odran := place(st, "odran", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(1, 0))
	var plain := int(st.forecast(gob, odran, "strike")["max"])
	odran.add_status(st.db, "protect", 2)
	check_eq(int(st.forecast(gob, odran, "strike")["max"]), maxi(1, floori(plain * 2.0 / 3.0)))
	_teach(st, gob, "zap", {"name": "Zap", "kind": "magical"})
	var magic := int(st.forecast(gob, odran, "zap")["max"])
	odran.add_status(st.db, "shell", 2)
	check_eq(int(st.forecast(gob, odran, "zap")["max"]), maxi(1, floori(magic * 2.0 / 3.0)))
	odran.knock_out()
	check(odran.statuses.is_empty(), "a knockout clears statuses")
