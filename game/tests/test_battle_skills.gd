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
