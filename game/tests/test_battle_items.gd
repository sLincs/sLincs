extends TestCase
## Items in battle: the Item and Throw Item commands, potion splash, clear throws, the undead, gems,
## chests, the lucky tile and victory spoils. Real content tables.


static func _sorted(cells: Array) -> Array:
	var out := cells.duplicate()
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


static func _hit(results: Array) -> Array:
	return results.map(func(r: Dictionary) -> String: return r.unit.id)


func test_chemist_commands_follow_job_level() -> void:
	var st := make_state(["00"])
	var ally := place(st, "pip", Vector2i.RIGHT)
	st.inventory = {"healing_potion": 1}
	for job in st.db.table("jobs"):
		if job != "chemist":
			var skills := BattleUnit.learned_skills(st.db, job, 99)
			check(not "item" in skills and not "throw" in skills, job)
	for level in [1, 2, 3, 5, 6, 7]:
		var rec := {"job": "chemist", "team": "player", "level": 50, "job_level": level}
		var u := BattleUnit.from_record(st.db, rec, "chemist")
		var menu := st.commands_for(u, false, false)
		for command in ["item", "throw"]:
			var unlocked: bool = level >= (3 if command == "item" else 6)
			var label := "%s at job level %d" % [command, level]
			check_eq(command in ids(menu), unlocked, label)
			check_eq(not st.options_for(u, command).is_empty(), unlocked, label)
			check_eq(st.can_use_item(u, ally.cell, "healing_potion", command), unlocked, label)
			check(not command in u.abilities, "passives aren't cast directly")
			if not unlocked:
				check(not st.use_item(u, ally.cell, "healing_potion", command).valid, label)
		if level == 6:
			check_eq(menu.map(func(e: Dictionary) -> String: return e.label),
				["Move", "Attack", "Item", "Throw Item", "Swap", "Skip"])
	check_eq(st.inventory, {"healing_potion": 1})


func test_potion_amount_does_not_depend_on_magic() -> void:
	var st := make_state(["00"])
	var user := place(st, "practice_chemist", Vector2i.ZERO)
	var ally := place(st, "lys", Vector2i.RIGHT)
	st.inventory = {"healing_potion": 2}
	for command in ["item", "throw"]:
		user.mag = 1 if command == "item" else 99
		ally.hp = 1
		var f: Dictionary = st.forecast_item(user, ally.cell, "healing_potion", command)[0].forecast
		check_eq([f["min"], f["max"]], [7, 7])
		check_eq(st.use_item(user, ally.cell, "healing_potion", command).results[0].change, 7)


func test_chemist_practice_has_four_fixed_sizes_for_each_restoration() -> void:
	var db := GameData.load_all()
	var practice := BattleState.load_battle("res://dev/chemist.json")
	check(BattleState.validate_battle(db, practice).is_empty())
	var st := BattleState.from_battle(db, practice)
	var user := st.find_unit("practice_chemist")
	var ally := st.find_unit("wren")
	var opening := BattleState.load_battle("res://battles/opening_ambush.json")
	ally.max_hp = 200
	ally.max_mp = 100
	user.mp = 0
	for family in ["healing_potion", "elixir_potion", "rejuvenation_potion"]:
		var last := 0
		for prefix in ["", "large_", "super_", "huge_"]:
			var id: String = prefix + family
			var item := db.get_record("items", id)
			check_eq(item.name, id.capitalize(), id)
			check_eq(opening.inventory.has(id), prefix == "", "only the base size starts in the story")
			var hp := int(item.restore_hp)
			var mp := int(item.restore_mp)
			check_eq(hp > 0, family != "elixir_potion")
			check_eq(mp > 0, family != "healing_potion")
			check(hp + mp > last, "%s is stronger" % id)
			last = hp + mp
			for command in BattleState.ITEM_COMMANDS:
				ally.hp = 1
				ally.mp = 0
				user.mag = 1 if command == "item" else 99
				var f: Dictionary = st.forecast_item(user, ally.cell, id, command)[0].forecast
				check_eq([f.kind, f["min"], f["max"], f.restore_mp], ["heal", hp, hp, mp], id)
				var result: Dictionary = st.use_item(user, ally.cell, id, command).results[0]
				check_eq([result.change, result.mp_change, ally.hp, ally.mp], [hp, mp, 1 + hp, mp], id)
			check_eq(st.inventory[id], 1, id)
	for base in ["revive", "anti_poison_potion", "wake_up_potion", "charm_reversal_potion", "remove_slow_potion"]:
		for prefix in ["large_", "super_", "huge_"]:
			check(db.get_record("items", prefix + base).is_empty(), "single size for " + base)


