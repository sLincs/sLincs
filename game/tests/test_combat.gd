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


func test_range_rules() -> void:
	var m := make_map(["0000", "0030"])
	var bow := {"range": 3, "min_range": 2, "vertical": 2}
	check(not Combat.in_range(m, Vector2i(0, 0), Vector2i(1, 0), bow), "too close")
	check(Combat.in_range(m, Vector2i(0, 0), Vector2i(2, 0), bow), "in range")
	check(not Combat.in_range(m, Vector2i(0, 0), Vector2i(2, 1), bow), "too high")
