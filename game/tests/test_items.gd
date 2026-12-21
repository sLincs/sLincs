extends TestCase
## Items outside battle: what each item can do, the Items screen filters, loot tables, discarding
## from the stash and the Legs slot. Real content tables.


func test_filters_follow_the_slots_and_extra_categories() -> void:
	var db := GameData.load_all()
	var cases := {
		"healing_potion": "items", "leather_cap": "head", "ember_amulet": "necklace",
		"cloth_tunic": "chest", "ash_belt": "belt", "leather_gloves": "gloves", "copper_ruby_ring": "ring",
		"bronze_greaves": "legs", "leather_boots": "boots", "iron_blade": "weapons",
		"throwing_knife": "weapons", "bronze_square_shield": "shields",
	}
	for id: String in cases:
		var item := db.get_record("items", id)
		check(Items.in_filter(item, cases[id]), "%s under %s" % [id, cases[id]])
		check(Items.in_filter(item, "all"), "%s under All" % id)
		var others := Items.FILTERS.keys().filter(func(f: String) -> bool: return f != "all" and f != cases[id] and Items.in_filter(item, f))
		check_eq(others, [], "%s only under %s" % [id, cases[id]])
	var flask := db.get_record("items", "fire_flask")
	check(Items.in_filter(flask, "weapons") and Items.in_filter(flask, "items"), "an item can fall into two categories")
	check_eq(Array(GameData.ITEM_CATEGORIES), Items.FILTERS.keys().slice(1), "every filter but All can be an extra category")
	check_eq(Items.FILTERS.keys().slice(1, 10), ["items", "head", "necklace", "chest", "belt", "gloves", "ring", "legs", "boots"], "the requested filters, in order")


func test_what_each_item_can_do() -> void:
	var db := GameData.load_all()
	var uses := {
		"healing_potion": ["Use", "Throw"], "iron_blade": ["Throw", "Equip"], "throwing_knife": ["Throw"],
		"leather_cap": ["Equip"], "grandfathers_sword": ["Equip"], "fire_flask": ["Throw"],
	}
	for id: String in uses:
		check_eq(Array(Items.uses(db.get_record("items", id))), uses[id], id)
	check_eq(Items.discard_verb(db.get_record("items", "healing_potion")), "Empty", "potions are emptied")
	check_eq(Items.discard_verb(db.get_record("items", "iron_blade")), "Drop", "gear is dropped")
	check_eq(Items.discard_verb(db.get_record("items", "fire_flask")), "Destroy", "a lit flask is destroyed")
	check_eq(Items.discard_verb(db.get_record("items", "grandfathers_sword")), "", "the heirloom stays")
	check_eq(Items.command_problem(db.get_record("items", "anti_poison_potion"), "item"), "No effect in battle yet.")
	check_eq(Items.command_problem(db.get_record("items", "iron_blade"), "throw"), "", "a weapon needs no ability to be thrown")
	check(Items.command_problem(db.get_record("items", "iron_blade"), "item") != "", "but it isn't a potion")
	check(not Items.fits_command(db.get_record("items", "grandfathers_sword"), "throw"), "keep items are never thrown")
	for id in db.table("items"):
		var item := db.get_record("items", id)
		if Items.is_potion(item):
			check_eq(int(item.area), 1, "%s splashes the tiles beside its target" % id)
	check_eq(Items.slot_name("amulet"), "Necklace")
	check_eq(Items.slot_name("feet"), "Boots")


func test_loot_rolls_once_with_its_own_odds() -> void:
	var db := GameData.load_all()
	db.tables["loot"]["test"] = {"name": "Test", "items": {"healing_potion": 30, "revive": 20}}
	db.tables["loot"]["sure"] = {"name": "Sure", "items": {"javelin": 100}}
	db.tables["loot"]["none"] = {"name": "None", "items": {}}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var state := rng.state
	check_eq(Loot.roll(db, "sure", rng), "javelin")
	check_eq(Loot.roll(db, "none", rng), "")
	check_eq(Loot.roll(db, "missing", rng), "")
	check_eq(rng.state, state, "certain results use no roll")
	var counts := {"healing_potion": 0, "revive": 0, "": 0}
	for i in 2000:
		counts[Loot.roll(db, "test", rng)] += 1
	check(absi(counts.healing_potion - 600) < 80 and absi(counts.revive - 400) < 80 and absi(counts[""] - 1000) < 90, str(counts))
	var again := RandomNumberGenerator.new()
	again.seed = 7
	var first := PackedStringArray()
	var second := PackedStringArray()
	rng.seed = 3
	again.seed = 3
	for i in 20:
		first.append(Loot.roll(db, "test", rng))
		second.append(Loot.roll(db, "test", again))
	check_eq(first, second, "the same seed finds the same items")
	check_eq(Loot.odds(db, "test"), [{"item": "healing_potion", "percent": 30}, {"item": "revive", "percent": 20}])