func test_mp_restoration_caps_and_splashes_without_reversing_on_undead() -> void:
	var st := make_state(["000"])
	var user := place(st, "practice_chemist", Vector2i.ZERO)
	var ally := place(st, "lys", Vector2i.RIGHT)
	var foe := place(st, "goblin", Vector2i(2, 0))
	ally.status_effects["undead"] = true
	ally.mp = 0
	user.mp -= 2
	st.inventory = {"elixir_potion": 1, "rejuvenation_potion": 1}
	var elixir := st.use_item(user, ally.cell, "elixir_potion", "throw")
	check_eq(elixir.results.map(func(r: Dictionary) -> int: return r.mp_change), [5, 2, 0])
	check_eq([ally.hp, ally.mp, user.mp, foe.mp], [ally.max_hp, 5, user.max_mp, 0])
	foe.hp -= 1
	var combined := st.use_item(user, ally.cell, "rejuvenation_potion", "item")
	check_eq([combined.results[0].change, combined.results[0].mp_change], [-7, 3])
	check_eq([ally.hp, ally.mp, foe.hp], [ally.max_hp - 7, ally.max_mp, foe.max_hp])


func test_skills_heal_and_revive_undead_allies() -> void:
	var st := make_state(["000"])
	var mage := place(st, "wren", Vector2i.ZERO)
	var ally := place(st, "lys", Vector2i.RIGHT)
	var knight := place(st, "odran", Vector2i(2, 0))
	ally.status_effects["undead"] = true
	ally.hp = 1
	check_eq(st.forecast(mage, ally, "mend").kind, "heal")
	check(BattleAI.score(st, mage, ally, "mend") > 0)
	check(st.perform(mage, ally, "mend").change > 0)
	ally.knock_out()
	ally.ko_turns = 0
	check(st.can_target(knight, ally, st.ability("second_dawn")))
	check_eq(st.forecast(knight, ally, "second_dawn").kind, "revive")
	check(BattleAI.score(st, knight, ally, "second_dawn") > 0)
	check(st.perform(knight, ally, "second_dawn").valid and ally.is_alive())
	check_eq(ally.hp, 20)
	check(ally.is_undead() and st.pickups.is_empty())


func test_only_the_chemist_can_use_the_stash_in_battle() -> void:
	var st := make_state(["0000"])
	var chemist := place(st, "practice_chemist", Vector2i.ZERO)
	var pip := place(st, "pip", Vector2i.RIGHT)
	var kestrel := place(st, "kestrel", Vector2i(2, 0))
	var odran := place(st, "odran", Vector2i(3, 0))
	st.inventory = {"healing_potion": 2, "iron_blade": 1, "throwing_knife": 3, "grandfathers_sword": 1, "leather_cap": 1, "anti_poison_potion": 1}
	for u in [pip, kestrel, odran]:
		for command in BattleState.ITEM_COMMANDS:
			check(not command in ids(st.commands_for(u, false, false)))
			check(st.options_for(u, command).is_empty())
			check(not st.can_use_item(u, kestrel.cell, "healing_potion", command))
	var throws := st.options_for(chemist, "throw")
	check_eq(ids(throws), ["healing_potion", "iron_blade", "throwing_knife", "anti_poison_potion"], "potions, weapons and throwing items, excluding the heirloom and cap")
	check_eq(throws.map(func(o: Dictionary) -> bool: return o.enabled), [true, true, true, false], "a potion with no battle effect stays greyed out")
	check_eq(ids(st.options_for(chemist, "item")), ["healing_potion", "anti_poison_potion"])
	check(st.can_use_item(chemist, odran.cell, "throwing_knife", "throw"))


