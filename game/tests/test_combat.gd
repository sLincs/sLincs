extends TestCase

const STRIKE := {"kind": "physical", "power": 1.0, "range": 1, "min_range": 1, "vertical": 2}


func test_facing_sides() -> void:
	var facing_south := Vector2i(0, 1)
	check_eq(Combat.facing_side(Vector2i(2, 3), Vector2i(2, 2), facing_south), "front")
	check_eq(Combat.facing_side(Vector2i(2, 1), Vector2i(2, 2), facing_south), "back")
	check_eq(Combat.facing_side(Vector2i(3, 2), Vector2i(2, 2), facing_south), "side")


func test_back_beats_side_beats_front() -> void:
	var a := make_unit()
	var d := make_unit()
	var front := Combat.compute(a, d, STRIKE, 0, "front")
	var side := Combat.compute(a, d, STRIKE, 0, "side")
	var back := Combat.compute(a, d, STRIKE, 0, "back")
	check_eq(front, 15, "atk 10 * 2 - def 5")
	check(back > side and side > front, "back > side > front")


func test_height_bonus_is_capped() -> void:
	var a := make_unit()
	var d := make_unit()
	check(Combat.compute(a, d, STRIKE, 2) > Combat.compute(a, d, STRIKE, 0), "high ground helps")
	check_eq(Combat.compute(a, d, STRIKE, 10), Combat.compute(a, d, STRIKE, 3), "bonus caps at 3 steps")
	check(Combat.compute(a, d, STRIKE, -2) < Combat.compute(a, d, STRIKE, 0), "low ground hurts")


func test_minimum_damage_and_heal() -> void:
	var weak := make_unit({"atk": 1})
	var tank := make_unit({"def": 99})
	check_eq(Combat.compute(weak, tank, STRIKE), 1, "always at least 1")
	var healer := make_unit({"mag": 10})
	var hurt := make_unit({"hp": 10})
	var heal := {"kind": "heal", "power": 1.0, "mp_cost": 5}
	var amount := Combat.compute(healer, hurt, heal)
	check_eq(amount, 15)
	check_eq(Combat.apply(healer, hurt, heal, 100), 40, "heal stops at max hp")
	check_eq(healer.mp, 0, "mp spent (clamped at 0)")
	hurt.undead = true
	check_eq(Combat.apply(healer, hurt, heal, amount), -15, "healing damages the undead")


func test_range_rules() -> void:
	var m := make_map(["0000", "0030"])
	var bow := {"range": 3, "min_range": 2, "vertical": 2}
	check(not Combat.in_range(m, Vector2i(0, 0), Vector2i(1, 0), bow), "too close")
	check(Combat.in_range(m, Vector2i(0, 0), Vector2i(2, 0), bow), "in range")
	check(not Combat.in_range(m, Vector2i(0, 0), Vector2i(2, 1), bow), "too high")


# --- scripted rules, hit chance and critical hits ---

const RULES := [
	{"attacker": "hero", "wielding": "heirloom", "target": "enemy", "hit": 100, "pct": [48]},
	{"attacker": "squire", "target": "enemy", "hit": 0, "note": "Too nimble."},
	{"attacker": "squire", "target": "ally", "pct": [50]},
	{"attacker": "goblin", "target": "squire", "pct": [52, 54], "crit": 20, "crit_pct": 55},
]


func _unit(data_id: String, job: String, team: String, hp: int) -> BattleUnit:
	var u := make_unit({"data_id": data_id, "job": job, "team": team, "max_hp": hp, "hp": hp})
	return u


func test_rules_match_in_order_by_unit_job_and_side() -> void:
	var hero := _unit("hero", "squire", "player", 40)
	var pal := _unit("pal", "squire", "player", 40)
	var gob := _unit("gob", "goblin", "enemy", 39)
	check_eq(Combat.match_rule(RULES, hero, gob).get("hit"), 0, "without the heirloom the hero falls through to the squire rule")
	hero.equipment = PackedStringArray(["heirloom"])
	check_eq(Combat.match_rule(RULES, hero, gob).get("hit"), 100, "first match wins")
	check_eq(Combat.match_rule(RULES, pal, hero).get("pct"), [50], "'ally' selects the attacker's own side")
	check_eq(Combat.match_rule(RULES, gob, pal).get("crit"), 20, "job selector")
	check(Combat.match_rule(RULES, gob, gob).is_empty(), "no rule: plain formula")


