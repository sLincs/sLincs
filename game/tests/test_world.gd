extends TestCase
## Travel, including the boundary between the journey and a disposable BattleState.


func test_world_opens_on_the_west_coast_with_only_valdenhien_visible() -> void:
	var w := WorldTravel.new(GameData.load_all())
	check_eq(w.kingdoms(), PackedStringArray(["valdenhien"]))
	check_eq(w.settlements().size(), 4)
	check_eq(w.next_event().place, w.current)
	check(w.story_here() and w.roads().is_empty())
	check(not w.complete_scene(), "can't confirm past a mandatory battle")
	for id: String in w.db.table("settlements"):
		check(w.point(id).x >= w.position.x)
		check(not w.depart(id))
	var opening := w.make_battle()
	w.accept_result(opening, opening.end_battle("defeat"))
	check_eq(w.completed, 0)
	opening = w.make_battle()
	var result := simulate(opening)
	check_eq(result.result, "victory")
	w.accept_result(opening, result.summary)
	check_eq(w.roads(), PackedStringArray(["salt_road"]))
	check(not w.complete_scene(), "still at Westhaven")
	check(not w.depart("highmere"), "visible but locked")
	check(not w.depart("briarwick"), "unrevealed")
	check(not w.party.member("lincs").gear.has("weapon"), "the sword stays stolen")
	check_eq(w.party.member("lincs").job_level, 2)
	check_eq(w.party.member("odran"), null, "the guest does not join")


func test_world_story_can_be_completed_in_order_and_opens_the_whole_continent() -> void:
	var w := WorldTravel.new(GameData.load_all())
	w.completed = 1
	for i in range(1, w.db.table("world_story").size()):
		var event := w.next_event()
		check_eq(event.order, i + 1)
		check(w.depart(event.place), "reachable: " + event.place)
		check(not w.complete_scene(), "can't trigger the next scene while traveling")
		while not w.steps.is_empty():
			w.reach_vertex(w.rng)
			if not w.encounter.is_empty():
				var b := w.make_battle()
				w.accept_result(b, b.end_battle("victory"))
		check_eq(w.completed, i, "arrival alone never opens a road")
		check(w.complete_scene())
		check_eq(w.kingdoms().size(), [1, 1, 1, 2, 2, 3, 3, 4, 4, 4][w.completed])
	check(w.next_event().is_empty() and not w.complete_scene())
	check_eq(w.settlements().size(), 16)
	for id in w.settlements():
		if id != w.current:
			check(not w.route_to(id).is_empty(), id)
	for kingdom in w.kingdoms():
		var capitals := 0
		for rec: Dictionary in w.db.table("settlements").values():
			if rec.kingdom == kingdom and rec.major:
				capitals += 1
		check_eq(capitals, 1, kingdom)


func test_world_shortest_path_uses_road_length_and_only_open_roads() -> void:
	var w := WorldTravel.new(GameData.load_all())
	w.completed = 2
	var before := w.rng.state
	var path := w.route_to("larkmill")
	check_eq(path.back().road, "lower_track")
	# A huge bend on the direct road makes two shorter roads preferable.
	w.db.get_record("roads", "lower_track").path = [[50, 900, 40]]
	path = w.route_to("larkmill")
	var stops := PackedStringArray()
	for v in path:
		if v.place != "":
			stops.append(v.place)
	check_eq(stops, PackedStringArray(["barleyford", "highmere", "larkmill"]))
	check_eq(path.back().at, w.point("larkmill"), "Mill Run traversed backwards")
	w.db.get_record("roads", "mill_run").after = "royal_seal"
	check_eq(w.route_to("larkmill").back().road, "lower_track", "shorter route locked")
	check_eq(w.rng.state, before, "preview never rolls")