func test_bad_loot_tables_and_item_fields_are_reported() -> void:
	var db := GameData.load_all()
	db.tables["loot"]["bad"] = {"name": "Bad", "items": {"no_such_item": 10, "revive": 1.5, "healing_potion": 95}}
	db.tables["items"]["healing_potion"]["area"] = -1
	db.tables["items"]["revive"]["discard"] = "burn"
	db.tables["abilities"]["strike"]["command"] = "item"
	db.tables["units"]["pip"]["loot"] = "nowhere"
	var errors := "\n".join(db.validate())
	for expected in ["unknown item 'no_such_item'", "revive: expected a whole percent", "over 100%", "healing_potion.area", "'burn' is not one of", "only a passive can grant a command", "unknown loot id 'nowhere'"]:
		check(expected in errors, "reports: " + expected)


func test_invalid_restoration_and_job_levels_are_reported() -> void:
	var db := GameData.load_all()
	db.get_record("units", "pip").job_level = 0
	db.get_record("items", "healing_potion").restore_hp = -1
	db.get_record("items", "magic_potion").restore_mp = 3.5
	db.get_record("items", "rejuvenation_potion").ability = ""
	db.get_record("items", "revive").restore_hp = 0
	var errors := "\n".join(db.validate())
	for field in ["pip.job_level", "healing_potion.restore_hp", "magic_potion.restore_mp", "rejuvenation_potion: restoration", "revive: a revival item"]:
		check(field in errors, field + " missing from " + errors)


func test_discard_drops_empties_or_destroys_stash_copies() -> void:
	var db := GameData.load_all()
	var p := Party.create(db, PackedStringArray(["pip"]), {"healing_potion": 3, "grandfathers_sword": 1, "iron_blade": 1, "fire_flask": 1})
	check(p.discard(db, "healing_potion", 2))
	check_eq(p.owned("healing_potion"), 1)
	check(not p.discard(db, "healing_potion", 2), "not enough left")
	check_eq(p.owned("healing_potion"), 1, "a refusal takes nothing")
	check_eq(p.discard_problem(db, "grandfathers_sword"), "Grandfather's Sword can't be discarded.")
	check(not p.discard(db, "grandfathers_sword") and p.owned("grandfathers_sword") == 1)
	check_eq(p.discard_problem(db, "practice_sword"), "Not enough in the stash.", "worn gear isn't in the stash")
	check(p.discard(db, "fire_flask") and p.discard(db, "iron_blade"))
	check_eq(p.inventory, {"healing_potion": 1, "grandfathers_sword": 1})


func test_greaves_go_on_the_legs_and_boots_on_the_feet() -> void:
	var db := GameData.load_all()
	var p := Party.create(db, PackedStringArray(["pip"]), {"bronze_greaves": 1, "throwing_knife": 2})
	var pip := p.member("pip")
	check_eq(Party.slot_of(db, "bronze_greaves"), "legs")
	check_eq(p.equip_problem(db, pip, "feet", "bronze_greaves"), "Goes in the Legs slot.")
	check(p.equip(db, pip, "legs", "bronze_greaves"))
	check_eq(pip.gear.feet, "leather_boots", "the boots stay on")
	check(Party.loadout_problems(db, pip.equipment(), 1, "squire").is_empty())
	check_eq(p.stats(db, pip).def - p.stats(db, pip, p.equipment_with(db, pip, "legs", "")).def, 2, "the greaves add their defense")
	check_eq(p.equip_problem(db, pip, "weapon", "throwing_knife"), "Throwing Knife can't be worn.")
	var art := CharacterArt.load_manifest()
	check("legs" in art.dressed(db, "pip", "squire", pip.equipment()).layers, "greaves draw over the boots")


func test_every_held_item_names_its_hands_and_type() -> void:
	var db := GameData.load_all()
	var names := {}
	for id in ["tinkers_pistol", "longbarrel_rifle", "bronze_two_handed_sword", "apprentice_grimoire", "bronze_square_shield", "cloth_tunic"]:
		names[id] = Items.type_name(db.get_record("items", id))
	check_eq(names, {"tinkers_pistol": "One Hand · Pistol", "longbarrel_rifle": "Two-Handed · Rifle",
		"bronze_two_handed_sword": "Two-Handed · Great Sword", "apprentice_grimoire": "Off-Hand · Book",
		"bronze_square_shield": "Off-Hand · Shield", "cloth_tunic": "Chest"})
	check(db.validate().is_empty(), "\n".join(db.validate()))
	db.get_record("items", "oak_staff").hands = "one_hand"
	db.get_record("items", "bronze_square_shield").weapon_class = ""
	db.get_record("items", "cloth_tunic").hands = "off_hand"
	var errors := "\n".join(db.validate())
	check("items.oak_staff.hands: a staff is two_handed" in errors, errors)
	check("items.bronze_square_shield: an off-hand item needs a weapon_class" in errors, errors)
	check("items.cloth_tunic: only weapons and off-hand items have a weapon_class and hands" in errors, errors)