func test_item_reaches_yourself_and_the_four_tiles_beside_you() -> void:
	var st := make_state(["00000", "00000", "00000", "00000", "00000"])
	var chemist := place(st, "practice_chemist", Vector2i(2, 2))
	check_eq(_sorted(st.item_cells(chemist, "item")), [Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3)])
	var high := make_state(["000", "030", "000"])
	var other := place(high, "practice_chemist", Vector2i(0, 1))
	check(not Vector2i(1, 1) in high.item_cells(other, "item"), "too steep to hand over a potion")


func test_a_potion_splashes_the_tiles_beside_its_target_friend_or_foe() -> void:
	var st := make_state(["00000", "00000", "00000"])
	var chemist := place(st, "practice_chemist", Vector2i(1, 1))
	var lincs := place(st, "lincs", Vector2i(2, 1))
	var lys := place(st, "lys", Vector2i(2, 0))
	var imani := place(st, "imani", Vector2i(3, 1))
	var gob := place(st, "goblin", Vector2i(2, 2))
	var far := place(st, "goblin", Vector2i(3, 2))
	for u in st.units:
		u.hp -= 15
	st.inventory = {"healing_potion": 1}
	var forecast := st.forecast_item(chemist, lincs.cell, "healing_potion", "item")
	check_eq(_hit(forecast), [lincs.id, lys.id, chemist.id, imani.id, gob.id], "the target first, then the tiles beside it")
	var out := st.use_item(chemist, lincs.cell, "healing_potion", "item")
	check(out.valid)
	for r: Dictionary in out.results:
		check(r.kind == "heal" and r.change > 0, "%s is healed" % r.unit.id)
	check_eq(gob.hp, gob.max_hp - 15 + int(out.results[4].change), "the goblin in the splash is healed too")
	check_eq(far.hp, far.max_hp - 15, "a diagonal tile is outside the splash")
	check(st.inventory.is_empty(), "the potion is used up")
	check_eq(chemist.facing, Vector2i.RIGHT, "turns to face the target")
	check(not st.use_item(chemist, lincs.cell, "healing_potion", "item").valid, "none left")


func test_throws_reach_four_tiles_unless_something_blocks_them() -> void:
	var st := make_state(["0000000"])
	var chemist := place(st, "practice_chemist", Vector2i(0, 0))
	check_eq(_sorted(st.item_cells(chemist, "throw")), [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)], "1 to 4 tiles, not your own")
	var woods := make_state(["000000"], ["ggtggg"])
	chemist = place(woods, "practice_chemist", Vector2i(0, 0))
	var cells := woods.item_cells(chemist, "throw")
	check(Vector2i(1, 0) in cells and not Vector2i(3, 0) in cells and not Vector2i(4, 0) in cells, "a tree blocks everything behind it")
	var crowd := make_state(["00000"])
	chemist = place(crowd, "practice_chemist", Vector2i(0, 0))
	place(crowd, "goblin", Vector2i(1, 0))
	place(crowd, "goblin", Vector2i(2, 0))
	var back := place(crowd, "goblin", Vector2i(3, 0))
	crowd.inventory = {"throwing_knife": 1}
	check(crowd.can_use_item(chemist, back.cell, "throwing_knife", "throw"), "a throw arcs over units")
	var wall := make_state(["00300"])
	chemist = place(wall, "practice_chemist", Vector2i(0, 0))
	check(not Vector2i(4, 0) in wall.item_cells(chemist, "throw"), "ground 3 steps above the line blocks it")
	var bump := make_state(["00200"])
	chemist = place(bump, "practice_chemist", Vector2i(0, 0))
	check(Vector2i(4, 0) in bump.item_cells(chemist, "throw"), "a throw clears 2 steps")
	var cliff := make_state(["04", "03"])
	chemist = place(cliff, "practice_chemist", Vector2i(0, 0))
	cells = cliff.item_cells(chemist, "throw")
	check(not Vector2i(1, 0) in cells and Vector2i(1, 1) in cells, "4 steps up is too far, 3 is fine")