func test_forecast_uses_percent_of_max_hp() -> void:
	var m := make_map(["000"])
	var pal := _unit("pal", "squire", "player", 40)
	var gob := _unit("gob", "goblin", "enemy", 39)
	var f := Combat.forecast(m, gob, pal, STRIKE, RULES)
	check_eq([f["min"], f["max"], f.crit, f.crit_amount], [21, 21, 20, 22], "52-54% of 40 stays below the 55% crit")
	check_eq(Combat.forecast(m, gob, _unit("tiny", "squire", "player", 2), STRIKE, RULES)["max"], 1, "the cap never drops below the minimum")
	var miss := Combat.forecast(m, pal, gob, STRIKE, RULES)
	check_eq(miss.hit, 0)
	check_eq(miss.note, "Too nimble.")
	var friendly := Combat.forecast(m, pal, _unit("lys", "squire", "player", 40), STRIKE, RULES)
	check(friendly.friendly, "flags friendly fire")
	check_eq(friendly["min"], 20, "50% of 40")
	check_eq(Combat.forecast(m, gob, gob, STRIKE, RULES)["min"], Combat.compute(gob, gob, STRIKE), "no rule falls back to compute()")


func test_roll_is_seeded_and_respects_certainties() -> void:
	var rng := RandomNumberGenerator.new()
	var never := {"kind": "physical", "hit": 0, "min": 9, "max": 9, "crit": 0, "crit_amount": 0}
	var always := {"kind": "physical", "hit": 100, "min": 21, "max": 22, "crit": 20, "crit_amount": 22}
	var seen := {}
	var crits := 0
	rng.seed = 7
	for i in 200:
		check(not Combat.roll(never, rng).hit, "0% never hits")
		var r := Combat.roll(always, rng)
		check(r.hit, "100% always hits")
		seen[r.amount] = true
		crits += 1 if r.crit else 0
	check_eq(seen.keys().size(), 2, "amounts stay in 21-22")
	check(crits > 10 and crits < 70, "about 20%% critical hits, got %d" % crits)
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 3
	b.seed = 3
	for i in 20:
		check_eq(Combat.roll(always, a), Combat.roll(always, b), "same seed, same rolls")


func test_ko_chance_and_guard() -> void:
	var f := {"kind": "physical", "hit": 100, "min": 21, "max": 22, "crit": 0, "crit_amount": 0}
	check_eq(Combat.ko_chance(f, 19), 1.0)
	check_eq(Combat.ko_chance(f, 22), 0.5, "only the top roll knocks out")
	check_eq(Combat.ko_chance(f, 30), 0.0)
	f.hit = 0
	check_eq(Combat.ko_chance(f, 1), 0.0, "a sure miss never knocks out")
	var m := make_map(["000"])
	var a := make_unit()
	var d := make_unit()
	var open: int = Combat.forecast(m, a, d, STRIKE)["min"]
	d.guarding = true
	check_eq(Combat.forecast(m, a, d, STRIKE)["min"], floori(open / 2.0), "a raised shield halves damage")


func test_rear_attack_increases_damage_and_reduces_dodge_and_block() -> void:
	var st := make_state(["00"])
	var pip := place(st, "pip", Vector2i.ZERO)
	var gob := place(st, "goblin", Vector2i.RIGHT)
	gob.facing = Vector2i.LEFT
	var front := st.forecast(pip, gob, pip.attack)
	gob.facing = Vector2i.UP
	var side := st.forecast(pip, gob, pip.attack)
	gob.facing = Vector2i.RIGHT
	var back := st.forecast(pip, gob, pip.attack)
	check_eq([front.hit, front.miss, front.dodge, front.block], [75, 5, 10, 10])
	check_eq([back.hit, back.miss, back.dodge, back.block], [85, 5, 5, 5])
	check(back["min"] > side["min"] and side["min"] > front["min"])
	check(back.hit > side.hit and side.hit > front.hit)
	st.rules = [{"hit": 100, "pct": [50]}]
	var fixed := st.forecast(pip, gob, pip.attack)
	check_eq([fixed.hit, fixed.miss, fixed.dodge, fixed.block], [100, 0, 0, 0])
	check_eq(fixed["min"], Combat.percent_of(gob.max_hp, 50))


