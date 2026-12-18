extends TestCase
## The roster and shared stash between battles: equip rules, derived stats and saving.

const STORY: PackedStringArray = ["lincs", "imani", "pip", "lys", "odran"]
const SAMPLE := "res://dev/sample_party.json"


func _party(stash: Dictionary = {}) -> Party:
	return Party.create(GameData.load_all(), STORY, stash)


func test_story_party_joins_with_starting_gear_and_a_locked_guest() -> void:
	var db := GameData.load_all()
	var p := _party()
	check_eq(p.members.map(func(m: Party.Member) -> String: return m.unit_id), Array(STORY))
	var lincs := p.member("lincs")
	check_eq(lincs.gear, {"weapon": "grandfathers_sword", "head": "leather_cap", "armor": "cloth_tunic", "hands": "leather_gloves", "feet": "leather_boots"})
	check_eq(lincs.equipment(), PackedStringArray(["grandfathers_sword", "leather_cap", "cloth_tunic", "leather_gloves", "leather_boots"]), "slot order")
	check_eq([p.member("pip").level, p.member("odran").level], [1, 50])
	for m in p.members:
		check_eq(m.gear_locked, m.unit_id == "odran", m.unit_id + ": only the AI-controlled guest has story-locked gear")
	check(Party.is_guest(db, "odran") and not Party.is_guest(db, "lincs"))
	p.join(db, "pip")
	check_eq(p.members.size(), 5, "nobody joins twice")
	check(p.inventory.is_empty(), "the story stash starts empty")


func test_stats_and_skills_match_the_battle() -> void:
	var db := GameData.load_all()
	var p := _party()
	for m in p.members:
		var fielded := BattleUnit.from_data(db, m.unit_id)
		var s := p.stats(db, m)
		check_eq([s.hp, s.mp, s.atk, s.def, s.mag, s.res, s.spd, s.move, s.jump],
			[fielded.max_hp, fielded.max_mp, fielded.atk, fielded.def, fielded.mag, fielded.res, fielded.spd, fielded.move, fielded.jump], m.unit_id)
		check_eq(Array(s.keys()), Array(Party.STATS), "screen order")
		check_eq(p.battle_unit(db, m).skills, fielded.skills, m.unit_id + " learned skills")
	var odran := p.battle_unit(db, p.member("odran"))
	check(not odran.skills.has("sanctuary"), "Lv 60 skill stays hidden at Lv 50")
	check(odran.skills.has("verdict"), "Lv 40 skill is learned")
	check_eq(p.stats(db, p.member("lincs")).atk, BattleUnit.from_data(db, "lincs").base.atk + 4, "job and level, then the sword")


func test_equip_swaps_through_the_shared_stash() -> void:
	var db := GameData.load_all()
	var p := _party({"iron_blade": 1})
	var imani := p.member("imani")
	var atk := int(p.stats(db, imani).atk)
	check(p.equip(db, imani, "weapon", "iron_blade"))
	check_eq(imani.gear.weapon, "iron_blade")
	check_eq(p.inventory, {"practice_sword": 1} as Dictionary[String, int], "the old sword goes back; the last blade leaves the stash")
	check_eq(int(p.stats(db, imani).atk), atk + 2, "Iron Blade ATK 4 replaces Practice Sword ATK 2")
	check(p.equip(db, p.member("pip"), "weapon", "practice_sword") == true, "a second squire can take the returned sword")
	check_eq(p.owned("practice_sword"), 1, "Pip's own sword went back")


func test_equip_checks_slot_level_stash_and_story_lock() -> void:
	var db := GameData.load_all()
	var p := _party({"leather_vest": 1, "healing_tonic": 2, "dawnsworn_helm": 1})
	var imani := p.member("imani")
	var before := p.to_dict()
	check_eq(p.equip_problem(db, imani, "weapon", "leather_vest"), "Goes in the armor slot.")
	check_eq(p.equip_problem(db, imani, "accessory", "healing_tonic"), "Consumables can't be worn.")
	check_eq(p.equip_problem(db, imani, "weapon", "iron_blade"), "Not in the stash.")
	check_eq(p.equip_problem(db, imani, "head", "dawnsworn_helm"), "Requires Lv 46.")
	check_eq(p.equip_problem(db, imani, "head", "no_such_item"), "Unknown item or slot.")
	check_eq(p.equip_problem(db, p.member("odran"), "armor", "leather_vest"), "Odran's gear is story-locked.")
	for args in [["weapon", "leather_vest"], ["accessory", "healing_tonic"], ["head", "dawnsworn_helm"]]:
		check(not p.equip(db, imani, args[0], args[1]), "refused: %s" % args[1])
	check(not p.unequip(p.member("odran"), "weapon"), "guest gear stays on")
	check_eq(p.to_dict(), before, "refusals change nothing")
	imani.level = 45
	check_eq(p.equip_problem(db, imani, "head", "dawnsworn_helm"), "Requires Lv 46.", "one level short")
	imani.level = 46
	check(p.equip(db, imani, "head", "dawnsworn_helm"), "the item's level is enough")
	check_eq(p.owned("leather_cap"), 1)