func test_a_thrown_weapon_hits_as_if_wielded_and_is_used_up() -> void:
	var st := make_state(["0000"])
	var chemist := place(st, "practice_chemist", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(3, 0))
	gob.facing = Vector2i.LEFT
	gob.max_hp = 999
	gob.hp = 999
	st.inventory = {"hatchet": 1, "iron_blade": 1}
	check_eq(st.thrown_offense(chemist, st.db.get_record("items", "hatchet")), chemist.atk - 4 + 6, "the hatchet's ATK replaces the iron blade's")
	var f: Dictionary = st.forecast_item(chemist, gob.cell, "hatchet", "throw")[0].forecast
	var expected := Combat.compute_on_map(st.map, chemist, gob, {"kind": "physical", "power": 1.0, "offense": chemist.atk + 2})
	check_eq([f.kind, f["min"], f.miss, f.dodge, f.block], ["physical", expected, 5, 10, 10], "physical, with the Throw Item skill's chances")
	st.rules = [{"hit": 100}]
	var out := st.use_item(chemist, gob.cell, "hatchet", "throw")
	check(out.valid and out.results.size() == 1 and out.results[0].change < 0, "the hatchet hits")
	check_eq(st.inventory, {"iron_blade": 1}, "thrown items are used up")
	check(st.can_use_item(chemist, gob.cell, "iron_blade", "throw"), "any weapon can be thrown")


func test_thrown_potions_and_flasks_splash_where_they_land() -> void:
	var st := make_state(["000000", "000000"])
	var chemist := place(st, "practice_chemist", Vector2i(0, 0))
	var lys := place(st, "lys", Vector2i(3, 0))
	var pip := place(st, "pip", Vector2i(3, 1))
	var gob := place(st, "goblin", Vector2i(4, 0))
	lys.hp = 5
	pip.hp = 5
	st.inventory = {"healing_potion": 1, "fire_flask": 1}
	var healed := st.use_item(chemist, lys.cell, "healing_potion", "throw")
	check_eq(_hit(healed.results), [lys.id, gob.id, pip.id])
	check(lys.hp > 5 and pip.hp > 5, "a thrown potion heals where it lands")
	st.rules = [{"hit": 100}]
	var burned := st.use_item(chemist, lys.cell, "fire_flask", "throw")
	check_eq(_hit(burned.results), [lys.id, gob.id, pip.id])
	for r: Dictionary in burned.results:
		check(r.kind == "magical" and r.change < 0, "%s burns" % r.unit.id)
	check(burned.results[0].friendly and not burned.results[1].friendly, "friendly fire")
	check(st.inventory.is_empty())


func test_healing_items_hurt_the_undead() -> void:
	var st := make_state(["000", "000"])
	st.db.tables["jobs"]["goblin"]["undead"] = true
	var chemist := place(st, "practice_chemist", Vector2i(0, 0))
	var bones := place(st, "goblin", Vector2i(1, 0))
	var lys := place(st, "lys", Vector2i(2, 0))
	lys.status_effects["undead"] = true
	check(bones.is_undead() and lys.is_undead() and not chemist.is_undead(), "undead by job or by battle effect")
	chemist.hp -= 10
	st.inventory = {"healing_potion": 1}
	var f := st.forecast_item(chemist, bones.cell, "healing_potion", "item")
	check_eq(f.map(func(e: Dictionary) -> String: return e.forecast.kind), ["harm", "heal", "harm"])
	check(Combat.ko_chance(f[0].forecast, 1) > 0, "healing can finish off the undead")
	var before := [bones.hp, chemist.hp, lys.hp]
	var out := st.use_item(chemist, bones.cell, "healing_potion", "item")
	check(out.results[0].change < 0 and bones.hp < before[0], "the potion burns the undead goblin")
	check(chemist.hp > before[1] and lys.hp < before[2], "The Chemist heals, the undead squire burns")


