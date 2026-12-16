extends TestCase
## BattleAI choices. Real content tables, small hand-made maps.

const OPENING_RULES := [
	{"attacker": "squire", "target": "enemy", "hit": 0},
	{"attacker": "goblin", "target": "squire", "pct": [52, 54]},
]


func test_never_swings_at_a_sure_miss() -> void:
	var st := make_state(["0000"])
	st.rules = OPENING_RULES
	var pip := place(st, "pip", Vector2i(1, 0))
	place(st, "goblin", Vector2i(2, 0))
	var plan := BattleAI.plan(st, pip)
	check(plan.target == null, "0% to hit: the AI doesn't waste the swing")


func test_saves_the_hero_for_last() -> void:
	var st := make_state(["00000", "00000"])
	st.rules = OPENING_RULES
	st.save_for_last = PackedStringArray(["ren"])
	var ren := place(st, "ren", Vector2i(1, 0))
	var pip := place(st, "pip", Vector2i(3, 1))
	var gob := place(st, "goblin", Vector2i(2, 0))
	check(BattleAI.plan(st, gob).target == pip, "goes after Pip while he stands")
	pip.knock_out()
	check(BattleAI.plan(st, gob).target == ren, "then Ren")


func test_knight_revives_at_the_last_moment() -> void:
	var st := make_state(["000000"])
	var odran := place(st, "odran", Vector2i(0, 0))
	var pip := place(st, "pip", Vector2i(2, 0))
	var gob := place(st, "goblin", Vector2i(5, 0))
	pip.knock_out()
	pip.ko_turns = 3
	check(BattleAI.plan(st, odran).target == gob, "time to spare: one-shot the goblin first")
	pip.ko_turns = 1
	var plan := BattleAI.plan(st, odran)
	check(plan.target == pip and plan.ability == "second_dawn", "one turn left: revive")
	check_eq(plan.menu, "skill")


func test_raises_shield_when_nothing_is_in_reach() -> void:
	var st := make_state(["000000000000"])
	var odran := place(st, "odran", Vector2i(0, 0))
	place(st, "goblin", Vector2i(9, 0))
	var plan := BattleAI.plan(st, odran)
	check_eq(plan.cell, Vector2i(4, 0), "walks as far toward the goblin as he can (still out of reach)")
	check(plan.ability == "bulwark" and plan.target == odran and plan.menu == "shield", "then guards")


func test_walks_around_a_rock_instead_of_waiting() -> void:
	var st := make_state(["00000", "00000", "00000"], ["ggggg", "ggxgg", "ggggg"])
	st.rules = OPENING_RULES
	var pip := place(st, "pip", Vector2i(3, 1))
	var gob := place(st, "goblin", Vector2i(1, 1))
	var plan := BattleAI.plan(st, gob)
	check(plan.cell == Vector2i(1, 0) or plan.cell == Vector2i(1, 2), "steps around the rock (got %s)" % plan.cell)
	st.move_unit(gob, Pathfinder.path_to(st.full_reach(gob), plan.cell))
	check(BattleAI.plan(st, gob).target == pip, "and reaches Pip next turn")