func test_unequip_returns_gear_to_the_stash() -> void:
	var db := GameData.load_all()
	var p := _party()
	var lincs := p.member("lincs")
	var atk := int(p.stats(db, lincs).atk)
	check(p.unequip(lincs, "weapon"))
	check(not lincs.gear.has("weapon"))
	check_eq(p.owned("grandfathers_sword"), 1)
	check_eq(int(p.stats(db, lincs).atk), atk - 4)
	check(not p.unequip(lincs, "weapon"), "nothing left to take off")
	check(not p.unequip(lincs, "shield"), "empty slot")
	check(p.take_item("grandfathers_sword") and not p.take_item("grandfathers_sword"), "one copy")
	check(p.inventory.is_empty())


func test_slot_lists_show_only_owned_items_best_first() -> void:
	var db := GameData.load_all()
	var p := _party({"oak_staff": 1, "dawnsworn_blade": 1, "iron_blade": 2, "leather_vest": 1, "healing_tonic": 3})
	var imani := p.member("imani")
	var weapons := p.slot_options(db, imani, "weapon")
	check_eq(ids(weapons), ["iron_blade", "oak_staff", "dawnsworn_blade"], "wearable first, then by name; owned only")
	check_eq(weapons[0].count, 2)
	check_eq([weapons[2].enabled, weapons[2].reason], [false, "Requires Lv 50."], "too high: listed, greyed, with the reason")
	check_eq(ids(p.slot_options(db, imani, "armor")), ["leather_vest"])
	check(p.slot_options(db, imani, "accessory").is_empty(), "nothing owned for the slot")
	var odran := p.slot_options(db, p.member("odran"), "weapon")
	check(odran.all(func(o: Dictionary) -> bool: return not o.enabled), "a guest can't take anything")
	imani.level = 50
	check_eq(ids(p.slot_options(db, imani, "weapon")), ["dawnsworn_blade", "iron_blade", "oak_staff"], "higher level first")
	p.inventory.clear()
	p.add_item("chain_coat")
	p.add_item("leather_vest")
	check_eq(ids(p.slot_options(db, imani, "armor")), ["chain_coat", "leather_vest"], "same level: rarer first")


func test_compare_shows_before_and_after_without_changing_gear() -> void:
	var db := GameData.load_all()
	var p := _party({"chain_coat": 1})
	var imani := p.member("imani")
	var coat := p.compare(db, imani, "armor", "chain_coat")
	check_eq(coat.change, {"hp": 0, "mp": 0, "atk": 0, "def": 3, "mag": 0, "res": 0, "spd": -1, "move": 0, "jump": 0}, "DEF 4 and SPD -1 replace DEF 1")
	check_eq(int(coat.after.def), int(coat.before.def) + 3)
	check_eq(p.compare(db, imani, "weapon", "").change.atk, -2, "taking off the Practice Sword")
	check_eq(imani.gear.armor, "cloth_tunic", "a comparison changes nothing")
	check_eq(p.equipment_with(imani, "weapon", ""), PackedStringArray(["leather_cap", "cloth_tunic", "leather_gloves", "leather_boots"]))
	check_eq(p.equipment_with(imani, "shield", "dawnsworn_shield")[1], "dawnsworn_shield", "slot order")


func test_perished_members_leave_with_their_gear() -> void:
	var p := _party({"iron_blade": 1})
	var lost := p.perish("pip")
	check(p.member("pip") == null)
	check_eq(p.members.size(), 4)
	check_eq(lost, PackedStringArray(["practice_sword", "leather_cap", "cloth_tunic", "leather_gloves", "leather_boots"]))
	check_eq(p.inventory, {"iron_blade": 1} as Dictionary[String, int], "the gear doesn't return to the stash")
	check(p.perish("pip").is_empty(), "already gone")