func test_world_both_directions_roll_once_per_spot_and_victory_resumes_travel() -> void:
	var w := WorldTravel.new(GameData.load_all())
	w.completed = 1
	w.db.get_record("roads", "salt_road").path = [[140, 600], [212, 619, 100], [256, 612, 100]]
	var lincs := w.party.member("lincs")
	check(w.party.unequip(w.db, lincs, "weapon"))
	check(w.party.change_job(w.db, lincs, "chemist"))
	var potions := w.party.owned("healing_potion")
	var crossings: Array[Vector2] = []
	for target in ["barleyford", "westhaven"]:
		check(w.depart(target))
		while not w.steps.is_empty():
			w.reach_vertex(w.rng)
			if w.encounter.is_empty():
				continue
			crossings.append(w.position)
			var remaining := w.steps.size()
			check(not w.depart("westhaven"))
			w.reach_vertex(w.rng)
			check_eq(w.steps.size(), remaining, "paused at encounter")
			var b := w.make_battle()
			check_eq(b.find_unit("lincs").job, "chemist")
			check(not "grandfathers_sword" in b.find_unit("lincs").equipment)
			check_eq(b.inventory.healing_potion, potions)
			check_eq(w.make_battle().rng.seed, b.rng.seed, "restart keeps this battle")
			var result := b.end_battle("victory")
			w.accept_result(b, result)
			w.accept_result(b, result)
			potions += 1
			check_eq(w.party.owned("healing_potion"), potions, "one award per encounter")
		check_eq(w.current, target)
		check_eq(w.position, w.point(target))
	check_eq(crossings, [Vector2(212, 619), Vector2(256, 612), Vector2(256, 612), Vector2(212, 619)])
	check_eq(w.completed, 1, "grinding never advances the story")
	check_eq(w.road_wins, 4)
	check_eq(lincs.level, 2)
	check(lincs.level_in("chemist") > 1)


func test_world_encounters_can_miss_and_a_loss_returns_to_last_settlement() -> void:
	var w := WorldTravel.new(GameData.load_all())
	w.completed = 2
	w.db.get_record("roads", "salt_road").path = [[212, 619, 1]]
	w.db.get_record("roads", "kings_road").path = [[403, 579, 100]]
	var before := w.party.to_dict()
	check(w.depart("highmere"))
	w.reach_vertex(w.rng)
	check(w.encounter.is_empty(), "first roll for seed 1 misses")
	w.reach_vertex(w.rng)
	check_eq(w.current, "barleyford")
	check(not w.story_here(), "passing through does not trigger the scene")
	w.reach_vertex(w.rng)
	var battle := w.make_battle()
	battle.inventory.clear()
	w.accept_result(battle, battle.end_battle("defeat"))
	check_eq(w.position, w.point("barleyford"))
	check(w.steps.is_empty() and w.encounter.is_empty())
	check_eq(w.party.to_dict(), before)
	check_eq(w.road_wins, 0)


## The owner's rate: every battle spot starts a fight on 40% of crossings.
func test_world_battle_spots_start_a_fight_on_forty_percent_of_crossings() -> void:
	var w := WorldTravel.new(GameData.load_all())
	for id: String in w.db.table("roads"):
		for v: Array in w.db.get_record("roads", id).path:
			if v.size() == 3:
				check_eq(int(v[2]), 40, id)
	w.completed = 1
	w.db.get_record("roads", "salt_road").path = [[212, 619, 40]]
	var fights := 0
	for i in 1000:
		w.steps = w.route_to("barleyford" if w.current == "westhaven" else "westhaven")
		w.reach_vertex(w.rng)
		if not w.encounter.is_empty():
			fights += 1
			w.encounter = {}
		w.reach_vertex(w.rng)
	check(fights >= 360 and fights <= 440, "%d fights in 1000 crossings" % fights)


func test_world_data_rejects_hidden_endpoints_bad_spots_and_invalid_story_order() -> void:
	var db := GameData.load_all()
	db.get_record("roads", "greenway").after = "opening_ambush"
	db.get_record("roads", "salt_road").path = [[42, 65, 101], "bad point"]
	db.get_record("world_story", "red_road").order = 2
	var errors := "\n".join(db.validate())
	for problem in ["opens before", "whole chance", "expected [x, y]", "consecutive orders"]:
		check(problem in errors, errors)


