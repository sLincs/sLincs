extends TestCase


func test_faster_unit_acts_first_and_more_often() -> void:
	var fast := make_unit({"spd": 10, "order": 0})
	var slow := make_unit({"spd": 5, "order": 1})
	var units := [slow, fast]
	var turns := {fast: 0, slow: 0}
	for i in 12:
		var u := TurnQueue.next_actor(units)
		turns[u] += 1
		if i == 0:
			check(u == fast, "fast unit goes first")
		TurnQueue.end_turn(u, true, true)
	check(turns[fast] > turns[slow], "fast unit gets more turns")


func test_ties_use_order() -> void:
	var a := make_unit({"spd": 7, "order": 1})
	var b := make_unit({"spd": 7, "order": 0})
	check(TurnQueue.next_actor([a, b]) == b, "lower order wins ties")


func test_waiting_costs_less() -> void:
	var u := make_unit({"ct": 100})
	TurnQueue.end_turn(u, false, false)
	check_eq(u.ct, 40)
	u.ct = 100
	TurnQueue.end_turn(u, true, true)
	check_eq(u.ct, 0)


func test_dead_units_skip_and_preview_is_pure() -> void:
	var a := make_unit({"spd": 8})
	var dead := make_unit({"spd": 20, "hp": 0})
	var order := TurnQueue.preview([a, dead], 3)
	check_eq(order.size(), 3)
	check(not order.has(dead), "dead units never act")
	check_eq(a.ct, 0, "preview does not change ct")
	check(TurnQueue.next_actor([dead]) == null, "no actor when all are dead")


func test_knocked_out_units_count_down_on_their_turns() -> void:
	var a := make_unit({"spd": 6, "order": 0})
	var down := make_unit({"spd": 6, "order": 1})
	down.knock_out()
	check(TurnQueue.takes_turns(down), "a knocked-out unit still takes countdown turns")
	var order := TurnQueue.preview([a, down], 16)
	check_eq(order.count(down), BattleUnit.KO_TURNS + 1, "preview stops after the turn it perishes on")
	for i in BattleUnit.KO_TURNS:
		check(not down.tick_knockout(), "still counting down")
	check_eq(down.ko_turns, 0, "the count reaches 0 and the unit is still there")
	check(down.tick_knockout(), "the tick after 0 is the end")
	check(not TurnQueue.takes_turns(down), "a perished unit is out of the queue")
