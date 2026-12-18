extends TestCase
## Items in battle: the Item and Throw commands, potion splash, clear throws, the undead, gems,
## chests, the lucky tile and victory spoils. Real content tables.


static func _sorted(cells: Array) -> Array:
	var out := cells.duplicate()
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


static func _hit(results: Array) -> Array:
	return results.map(func(r: Dictionary) -> String: return r.unit.id)


func test_item_and_throw_are_learned_by_their_jobs() -> void:
	var st := make_state(["0000"])
	var pip := place(st, "pip", Vector2i(0, 0))
	var kestrel := place(st, "kestrel", Vector2i(1, 0))
	var odran := place(st, "odran", Vector2i(2, 0))
	check_eq(ids(st.commands_for(pip, false, false)), ["move", "attack", "item", "swap", "skip"], "Squires learn Item")
	check_eq(ids(st.commands_for(kestrel, false, false)), ["move", "attack", "skill", "throw", "swap", "skip"], "Skirmishers learn Throw")
	var odran_menu := ids(st.commands_for(odran, false, false))
	check(not "item" in odran_menu and not "throw" in odran_menu, "the White Knight learns neither")
	st.inventory = {"healing_potion": 2, "iron_blade": 1, "throwing_knife": 3, "grandfathers_sword": 1, "leather_cap": 1, "elixir_potion": 1}
	var throws := st.options_for(kestrel, "throw")
	check_eq(ids(throws), ["healing_potion", "iron_blade", "throwing_knife", "elixir_potion"], "potions, weapons and throwing items; never the heirloom or a cap")
	check_eq(throws.map(func(o: Dictionary) -> bool: return o.enabled), [true, true, true, false], "a potion with no battle effect stays greyed out")
	check_eq(ids(st.options_for(pip, "item")), ["healing_potion", "elixir_potion"])
	check(st.options_for(pip, "throw").is_empty(), "no Throw without the skill")
	check(st.options_for(kestrel, "item").is_empty(), "no Item without the skill")
	check(not st.can_use_item(kestrel, pip.cell, "healing_potion", "item"))
	check(st.can_use_item(kestrel, odran.cell, "throwing_knife", "throw"))


func test_item_reaches_yourself_and_the_four_tiles_beside_you() -> void:
	var st := make_state(["00000", "00000", "00000", "00000", "00000"])
	var pip := place(st, "pip", Vector2i(2, 2))
	check_eq(_sorted(st.item_cells(pip, "item")), [Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3)])
	var high := make_state(["000", "030", "000"])
	var lys := place(high, "lys", Vector2i(0, 1))
	check(not Vector2i(1, 1) in high.item_cells(lys, "item"), "too steep to hand over a potion")


func test_a_potion_splashes_the_tiles_beside_its_target_friend_or_foe() -> void:
	var st := make_state(["00000", "00000", "00000"])
	var pip := place(st, "pip", Vector2i(1, 1))
	var lincs := place(st, "lincs", Vector2i(2, 1))
	var lys := place(st, "lys", Vector2i(2, 0))
	var imani := place(st, "imani", Vector2i(3, 1))
	var gob := place(st, "goblin", Vector2i(2, 2))
	var far := place(st, "goblin", Vector2i(3, 2))
	for u in st.units:
		u.hp -= 15
	st.inventory = {"healing_potion": 1}
	var forecast := st.forecast_item(pip, lincs.cell, "healing_potion", "item")
	check_eq(_hit(forecast), [lincs.id, lys.id, pip.id, imani.id, gob.id], "the target first, then the tiles beside it")
	var out := st.use_item(pip, lincs.cell, "healing_potion", "item")
	check(out.valid)
	for r: Dictionary in out.results:
		check(r.kind == "heal" and r.change > 0, "%s is healed" % r.unit.id)
	check_eq(gob.hp, gob.max_hp - 15 + int(out.results[4].change), "the goblin in the splash is healed too")
	check_eq(far.hp, far.max_hp - 15, "a diagonal tile is outside the splash")
	check(st.inventory.is_empty(), "the potion is used up")
	check_eq(pip.facing, Vector2i.RIGHT, "turns to face the target")
	check(not st.use_item(pip, lincs.cell, "healing_potion", "item").valid, "none left")