func test_hit_and_four_failure_outcomes_share_one_seeded_roll() -> void:
	var st := make_state(["00"])
	var pip := place(st, "pip", Vector2i.ZERO)
	var gob := place(st, "goblin", Vector2i.RIGHT)
	gob.facing = Vector2i.LEFT
	for key in GameData.FAILED_OUTCOMES:
		st.ability(pip.attack)[key] = 20
	var f := st.forecast(pip, gob, pip.attack)
	check_eq(f.hit, 20)
	var seen := {}
	var reference := RandomNumberGenerator.new()
	st.rng.seed = 12
	reference.seed = 12
	for i in 100:
		var die := reference.randi_range(1, 100)
		var expected: String = ["miss", "dodge", "block", "resist", "hit"][floori((die - 1) / 20.0)]
		var result := Combat.roll(f, st.rng)
		check_eq(result.outcome, expected)
		check_eq(result.hit, result.outcome == "hit")
		if not result.hit:
			check(result.amount == 0 and not result.crit)
		seen[result.outcome] = true
	check_eq(seen.size(), 5)


func test_evade_and_accuracy_set_the_dodge_chance() -> void:
	var a := make_unit()
	var d := make_unit()
	var slash := {"kind": "physical", "miss": 5, "dodge": 10, "block": 10}
	check_eq(Combat.dodge_chance(a, d, slash), 10, "no ACC or EVA: the ability's own dodge")
	d.eva = 15
	check_eq(Combat.dodge_chance(a, d, slash), 25, "EVA adds")
	a.acc = 10
	check_eq(Combat.dodge_chance(a, d, slash), 15, "ACC cancels EVA point for point")
	a.acc = 40
	check_eq(Combat.dodge_chance(a, d, slash), 0, "never below zero")
	a.acc = 0
	d.eva = 15
	check_eq(Combat.dodge_chance(a, d, slash, "side"), roundi(25 * 0.75))
	check_eq(Combat.dodge_chance(a, d, slash, "back"), roundi(25 * 0.5), "harder to dodge from behind")
	d.eva = 200
	check_eq(Combat.dodge_chance(a, d, slash), Combat.MAX_DODGE)
	check_eq(Combat.dodge_chance(a, d, {"kind": "magical", "dodge": 0}), 0, "spells that can't be dodged stay that way")
	d.eva = 15
	var m := make_map(["00"])
	a.cell = Vector2i(0, 0)
	d.cell = Vector2i(1, 0)
	d.facing = Vector2i.LEFT
	var f := Combat.forecast(m, a, d, slash)
	check_eq([f.miss, f.dodge, f.block, f.hit], [5, 25, 10, 60], "the forecast's hit chance")


func test_accuracy_and_evade_come_from_job_and_gear_without_level_growth() -> void:
	var db := GameData.load_all()
	var rec := {"job": "samurai", "level": 1, "equipment": []}
	var low := BattleUnit.from_record(db, rec, "x")
	rec.level = 50
	var high := BattleUnit.from_record(db, rec, "x")
	check_eq([low.acc, low.eva], [5, 20], "the Samurai is hard to hit")
	check_eq([high.acc, high.eva], [low.acc, low.eva], "flat at every level")
	check(high.atk > low.atk, "unlike ATK")
	rec.equipment = ["swift_boots"]
	check_eq(BattleUnit.from_record(db, rec, "x").eva, 25, "gear adds EVA")
	check_eq(BattleUnit.from_record(db, {"job": "gunslinger"}, "x").acc, 15, "the Gunslinger is the surest shot")
