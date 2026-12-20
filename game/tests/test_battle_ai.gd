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
	st.save_for_last = PackedStringArray(["lincs"])
	var lincs := place(st, "lincs", Vector2i(1, 0))
	var pip := place(st, "pip", Vector2i(3, 1))
	var gob := place(st, "goblin", Vector2i(2, 0))
	check(BattleAI.plan(st, gob).target == pip, "goes after Pip while he stands")
	pip.knock_out()
	check(BattleAI.plan(st, gob).target == lincs, "then Lincs")


func test_knight_revives_at_the_last_moment() -> void:
	var st := make_state(["000000"])
	var odran := place(st, "odran", Vector2i(0, 0))
	var pip := place(st, "pip", Vector2i(2, 0))
	var gob := place(st, "goblin", Vector2i(5, 0))
	pip.knock_out()
	pip.ko_turns = 3
	check(BattleAI.plan(st, odran).target == gob, "time to spare: one-shot the goblin first")
	pip.ko_turns = 0
	var plan := BattleAI.plan(st, odran)
	check(plan.target == pip and plan.ability == "second_dawn", "count at 0, one turn left: revive")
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


func test_seed_breaks_tied_routes_around_a_tree_without_changing_combat_rolls() -> void:
	var db := GameData.load_all()
	var map := make_map(["00000", "00000", "00000"], ["ggggg", "ggtgg", "ggggg"])
	var routes := {}
	for s in [1, 3, 1, 3]:
		var st := BattleState.from_map(db, map, s)
		place(st, "pip", Vector2i(3, 1))
		var gob := place(st, "goblin", Vector2i(1, 1))
		var before := st.rng.state
		var cell: Vector2i = BattleAI.plan(st, gob).cell
		check_eq(st.rng.state, before, "route choice leaves combat rolls alone")
		check(cell in [Vector2i(1, 0), Vector2i(1, 2)], "the tree blocks the direct route")
		if routes.has(s):
			check_eq(cell, routes[s], "same seed repeats the route")
		routes[s] = cell
	check(routes[1] != routes[3], "two seeds can choose different detours")


func test_ai_uses_healing_against_undead_foes_and_spares_allies() -> void:
	var st := make_state(["000"])
	var mage := place(st, "wren", Vector2i.ZERO)
	mage.move = 0
	var ally := place(st, "lys", Vector2i.RIGHT)
	var foe := place(st, "goblin", Vector2i(2, 0))
	for u in [ally, foe]:
		u.undead = true
		u.hp = 1
	check_eq(BattleAI.score(st, mage, ally, "mend"), -INF)
	var plan := BattleAI.plan(st, mage)
	check(plan.target == foe and plan.ability == "mend")


func test_held_back_knight_only_guards_and_saves_the_dying() -> void:
	var st := make_state(["00000"])
	st.hold_back = {"odran": "released"}
	var odran := place(st, "odran", Vector2i(1, 0))
	var pip := place(st, "pip", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(2, 0))
	var plan := BattleAI.plan(st, odran)
	check(plan.ability == "bulwark" and plan.target == odran, "a goblin right there, but he only guards")
	gob.undead = true
	check_eq(BattleAI.plan(st, odran).ability, "bulwark", "no offensive revival while held back")
	gob.undead = false
	pip.knock_out()
	pip.ko_turns = 3
	check(BattleAI.plan(st, odran).target != pip, "time to spare: no revive yet")
	pip.ko_turns = 1
	check(BattleAI.plan(st, odran).target == pip, "about to perish: revive")
	st.flags["released"] = true
	pip.revive(20)
	plan = BattleAI.plan(st, odran)
	check(plan.target == gob and plan.ability == "verdict", "released, he picks the more accurate attack")
	st.rules = [{"attacker": "odran", "target": "goblin", "hit": 100}]
	check_eq(BattleAI.plan(st, odran).ability, "strike", "with a guaranteed hit he saves MP")


func test_walks_to_a_fallen_ally_about_to_perish() -> void:
	var st := make_state(["00000000000000000000"])
	var odran := place(st, "odran", Vector2i(10, 0))
	place(st, "goblin", Vector2i(0, 0))  # out of every attack's reach this turn
	var pip := place(st, "pip", Vector2i(19, 0))
	pip.knock_out()
	pip.ko_turns = 1
	var plan := BattleAI.plan(st, odran)
	check(plan.target != pip and plan.cell.x > 10, "too far to revive this turn, so he heads for Pip, not the goblin (got %s)" % plan.cell)
	pip.undead = true
	check(BattleAI.plan(st, odran).cell.x < 10, "ignore a fallen undead ally and pursue the goblin")


func test_goblins_dont_waste_turns_scratching_a_knight() -> void:
	var st := make_state(["0000000000"])
	st.rules = OPENING_RULES
	place(st, "odran", Vector2i(1, 0))
	place(st, "pip", Vector2i(9, 0))
	var gob := place(st, "goblin", Vector2i(2, 0))
	var plan := BattleAI.plan(st, gob)
	check(plan.target == null and plan.cell.x > 2, "skips a 1-damage poke at the knight and runs at Pip (got %s, %s)" % [plan.cell, plan.target])


func test_submerged_ai_never_attacks_or_guards_until_ashore() -> void:
	var st := make_state(["000"], ["www"])
	var odran := place(st, "odran", Vector2i.ZERO)
	var gob := place(st, "goblin", Vector2i(2, 0))
	var plan := BattleAI.plan(st, odran)
	check(plan.target == null and plan.ability == "", "no action from water")
	st.map.set_terrain(Vector2i.RIGHT, "g")
	plan = BattleAI.plan(st, odran)
	check_eq(plan.cell, Vector2i.RIGHT)
	check(plan.target == gob, "can attack a submerged enemy after reaching shore")


func test_taunt_overrides_an_easy_kill_and_the_scratch_rule_until_the_caster_falls() -> void:
	var st := make_state(["000000"])
	var warden := place(st, "rhen", Vector2i.ZERO)
	var gob := place(st, "goblin", Vector2i(3, 0))
	var pip := place(st, "pip", Vector2i(4, 0))
	pip.hp = 1
	gob.move = 1
	warden.def = 999
	check_eq(BattleAI.plan(st, gob).target, pip)
	gob.add_status(st.db, "taunt", 2, warden.id)
	var chase := BattleAI.plan(st, gob)
	check(chase.target == null and chase.cell == Vector2i(2, 0), "pursue the caster, even out of reach")
	gob.cell = chase.cell
	var plan := BattleAI.plan(st, gob)
	check(plan.target == warden and plan.cell == Vector2i.RIGHT, "attack even for one damage")
	warden.knock_out()
	st.begin_turn(gob)
	check(not gob.statuses.has("taunt"))
	check_eq(BattleAI.plan(st, gob).target, pip)