func test_a_revive_item_raises_the_living_and_burns_the_undead() -> void:
	var st := make_state(["000", "000"])
	st.db.tables["jobs"]["goblin"]["undead"] = true
	var chemist := place(st, "practice_chemist", Vector2i(1, 1))
	var imani := place(st, "imani", Vector2i(1, 0))
	var ghoul := place(st, "goblin", Vector2i(0, 0))
	var lys := place(st, "lys", Vector2i(2, 0))
	lys.status_effects["undead"] = true
	imani.max_hp = 120
	for u in [imani, ghoul]:
		u.knock_out()
	st.inventory = {"revive": 1}
	var hp := lys.hp
	var out := st.use_item(chemist, imani.cell, "revive", "item")
	check_eq(out.results.map(func(r: Dictionary) -> Array: return [r.unit.id, r.kind]), [[imani.id, "revive"], [lys.id, "harm"]])
	check(imani.is_alive() and imani.hp == 20, "the knocked-out squire gets a fixed amount of HP")
	check(ghoul.is_down(), "the undead goblin stays down")
	check_eq(lys.hp, hp - 20, "the undead squire burns")


func test_the_fallen_leave_a_gem_that_only_the_party_picks_up() -> void:
	var st := make_state(["00000", "00000"])
	var pip := place(st, "pip", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(2, 0))
	var other := place(st, "goblin", Vector2i(2, 1))
	gob.knock_out()
	for i in BattleUnit.KO_TURNS:
		st.tick_knockout(gob)
	check_eq(gob.ko_turns, 0)
	check(gob.is_down() and st.pickups.is_empty(), "still revivable at zero, no gem")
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
	var opening := BattleState.from_battle(db, def, 1)
	check_eq(opening.pickups.map(func(p: Dictionary) -> String: return p.kind), ["chest", "chest"], "no lucky tile unless requested")
	def.lucky = "lucky_tile"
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
	var chemist := place(st, "practice_chemist", Vector2i(0, 0))
	var gob := place(st, "goblin", Vector2i(1, 0))
	var lys := place(st, "lys", Vector2i(2, 0))
	lys.status_effects["undead"] = true
	st.inventory = {"healing_potion": 1}
	var hud := BattleHud.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	hud.show_item_forecast(chemist, "Healing Potion", st.forecast_item(chemist, gob.cell, "healing_potion", "item"))
	var text := hud._forecast.get_parsed_text()
	for phrase in ["Healing Potion", "Goblin", "Foe!", "Chemist", "+", "Lys", "damage", "Undead"]:
		check(phrase in text, "missing %s in %s" % [phrase, text])
	st.inventory = {"rejuvenation_potion": 1, "elixir_potion": 1}
	gob.hp -= 3
	gob.mp = 0
	hud.show_item_forecast(chemist, "Rejuvenation Potion", st.forecast_item(chemist, gob.cell, "rejuvenation_potion", "throw"))
	check("+3 HP  ·  +0 MP" in hud._forecast.get_parsed_text(), "the forecast caps gains for each target")
	lys.mp = 0
	hud.show_item_forecast(chemist, "Elixir Potion", st.forecast_item(chemist, lys.cell, "elixir_potion", "throw"))
	text = hud._forecast.get_parsed_text()
	check("+5 MP" in text and not "HP" in text and not "damage" in text, "an elixir only restores MP")
	hud.free()