func test_throws_reach_four_tiles_unless_something_blocks_them() -> void:
	var st := make_state(["0000000"])
	var kes := place(st, "kestrel", Vector2i(0, 0))
	check_eq(_sorted(st.item_cells(kes, "throw")), [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)], "1 to 4 tiles, not your own")
	var woods := make_state(["000000"], ["ggtggg"])
	kes = place(woods, "kestrel", Vector2i(0, 0))
	var cells := woods.item_cells(kes, "throw")
	check(Vector2i(1, 0) in cells and not Vector2i(3, 0) in cells and not Vector2i(4, 0) in cells, "a tree blocks everything behind it")
	var crowd := make_state(["00000"])
	kes = place(crowd, "kestrel", Vector2i(0, 0))
	place(crowd, "goblin", Vector2i(1, 0))
	place(crowd, "goblin", Vector2i(2, 0))
	var back := place(crowd, "goblin", Vector2i(3, 0))
	crowd.inventory = {"throwing_knife": 1}
	check(crowd.can_use_item(kes, back.cell, "throwing_knife", "throw"), "a throw arcs over units")
	var wall := make_state(["00300"])
	kes = place(wall, "kestrel", Vector2i(0, 0))
	check(not Vector2i(4, 0) in wall.item_cells(kes, "throw"), "ground 3 steps above the line blocks it")
	var bump := make_state(["00200"])
	kes = place(bump, "kestrel", Vector2i(0, 0))
	check(Vector2i(4, 0) in bump.item_cells(kes, "throw"), "a throw clears 2 steps")
	var cliff := make_state(["04", "03"])
	kes = place(cliff, "kestrel", Vector2i(0, 0))
	cells = cliff.item_cells(kes, "throw")
	check(not Vector2i(1, 0) in cells and Vector2i(1, 1) in cells, "4 steps up is too far, 3 is fine")


func test_a_thrown_weapon_hits_as_if_wielded_and_is_used_up() -> void:
	var st := make_state(["0000"])
	var kes := place(st, "kestrel", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(3, 0))
	gob.facing = Vector2i.LEFT
	gob.max_hp = 999
	gob.hp = 999
	st.inventory = {"hatchet": 1, "iron_blade": 1}
	check_eq(st.thrown_offense(kes, st.db.get_record("items", "hatchet")), kes.atk - 4 + 6, "the hatchet's ATK replaces the iron blade's")
	var f: Dictionary = st.forecast_item(kes, gob.cell, "hatchet", "throw")[0].forecast
	var expected := Combat.compute_on_map(st.map, kes, gob, {"kind": "physical", "power": 1.0, "offense": kes.atk + 2})
	check_eq([f.kind, f["min"], f.miss, f.dodge, f.block], ["physical", expected, 5, 10, 10], "physical, with the Throw skill's chances")
	st.rules = [{"hit": 100}]
	var out := st.use_item(kes, gob.cell, "hatchet", "throw")
	check(out.valid and out.results.size() == 1 and out.results[0].change < 0, "the hatchet hits")
	check_eq(st.inventory, {"iron_blade": 1}, "thrown items are used up")
	check(st.can_use_item(kes, gob.cell, "iron_blade", "throw"), "any weapon can be thrown")


func test_thrown_potions_and_flasks_splash_where_they_land() -> void:
	var st := make_state(["000000", "000000"])
	var kes := place(st, "kestrel", Vector2i(0, 0))
	var lys := place(st, "lys", Vector2i(3, 0))
	var pip := place(st, "pip", Vector2i(3, 1))
	var gob := place(st, "goblin", Vector2i(4, 0))
	lys.hp = 5
	pip.hp = 5
	st.inventory = {"healing_potion": 1, "fire_flask": 1}
	var healed := st.use_item(kes, lys.cell, "healing_potion", "throw")
	check_eq(_hit(healed.results), [lys.id, gob.id, pip.id])
	check(lys.hp > 5 and pip.hp > 5, "a thrown potion heals where it lands")
	st.rules = [{"hit": 100}]
	var burned := st.use_item(kes, lys.cell, "fire_flask", "throw")
	check_eq(_hit(burned.results), [lys.id, gob.id, pip.id])
	for r: Dictionary in burned.results:
		check(r.kind == "magical" and r.change < 0, "%s burns" % r.unit.id)
	check(burned.results[0].friendly and not burned.results[1].friendly, "friendly fire")
	check(st.inventory.is_empty())