func test_world_screen_mouse_keys_pad_and_lock_feedback() -> void:
	var screen := WorldScreen.new()
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(screen)
	var chart := screen.chart
	check_eq(chart.selected, "westhaven")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = chart.project(screen.journey.point("highmere"))
	root.push_input(click, true)
	check_eq(chart.selected, "highmere")
	check(screen._action.disabled and "Westhaven" in screen._detail.text)
	click.pressed = false
	root.push_input(click, true)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_B
	pad.pressed = true
	root.push_input(pad)
	check_eq(chart.selected, "westhaven")
	pad.pressed = false
	root.push_input(pad)
	var key := InputEventKey.new()
	key.keycode = KEY_RIGHT
	key.pressed = true
	root.push_input(key)
	check_eq(chart.selected, "barleyford")
	key.pressed = false
	root.push_input(key)
	screen.journey.completed = 1
	screen._suggest()
	check(not screen._action.disabled and "40%" in screen._detail.text)
	screen._action.pressed.emit()
	check(screen._busy and screen._party.disabled)
	check_eq(chart.hero.animation, &"NE")
	screen.free()


func test_world_story_cannot_gate_its_only_access_road() -> void:
	var db := GameData.load_all()
	db.get_record("roads", "salt_road").after = "ford_report"
	check("no road to barleyford" in "\n".join(db.validate()))


func test_world_road_victory_keeps_casualties_and_spent_items() -> void:
	var w := WorldTravel.new(GameData.load_all())
	w.completed = 1
	w.db.get_record("roads", "salt_road").path = [[212, 619, 100]]
	check(w.depart("barleyford"))
	w.reach_vertex(w.rng)
	var b := w.make_battle()
	var pip := b.find_unit("pip")
	pip.hp = 0
	pip.state = BattleUnit.State.KO
	pip.ko_turns = 0
	check(b.tick_knockout(pip))
	b.inventory.erase("revive")
	var old_swords := w.party.owned("practice_sword")
	w.accept_result(b, b.end_battle("victory"))
	check_eq(w.party.owned("revive"), 0)
	check_eq(w.party.member("pip"), null)
	check_eq(w.party.owned("practice_sword"), old_swords)
	w.reach_vertex(w.rng)
	check(w.depart("westhaven"))
	w.reach_vertex(w.rng)
	check_eq(w.make_battle().find_unit("pip"), null)


## The owner's rule: random road battles use small and medium maps. Large and extra large maps
## are kept for special encounters and boss fights.
func test_road_battles_use_only_small_and_medium_maps() -> void:
	var db := GameData.load_all()
	for id: String in db.table("road_battles"):
		var map := BattleMap.load_file(db.get_record("road_battles", id).map)
		check(map.size in WorldTravel.ROAD_MAP_SIZES, "%s uses a %s map" % [id, map.size])
	for big in ["millbrook_weir", "forest_road"]:
		db.get_record("road_battles", "shepherds_fold").map = "res://maps/%s.json" % big
		check("need a small or medium map" in "\n".join(db.validate()), big)


func test_a_road_fight_picks_one_of_the_road_battles_at_random() -> void:
	var w := WorldTravel.new(GameData.load_all())
	w.completed = 1
	w.db.get_record("roads", "salt_road").path = [[212, 619, 100]]
	var pool := {}
	for id: String in w.db.get_record("roads", "salt_road").battles:
		pool[w.db.get_record("road_battles", id).map] = true
	var seen := {}
	for i in 40:
		w.steps = w.route_to("barleyford" if w.current == "westhaven" else "westhaven")
		w.reach_vertex(w.rng)
		check(pool.has(w.encounter.map), w.encounter.map)
		seen[w.encounter.map] = true
		w.encounter = {}
		w.reach_vertex(w.rng)
	check_eq(seen.size(), pool.size(), "every battle on the road comes up")
	check(pool.size() > 1)


func test_shadows_stay_on_chapter_title_and_town_but_not_the_region_or_submenus() -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var screen := WorldScreen.new()
	root.add_child(screen)
	check(screen._chapter.get_theme_color("font_shadow_color").a > 0)
	check_eq(screen._kingdom.get_theme_color("font_shadow_color").a, 0.0)
	check_eq(screen._here.get_theme_color("font_shadow_color").a, 0.0)
	var town := TownMenu.new(screen.journey, screen._art)
	screen.add_child(town)
	check(town.reason.get_theme_color("font_shadow_color").a > 0)
	screen.free()

	var title := TitleScreen.new()
	root.add_child(title)
	check(title._note.get_theme_color("font_shadow_color").a > 0)
	check(title._header.texture != null)
	title._open_options()
	check(not title._header.visible)
	check_eq(title.page.get_theme_color("font_shadow_color", "Label").a, 0.0)
	title._close_page()
	check(title._header.visible)
	title.free()