func test_round_trip_through_json() -> void:
	var db := GameData.load_all()
	var p := _party({"iron_blade": 1, "healing_tonic": 3})
	p.equip(db, p.member("imani"), "weapon", "iron_blade")
	p.unequip(p.member("lys"), "head")
	p.member("lincs").level = Party.MAX_LEVEL
	var saved := p.to_dict()
	var text := JSON.stringify(saved)
	var loaded := Party.from_dict(db, JSON.parse_string(text))
	check(loaded != null, "loads: %s" % ", ".join(Party.validate_dict(db, JSON.parse_string(text))))
	if loaded == null:
		return
	check_eq(JSON.stringify(loaded.to_dict()), text, "same data after a trip through JSON")
	check_eq(loaded.member("lincs").level, 99)
	check(loaded.member("odran").gear_locked)
	check_eq(loaded.stats(db, loaded.member("imani")), p.stats(db, p.member("imani")))
	var empty := Party.create(db, PackedStringArray(["pip"])).to_dict()
	check_eq(JSON.stringify(Party.from_dict(db, JSON.parse_string(JSON.stringify(empty))).to_dict()), JSON.stringify(empty), "empty stash")


func test_bad_saves_are_refused_with_reasons() -> void:
	var db := GameData.load_all()
	var good := _party().to_dict()
	check(Party.validate_dict(db, good).is_empty())
	var cases := {
		"newer than this game": func(d: Dictionary) -> void: d.version = Party.VERSION + 1,
		"unknown unit": func(d: Dictionary) -> void: d.members[0].unit = "nobody",
		"listed twice": func(d: Dictionary) -> void: d.members[1].unit = "lincs",
		"unknown job": func(d: Dictionary) -> void: d.members[0].job = "jester",
		"from 1 to 99": func(d: Dictionary) -> void: d.members[0].level = 100,
		"doesn't go in this slot": func(d: Dictionary) -> void: d.members[0].gear.weapon = "cloth_tunic",
		"unknown slot": func(d: Dictionary) -> void: d.members[0].gear.cape = "cloth_tunic",
		"needs a higher level": func(d: Dictionary) -> void: d.members[0].gear.head = "dawnsworn_helm",
		"true or false": func(d: Dictionary) -> void: d.members[0].gear_locked = "no",
		"count of 1 or more": func(d: Dictionary) -> void: d.inventory = {"iron_blade": 0},
		"unknown item": func(d: Dictionary) -> void: d.inventory = {"moon_rock": 1},
		"expected a list": func(d: Dictionary) -> void: d.erase("members"),
	}
	for phrase: String in cases:
		var bad: Dictionary = good.duplicate(true)
		cases[phrase].call(bad)
		var errors := "\n".join(Party.validate_dict(db, bad))
		check(phrase in errors, "%s: got %s" % [phrase, errors])
		check(Party.from_dict(db, bad) == null, phrase + " is refused")
	for level in [0, 1.5]:
		var bad: Dictionary = good.duplicate(true)
		bad.members[0].level = level
		check(Party.from_dict(db, bad) == null, "level %s" % level)
	check(Party.from_dict(db, "[]") == null and Party.from_dict(db, null) == null, "not an object")


func test_starting_loadouts_and_the_dev_sample_are_valid() -> void:
	var db := GameData.load_all()
	for id in db.table("units"):
		var rec: Dictionary = db.table("units")[id]
		check(int(rec.level) >= 1 and int(rec.level) <= Party.MAX_LEVEL, "%s level in 1-99" % id)
		if rec.team == "player":
			var problems := Party.loadout_problems(db, rec.equipment, int(rec.level))
			check(problems.is_empty(), "%s: %s" % [id, ", ".join(problems)])
	check_eq(Party.loadout_problems(db, ["iron_blade", "oak_staff", "healing_tonic", "dawnsworn_helm"], 1),
		PackedStringArray(["iron_blade and oak_staff in one weapon slot", "healing_tonic, which can't be worn", "dawnsworn_helm, which needs Lv 46"]))
	var def: Variant = JsonUtil.load_file(SAMPLE)
	check(Party.validate_start(db, def).is_empty(), ", ".join(Party.validate_start(db, def)))
	check_eq(FileAccess.get_file_as_string(SAMPLE), JsonUtil.pretty(def) + "\n", "formatted (run scripts/format-data.sh)")
	var sample := Party.load_start(db, SAMPLE)
	check_eq(sample.members.size(), 5)
	check(sample.owned("iron_blade") > 0)
	check("unknown unit" in "\n".join(Party.validate_start(db, {"party": ["nobody"], "inventory": {}})))
	check("listed twice" in "\n".join(Party.validate_start(db, {"party": ["pip", "pip"], "inventory": {}})))