func test_healing_hurts_the_undead() -> void:
	var st := make_state(["000", "000"])
	st.db.tables["jobs"]["goblin"]["undead"] = true
	var pip := place(st, "pip", Vector2i(0, 0))
	var bones := place(st, "goblin", Vector2i(1, 0))
	var lys := place(st, "lys", Vector2i(2, 0))
	var wren := place(st, "wren", Vector2i(0, 1))
	lys.status_effects["undead"] = true
	check(bones.is_undead() and lys.is_undead() and not pip.is_undead(), "undead by job or by battle effect")
	pip.hp -= 10
	st.inventory = {"healing_potion": 1}
	var f := st.forecast_item(pip, bones.cell, "healing_potion", "item")
	check_eq(f.map(func(e: Dictionary) -> String: return e.forecast.kind), ["harm", "heal", "harm"])
	check(Combat.ko_chance(f[0].forecast, 1) > 0, "healing can finish off the undead")
	var before := [bones.hp, pip.hp, lys.hp]
	var out := st.use_item(pip, bones.cell, "healing_potion", "item")
	check(out.results[0].change < 0 and bones.hp < before[0], "the potion burns the undead goblin")
	check(pip.hp > before[1] and lys.hp < before[2], "Pip heals, the undead squire burns")
	check_eq(st.forecast(wren, lys, "mend").kind, "harm", "Mend burns an undead ally")
	check_eq(BattleAI.score(st, wren, lys, "mend"), -INF, "the AI never burns an ally")


func test_a_revive_raises_the_living_and_burns_the_undead() -> void:
	var st := make_state(["000", "000"])
	st.db.tables["jobs"]["goblin"]["undead"] = true
	var pip := place(st, "pip", Vector2i(1, 1))
	var imani := place(st, "imani", Vector2i(1, 0))
	var ghoul := place(st, "goblin", Vector2i(0, 0))
	var lys := place(st, "lys", Vector2i(2, 0))
	var husk := place(st, "toma", Vector2i(2, 1))
	lys.status_effects["undead"] = true
	husk.status_effects["undead"] = true
	for u in [imani, ghoul, husk]:
		u.knock_out()
	check(st.can_target(pip, imani, st.ability("second_dawn")))
	check(not st.can_target(pip, husk, st.ability("second_dawn")), "nothing revives the undead")
	st.inventory = {"revive": 1}
	var hp := lys.hp
	var out := st.use_item(pip, imani.cell, "revive", "item")
	check_eq(out.results.map(func(r: Dictionary) -> Array: return [r.unit.id, r.kind]), [[imani.id, "revive"], [lys.id, "harm"]])
	check(imani.is_alive(), "the knocked-out squire gets up")
	check(ghoul.is_down(), "the undead goblin stays down")
	check(lys.hp < hp, "the undead squire burns")


func test_the_fallen_leave_a_gem_that_only_the_party_picks_up() -> void:
	var st := make_state(["00000", "00000"])
	var pip := place(st, "pip", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(2, 0))
	var other := place(st, "goblin", Vector2i(2, 1))
	gob.knock_out()
	for i in BattleUnit.KO_TURNS:
		st.tick_knockout(gob)
	check(st.pickups.is_empty(), "no gem while the countdown runs")
	check(st.tick_knockout(gob), "perished")
	check_eq(st.pickups.size(), 1)
	var gem := st.pickups[0]
	check_eq([gem.kind, gem.cell, gem.loot, gem.from, gem.team], ["gem", Vector2i(2, 0), "goblin_gem", "Goblin", "enemy"])
	check(st.unit_at(gem.cell) == null, "the body is gone")
	check(st.stop_cells(pip).has(gem.cell), "a gem never blocks a path")
	check(st.move_unit(other, [Vector2i(2, 1), Vector2i(2, 0), Vector2i(3, 0)]).is_empty(), "an enemy walks past it")
	check_eq(st.pickups.size(), 1)
	var combat_rolls := st.rng.state
	var loot_rolls := st.loot_rng.state
	var picked := st.move_unit(pip, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1)])
	check_eq(picked.size(), 1, "walking over it is enough")
	var item: String = picked[0].item
	check(picked[0].unit == pip and picked[0].pickup == gem)
	check(item == "" or st.db.get_record("loot", "goblin_gem").items.has(item), "an item from the goblin's table")
	check_eq(st.inventory, {} if item == "" else {item: 1})
	check(st.pickups.is_empty(), "the gem is gone")
	check(st.loot_rng.state != loot_rolls and st.rng.state == combat_rolls, "loot never touches combat rolls")
	pip.knock_out()
	for i in BattleUnit.KO_TURNS + 1:
		st.tick_knockout(pip)
	check_eq([st.pickups[0].loot, st.pickups[0].team], ["ally_gem", "player"], "a fallen squire leaves a gem too")


func test_chests_and_the_lucky_tile_scatter_by_seed() -> void:
	var db := GameData.load_all()
	var def := BattleState.load_battle("res://battles/opening_ambush.json")
	var where := func(st: BattleState) -> Array: return st.pickups.map(func(p: Dictionary) -> Array: return [p.kind, p.cell])
	var a := BattleState.from_battle(db, def, 1)
	var b := BattleState.from_battle(db, def, 1)
	var c := BattleState.from_battle(db, def, 2)
	check_eq(a.pickups.map(func(p: Dictionary) -> String: return p.kind), ["chest", "chest", "lucky"])
	check_eq(where.call(a), where.call(b), "the same seed, the same tiles")
	check(where.call(a) != where.call(c), "another seed scatters them elsewhere")
	var fresh := RandomNumberGenerator.new()
	fresh.seed = 1
	check_eq(a.rng.state, fresh.state, "placing them used no combat roll")
	for p in a.pickups:
		var walkable: bool = db.get_record("terrain", a.map.terrain_at(p.cell)).get("walkable", true)
		check(walkable and not a.is_submerged(p.cell) and a.unit_at(p.cell) == null and not p.cell in a.map.player_spawns, "%s on a free tile" % p.kind)
	def.chests = [{"loot": "forest_chest", "cell": [13, 14]}]
	def.lucky = ""
	check_eq(where.call(BattleState.from_battle(db, def)), [["chest", Vector2i(13, 14)]], "a chest with a cell stays put; no lucky tile")


func test_walking_onto_chests_and_the_lucky_tile_opens_them() -> void:
	var st := make_state(["0000"])
	var pip := place(st, "pip", Vector2i(0, 0))
	place(st, "goblin", Vector2i(3, 0))
	st.add_pickup("chest", Vector2i(1, 0), "forest_road_spoils")
	st.add_pickup("lucky", Vector2i(2, 0), "lucky_tile")
	var picked := st.move_unit(pip, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)])
	check_eq(picked.map(func(p: Dictionary) -> String: return p.pickup.kind), ["chest", "lucky"])
	check_eq(picked[0].item, "healing_potion")
	check(st.db.get_record("loot", "lucky_tile").items.has(picked[1].item), "the lucky tile always holds something")
	check_eq(st.found, PackedStringArray(["healing_potion", picked[1].item]))
	check(st.pickups.is_empty())


func test_winning_rolls_the_battle_rewards() -> void:
	var db := GameData.load_all()
	var def := BattleState.load_battle("res://battles/opening_ambush.json")
	var st := BattleState.from_battle(db, def)
	var potions := int(st.inventory.healing_potion)
	var summary := st.end_battle("victory")
	check("healing_potion" in summary.spoils, "Forest Road always pays a potion")
	check_eq(int(st.inventory.healing_potion), potions + summary.spoils.count("healing_potion"))
	var lost := BattleState.from_battle(db, def)
	check(lost.end_battle("defeat").spoils.is_empty(), "no spoils for a defeat")


func test_battle_files_name_known_loot() -> void:
	var db := GameData.load_all()
	var def := BattleState.load_battle("res://battles/opening_ambush.json")
	check(BattleState.validate_battle(db, def).is_empty())
	def.chests = [{"loot": "nope"}, {"loot": "forest_chest", "cell": [99, 99]}, {"loot": "forest_chest", "cell": 3}]
	def.lucky = "missing"
	def.rewards = ["gone"]
	var errors := "\n".join(BattleState.validate_battle(db, def))
	for expected in ["needs a known loot table", "(99, 99) is not a walkable tile", "a cell is [x, z], got 3", "lucky: unknown loot table 'missing'", "rewards: unknown loot table 'gone'"]:
		check(expected in errors, "missing '%s' in %s" % [expected, errors])


func test_the_forecast_names_foes_and_the_undead_in_the_splash() -> void:
	var st := make_state(["000"])
	var pip := place(st, "pip", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(1, 0))
	var lys := place(st, "lys", Vector2i(2, 0))
	lys.status_effects["undead"] = true
	st.inventory = {"healing_potion": 1}
	var hud := BattleHud.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	hud.show_item_forecast(pip, "Healing Potion", st.forecast_item(pip, gob.cell, "healing_potion", "item"))
	var text := hud._forecast.get_parsed_text()
	for phrase in ["Healing Potion", "Goblin", "Foe!", "Pip", "+", "Lys", "damage", "Undead"]:
		check(phrase in text, "missing %s in %s" % [phrase, text])
	hud.free()
