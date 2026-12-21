extends TestCase
## The roster and shared stash between battles: equip rules, derived stats and saving.

const WITH_GUEST: PackedStringArray = ["lincs", "imani", "pip", "lys", "odran"]
const SAMPLE := "res://dev/sample_party.json"


func _party(stash: Dictionary = {}) -> Party:
	return Party.create(GameData.load_all(), WITH_GUEST, stash)


func test_explicit_guest_joins_with_locked_gear() -> void:
	var db := GameData.load_all()
	var p := _party()
	check_eq(p.members.map(func(m: Party.Member) -> String: return m.unit_id), Array(WITH_GUEST))
	var lincs := p.member("lincs")
	check_eq(lincs.gear, {"weapon": "grandfathers_sword", "head": "leather_cap", "armor": "cloth_tunic", "hands": "leather_gloves", "feet": "leather_boots"})
	check_eq(lincs.equipment(), PackedStringArray(["grandfathers_sword", "leather_cap", "cloth_tunic", "leather_gloves", "leather_boots"]), "slot order")
	check_eq([p.member("pip").level, p.member("odran").level], [1, 50])
	for m in p.members:
		check_eq(m.gear_locked, m.unit_id == "odran", m.unit_id + ": only the AI-controlled guest has story-locked gear")
	check(Party.is_guest(db, "odran") and not Party.is_guest(db, "lincs"))
	p.join(db, "pip")
	check_eq(p.members.size(), 5, "nobody joins twice")
	check(p.inventory.is_empty(), "no explicit stash")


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
	check(not odran.skills.has("sanctuary"), "Job Lv 10 skill stays hidden at Job Lv 9")
	check(odran.skills.has("verdict"), "Job Lv 9 skill is learned")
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
	check_eq(p.equip_problem(db, imani, "weapon", "leather_vest"), "Goes in the Chest slot.")
	check_eq(p.equip_problem(db, imani, "ring", "healing_tonic"), "Healing Tonic can't be worn.")
	check_eq(p.equip_problem(db, imani, "weapon", "iron_blade"), "Not in the stash.")
	check_eq(p.equip_problem(db, imani, "head", "dawnsworn_helm"), "Requires Lv 46.")
	check_eq(p.equip_problem(db, imani, "head", "no_such_item"), "Unknown item or slot.")
	check_eq(p.equip_problem(db, p.member("odran"), "armor", "leather_vest"), "Odran's gear is story-locked.")
	for args in [["weapon", "leather_vest"], ["ring", "healing_tonic"], ["head", "dawnsworn_helm"]]:
		check(not p.equip(db, imani, args[0], args[1]), "refused: %s" % args[1])
	check(not p.unequip(db, p.member("odran"), "weapon"), "guest gear stays on")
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
	check(p.unequip(db, lincs, "weapon"))
	check(not lincs.gear.has("weapon"))
	check_eq(p.owned("grandfathers_sword"), 1)
	check_eq(int(p.stats(db, lincs).atk), atk - 4)
	check(not p.unequip(db, lincs, "weapon"), "nothing left to take off")
	check(not p.unequip(db, lincs, "shield"), "empty slot")
	check(p.take_item("grandfathers_sword") and not p.take_item("grandfathers_sword"), "one copy")
	check(p.inventory.is_empty())


func test_slot_lists_show_only_owned_items_best_first() -> void:
	var db := GameData.load_all()
	var p := _party({"oak_staff": 1, "dawnsworn_blade": 1, "iron_blade": 2, "leather_vest": 1, "healing_tonic": 3})
	var imani := p.member("imani")
	var weapons := p.slot_options(db, imani, "weapon")
	check_eq(ids(weapons), ["iron_blade", "dawnsworn_blade", "oak_staff"], "wearable first, then by name; owned only")
	check_eq(weapons[0].count, 2)
	check_eq([weapons[1].enabled, weapons[1].reason], [false, "Requires Lv 50."], "too high: listed, greyed, with the reason")
	check_eq(ids(p.slot_options(db, imani, "armor")), ["leather_vest"])
	check(p.slot_options(db, imani, "ring").is_empty(), "nothing owned for the slot")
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
	check_eq(coat.change, {"hp": 0, "mp": 0, "atk": 0, "def": 3, "mag": 0, "res": 0, "spd": -1, "acc": 0, "eva": 0, "move": 0, "jump": 0}, "DEF 4 and SPD -1 replace DEF 1")
	check_eq(int(coat.after.def), int(coat.before.def) + 3)
	check_eq(p.compare(db, imani, "weapon", "").change.atk, -2, "taking off the Practice Sword")
	check_eq(imani.gear.armor, "cloth_tunic", "a comparison changes nothing")
	check_eq(p.equipment_with(db, imani, "weapon", ""), PackedStringArray(["leather_cap", "cloth_tunic", "leather_gloves", "leather_boots"]))
	check_eq(p.equipment_with(db, imani, "shield", "dawnsworn_shield")[1], "dawnsworn_shield", "slot order")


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
	p.unequip(db, p.member("lys"), "head")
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


func test_gp_and_qp_load_from_starts_and_survive_json() -> void:
	var db := GameData.load_all()
	var opening := Party.load_start(db, "res://battles/opening_ambush.json")
	check_eq([opening.gp, opening.qp], [0, 0])
	var sample := Party.load_start(db, SAMPLE)
	check_eq([sample.gp, sample.qp], [1250, 3])
	sample.gp = Party.MAX_BALANCE
	sample.qp = 12345
	Party.earn_jp(sample.member("lincs"), "squire", 35)
	var save := sample.to_dict()
	check_eq(save.version, Party.VERSION)
	var loaded := Party.from_dict(db, JSON.parse_string(JSON.stringify(save)))
	check(loaded != null and loaded.to_dict() == save, "balances and JP are independent")
	save.version = 4
	save.erase("gp")
	save.erase("qp")
	loaded = Party.from_dict(db, JSON.parse_string(JSON.stringify(save)))
	check(loaded != null, "v4 loads without balances")
	if loaded != null:
		check_eq([loaded.gp, loaded.qp, loaded.member("lincs").jp_in("squire")], [0, 0, 35])


func test_gp_and_qp_validation() -> void:
	var db := GameData.load_all()
	for key: String in ["gp", "qp"]:
		var save := _party().to_dict()
		save.erase(key)
		check(Party.from_dict(db, save) == null, "current saves require " + key)
		var start := {"party": ["pip"]}
		start[key] = 1.0
		check(Party.validate_start(db, start).is_empty(), "starts can set just " + key)
		for invalid: Variant in [-1, 0.9, null, true, "5", Party.MAX_BALANCE + 1, 1e30]:
			start[key] = invalid
			save[key] = invalid
			check(key in " ".join(Party.validate_start(db, start)), "start rejects %s %s" % [invalid, key])
			check(Party.from_dict(db, save) == null, "save rejects %s %s" % [invalid, key])


func test_job_levels_survive_saves_and_legacy_members_keep_their_unlocks() -> void:
	var db := GameData.load_all()
	var p := Party.create(db, ["practice_chemist", "odran"])
	var m := p.member("practice_chemist")
	check_eq(m.job_level, 6)
	m.level = 30
	m.job_level = 3
	var saved := p.to_dict()
	var loaded := Party.from_dict(db, JSON.parse_string(JSON.stringify(saved)))
	var chemist := loaded.battle_unit(db, loaded.member("practice_chemist"))
	check_eq([chemist.level, chemist.job_level, Array(chemist.skills)], [30, 3, ["item"]])
	saved.members[0].erase("jobs")
	check(Party.from_dict(db, saved) == null, "current saves require job progress")
	var v2: Dictionary = saved.duplicate(true)
	v2.erase("gp")
	v2.erase("qp")
	v2.members[0].job_level = 3
	v2.members[1].job_level = 50  # from before the Job Lv 10 cap
	v2.members[1].erase("jobs")
	for version in [3, 2]:
		v2.version = version
		loaded = Party.from_dict(db, JSON.parse_string(JSON.stringify(v2)))
		check(loaded != null, "v%d loads" % version)
		if loaded != null:
			check_eq([loaded.gp, loaded.qp], [0, 0])
			check_eq([loaded.member("practice_chemist").job_level, loaded.member("odran").job_level], [3, Jobs.MAX_LEVEL], "v%d kept one job level, capped" % version)
			check_eq(loaded.member("practice_chemist").job_levels, {"chemist": 3} as Dictionary[String, int])
	v2.members[1].erase("job_level")
	check(Party.from_dict(db, v2) == null, "v2 saves require the job level")
	v2.version = 1
	loaded = Party.from_dict(db, JSON.parse_string(JSON.stringify(v2)))
	check_eq([loaded.gp, loaded.qp], [0, 0])
	var knight := loaded.battle_unit(db, loaded.member("odran"))
	check(knight.job_level == Jobs.MAX_LEVEL and "verdict" in knight.skills, "v1 members learned skills at character level, capped at the top Job Lv")


func test_legacy_elixirs_load_as_magic_potions_of_the_same_size() -> void:
	var db := GameData.load_all()
	var saved := _party({
		"elixir_potion": 8, "large_elixir_potion": 4, "super_elixir_potion": 2, "huge_elixir_potion": 1,
	}).to_dict()
	check(Party.from_dict(db, saved) == null, "new saves require current item IDs")
	for m: Dictionary in saved.members:
		m.job_level = m.jobs[m.job].level
		m.erase("jobs")
	for version in [2, 1]:
		saved.version = version
		if version == 1:
			for m in saved.members:
				m.erase("job_level")
		var json := JSON.stringify(saved)
		var loaded := Party.from_dict(db, JSON.parse_string(json))
		check(loaded != null, "load v%d inventory" % version)
		if loaded == null:
			continue
		var migrated := loaded.to_dict()
		check_eq(migrated.inventory, {
			"magic_potion": 8, "large_magic_potion": 4, "super_magic_potion": 2, "huge_magic_potion": 1,
		})
		check_eq(Party.from_dict(db, migrated).to_dict(), migrated)
	saved.inventory.elixir_potion = -1
	check(Party.from_dict(db, saved) == null, "legacy counts must still be valid")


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
		"jobs.squire.level": func(d: Dictionary) -> void: d.members[0].jobs.squire.level = 2.5,
		"jobs.squire.jp": func(d: Dictionary) -> void: d.members[0].jobs.squire.jp = -1,
		"jobs.jester: unknown job": func(d: Dictionary) -> void: d.members[0].jobs.jester = {"level": 2, "jp": 0},
		"members[0].jobs: expected an object": func(d: Dictionary) -> void: d.members[0].jobs = [],
		"doesn't go in this slot": func(d: Dictionary) -> void: d.members[0].gear.weapon = "cloth_tunic",
		"unknown slot": func(d: Dictionary) -> void: d.members[0].gear.cape = "cloth_tunic",
		"Requires Lv 46.": func(d: Dictionary) -> void: d.members[0].gear.head = "dawnsworn_helm",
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
			var problems := Party.loadout_problems(db, rec.equipment, int(rec.level), rec.job, int(rec.job_level))
			check(problems.is_empty(), "%s: %s" % [id, ", ".join(problems)])
	check_eq(Party.loadout_problems(db, ["iron_blade", "oak_staff", "healing_tonic", "dawnsworn_helm"], 1, "squire"),
		PackedStringArray(["healing_tonic, which can't be worn", "oak_staff: Two-handed weapons can't go in the off hand.", "dawnsworn_helm: Requires Lv 46."]))
	var def: Variant = JsonUtil.load_file(SAMPLE)
	check(Party.validate_start(db, def).is_empty(), ", ".join(Party.validate_start(db, def)))
	check_eq(FileAccess.get_file_as_string(SAMPLE), JsonUtil.pretty(def) + "\n", "formatted (run scripts/format-data.sh)")
	var sample := Party.load_start(db, SAMPLE)
	check_eq(sample.members.size(), 4)
	check(sample.owned("iron_blade") > 0)
	check("unknown unit" in "\n".join(Party.validate_start(db, {"party": ["nobody"], "inventory": {}})))
	check("listed twice" in "\n".join(Party.validate_start(db, {"party": ["pip", "pip"], "inventory": {}})))


func test_starting_stash_and_roster_leave_all_four_squires_in_their_original_gear() -> void:
	var db := GameData.load_all()
	var p := Party.load_start(db, "res://battles/opening_ambush.json")
	check_eq(p.members.map(func(m: Party.Member) -> String: return m.unit_id), ["lincs", "imani", "pip", "lys"])
	for m in p.members:
		var sword := "grandfathers_sword" if m.unit_id == "lincs" else "practice_sword"
		check_eq(m.equipment(), PackedStringArray([sword, "leather_cap", "cloth_tunic", "leather_gloves", "leather_boots"]))
		check_eq(m.job, "squire")
		check_eq(m.level, 1)
	for metal in ["bronze", "iron", "steel"]:
		for part in ["helm", "armor", "gauntlets", "greaves", "two_handed_sword", "long_sword", "dagger", "square_shield"]:
			check_eq(p.owned(metal + "_" + part), 1, metal + " " + part)
	var accessories := {"amulet": 0, "ring": 0, "belt": 0}
	for id in p.inventory:
		var item := db.get_record("items", id)
		if item.slot in accessories and db.equipment_set_for(id).is_empty():
			check_eq(item.jobs, [])
			check_eq(p.owned(id), 1)
			check(p.equip_problem(db, p.members[0], item.slot, id).is_empty())
			accessories[item.slot] += 1
	check_eq(accessories, {"amulet": 4, "ring": 16, "belt": 4})
	for id in ["healing_potion", "revive", "magic_potion", "rejuvenation_potion", "anti_poison_potion",
			"wake_up_potion", "charm_reversal_potion", "remove_slow_potion"]:
		check_eq(p.owned(id), 99, id)
	check_eq(p.inventory.size(), 65)


func test_squire_rules_on_equip_start_and_save() -> void:
	var db := GameData.load_all()
	var p := _party({"oak_staff": 1, "ash_bow": 1, "bronze_square_shield": 1, "bronze_two_handed_sword": 1})
	var m := p.member("pip")
	var unlock := int(db.get_record("abilities", "two_handed").unlock_level)
	check(unlock > 1)
	m.level = 10
	m.job_level = unlock - 1
	var before := p.to_dict()
	for id in p.inventory:
		var slot := Party.slot_of(db, id)
		check(not p.equip(db, m, slot, id), id)
		check(not Party.loadout_problems(db, [id], m.level, m.job, m.job_level).is_empty(), id)
		var bad := p.to_dict()
		bad.members[2].gear[slot] = id
		check(Party.from_dict(db, bad) == null, id)
	check_eq(p.to_dict(), before)
	check("Two Handed!" in p.equip_problem(db, m, "weapon", "bronze_two_handed_sword"))
	m.job_level = unlock
	var u := p.battle_unit(db, m)
	check(u.skills.has("two_handed") and not u.abilities.has("two_handed"), "learned, never an attack")
	check(p.equip(db, m, "weapon", "bronze_two_handed_sword"))
	check(Party.from_dict(db, p.to_dict()) != null)
	check(not p.equip(db, m, "shield", "bronze_square_shield"))
	db.get_record("jobs", "squire").abilities.clear()
	check(Party.from_dict(db, p.to_dict()) == null, "meeting the level alone is insufficient")
	db.get_record("units", "lys").equipment = ["bronze_square_shield"]
	check(not Party.validate_start(db, {"party": ["lys"]}).is_empty())


func test_special_sword_can_change_hands_and_general_gear_can_cross_jobs() -> void:
	var db := GameData.load_all()
	var p := Party.create(db, ["lincs", "imani", "rhen"], {"bronze_dagger": 1, "bronze_armor": 1, "glory_armor": 1})
	check(p.unequip(db, p.member("lincs"), "weapon"))
	check(p.equip(db, p.member("imani"), "weapon", "grandfathers_sword"))
	check(p.equip(db, p.member("lincs"), "weapon", "bronze_dagger"))
	check_eq(p.owned("grandfathers_sword"), 0)
	check(p.equip(db, p.member("rhen"), "armor", "bronze_armor"))
	check(not p.equip(db, p.member("rhen"), "armor", "glory_armor"))
	db.get_record("items", "practice_sword").jobs = ["archer"]
	check(not p.equip(db, p.member("lincs"), "weapon", "practice_sword"))


func test_glory_requires_every_legendary_piece_on_one_squire() -> void:
	var db := GameData.load_all()
	var p := Party.load_start(db, "res://battles/opening_ambush.json")
	var m := p.member("lys")
	var glory := db.get_record("equipment_sets", "lincs_glory")
	check_eq(glory.name, "Lincs' Un-obtainable Glory")
	check_eq(glory.pieces.size(), 8)
	for id in glory.pieces:
		check_eq(Party.completed_set(db, m.job, m.equipment()), "")
		check_eq(p.owned(id), 1)
		check(p.equip(db, m, Party.slot_of(db, id), id))
	check_eq(Party.completed_set(db, m.job, m.equipment()), "lincs_glory")
	check_eq(Party.completed_set(db, "archer", m.equipment()), "")
	check_eq(Party.from_dict(db, p.to_dict()).member("lys").gear, m.gear)
	db.get_record("items", "glory_ring").rarity = "epic"
	check_eq(Party.completed_set(db, m.job, m.equipment()), "")
	check("Legendary" in "\n".join(db.validate()))
	db.get_record("items", "glory_ring").rarity = "legendary"
	check(p.unequip(db, m, "ring"))
	check_eq(Party.completed_set(db, m.job, m.equipment()), "")


func test_job_weapon_rules_come_from_the_job_table() -> void:
	var db := GameData.load_all()
	var squire := db.get_record("jobs", "squire")
	check_eq(squire.weapons, ["dagger", "long_sword"])
	check(not squire.shields)
	check_eq(db.get_record("abilities", "two_handed").weapon_class, "great_sword")
	check(db.get_record("jobs", "goblin").weapons.is_empty(), "an empty list allows every class")
	var p := Party.create(db, ["pip"], {"oak_staff": 1, "bronze_square_shield": 1})
	var pip := p.member("pip")
	check_eq(p.equip_problem(db, pip, "weapon", "oak_staff"), "Squires can't wield this weapon.")
	check_eq(p.equip_problem(db, pip, "shield", "bronze_square_shield"), "Squires can't wield shields.")
	squire.weapons.append("staff")
	squire.shields = true
	check_eq(p.equip_problem(db, pip, "weapon", "oak_staff"), "")
	check_eq(p.equip_problem(db, pip, "shield", "bronze_square_shield"), "")
	check(db.validate().is_empty(), "\n".join(db.validate()))
	squire.weapons.append("sling")
	check("jobs.squire.weapons: 'sling'" in "\n".join(db.validate()))
	db.get_record("abilities", "strike").weapon_class = "short_bow"
	check("only a passive can grant a weapon class" in "\n".join(db.validate()))


func test_change_job_follows_the_tree_and_keeps_every_job_level() -> void:
	var db := GameData.load_all()
	var p := Party.create(db, ["lincs", "odran"])
	var lincs := p.member("lincs")
	check_eq(Party.job_problem(db, lincs, "knight"), "Requires Squire Job Lv 5, Chemist Job Lv 5.")
	check(not p.change_job(db, lincs, "knight"))
	check_eq(Party.job_problem(db, lincs, "squire"), "Lincs is already a Squire.")
	check_eq(Party.job_problem(db, lincs, "goblin"), "Unknown job.")
	check_eq(Party.job_problem(db, p.member("odran"), "squire"), "Odran's job is story-locked.")
	lincs.job_level = 5
	check(p.change_job(db, lincs, "chemist"))
	check_eq([lincs.job, lincs.job_level, lincs.level_in("squire")], ["chemist", 1, 5], "a new job starts at Job Lv 1")
	check(p.battle_unit(db, lincs).skills.is_empty(), "a Lv 1 Chemist knows nothing yet")
	lincs.job_level = 5
	check(p.change_job(db, lincs, "knight"), "Squire 5 and Chemist 5 unlock the Knight")
	check(p.change_job(db, lincs, "squire"))
	check_eq(lincs.job_level, 5, "back to Squire at Lv 5")
	check("two_handed" in p.battle_unit(db, lincs).skills)
	check_eq(Party.job_problem(db, lincs, "white_knight", true), "", "developers skip the requirements")
	check(p.change_job(db, lincs, "white_knight", true))
	check_eq(Party.job_problem(db, p.member("odran"), "squire", true), "Odran's job is story-locked.", "but not story locks")


func test_changing_jobs_returns_gear_the_new_job_cant_use() -> void:
	var db := GameData.load_all()
	var p := Party.load_start(db, "res://battles/opening_ambush.json")
	var lys := p.member("lys")
	check(p.equip(db, lys, "head", "glory_helm"))
	check_eq(Party.gear_off_for(db, lys, "chemist"), [{"slot": "weapon", "item": "practice_sword", "reason": "Chemists can't wield this weapon."},
		{"slot": "head", "item": "glory_helm", "reason": "Requires Squire."}] as Array[Dictionary])
	var on := p.gear_on_for(db, lys, "chemist")
	var trial := p.preview_job(db, lys, "chemist")
	check(lys.job == "squire" and lys.gear.head == "glory_helm", "a preview changes nothing")
	check(p.change_job(db, lys, "chemist"))
	check(p.owned("glory_helm") == 1 and p.owned("practice_sword") == 1, "the Squire's sword and set helm went back to the stash")
	check_eq(lys.gear.armor, "cloth_tunic", "general gear stays on")
	check_eq(lys.gear.weapon, "tinkers_pistol", "the best gun came out of the stash")
	check(not lys.gear.has("shield"), "Chemists carry no shield, and the pistol keeps the off hand free")
	check_eq(on.map(func(o: Dictionary) -> String: return o.slot).slice(0, 2), ["weapon", "head"], "every other empty slot fills, weapon first")
	check_eq(lys.gear, trial.gear, "the preview matched")
	check_eq(p.stats(db, lys), p.stats(db, trial))
	check_eq(p.battle_unit(db, lys).attack, "gun_shot", "the gun gives its own Attack")
	check_eq(Party.gear_off_for(db, lys, "squire").map(func(g: Dictionary) -> String: return g.reason),
		["Squires can't wield this weapon."])
	check(p.change_job(db, lys, "squire"))
	check_eq(p.owned("bronze_square_shield"), 1)
	check_eq(lys.gear.weapon, "glory_long_sword", "back as a Squire: the best sword in the stash")
	check(Party.from_dict(db, p.to_dict()) != null, "the party still loads")


func test_two_handed_weapons_leave_no_hand_for_a_shield() -> void:
	var db := GameData.load_all()
	db.get_record("jobs", "knight").weapons.clear()  # any weapon, for this test
	var p := Party.create(db, ["rhen"], {"bronze_two_handed_sword": 1, "bronze_square_shield": 1, "ash_bow": 1, "iron_crossbow": 1})
	var rhen := p.member("rhen")
	rhen.level = 10
	check(p.equip(db, rhen, "shield", "bronze_square_shield"))
	check_eq(p.equipment_with(db, rhen, "weapon", "bronze_two_handed_sword").has("bronze_square_shield"), false, "the preview drops the shield")
	check(p.equip(db, rhen, "weapon", "bronze_two_handed_sword"), "a two-handed weapon goes on...")
	check(not rhen.gear.has("shield") and p.owned("bronze_square_shield") == 1, "...and the shield goes back")
	check_eq(p.equipment_with(db, rhen, "shield", "bronze_square_shield").has("bronze_two_handed_sword"), false, "a shield takes the two-handed weapon off")
	check(p.equip(db, rhen, "shield", "bronze_square_shield") and not rhen.gear.has("weapon") and p.owned("bronze_two_handed_sword") == 1)
	check(p.equip(db, rhen, "weapon", "ash_bow") and not rhen.gear.has("shield"), "bows take both hands too")
	check(p.equip(db, rhen, "weapon", "iron_crossbow") and p.equip(db, rhen, "shield", "bronze_square_shield"), "a crossbow is one-handed")
	check_eq(rhen.gear.weapon, "iron_crossbow")
	check_eq(Party.loadout_problems(db, ["ash_bow", "bronze_square_shield"], 10, "knight"), PackedStringArray(["bronze_square_shield: The two-handed weapon needs both hands."]))
	var saved := p.to_dict()
	saved.members[0].gear.weapon = "ash_bow"
	check(Party.from_dict(db, saved) == null, "saves can't hold a bow and a shield")
	var two_handed := GameData.WEAPON_CLASSES.filter(func(c: String) -> bool: return GameData.WEAPON_HANDS[c] == "two_handed")
	check_eq(two_handed, ["great_sword", "short_bow", "long_bow", "rifle", "staff", "scepter", "tome", "great_axe"])
	check_eq(GameData.WEAPON_HANDS.keys().size(), GameData.WEAPON_CLASSES.size(), "every class has its hands")


func test_casters_and_chemists_hold_only_their_own_weapons() -> void:
	var db := GameData.load_all()
	var allowed := {}
	for job in ["chemist", "priest", "wizard", "time_caster", "white_mage"]:
		var rec := db.get_record("jobs", job)
		allowed[job] = [rec.weapons, rec.shields, rec.books]
	check_eq(allowed, {"chemist": [["pistol", "rifle"], false, false], "priest": [["scepter"], false, false],
		"wizard": [["staff", "wand"], false, true], "time_caster": [["staff"], false, false],
		"white_mage": [["staff", "wand"], false, true]})
	var hands := {}
	for id in ["tinkers_pistol", "longbarrel_rifle", "oak_staff", "birch_wand", "bronze_scepter", "apprentice_grimoire", "bronze_square_shield"]:
		hands[id] = [db.get_record("items", id).weapon_class, db.get_record("items", id).hands]
	check_eq(hands, {"tinkers_pistol": ["pistol", "one_hand"], "longbarrel_rifle": ["rifle", "two_handed"],
		"oak_staff": ["staff", "two_handed"], "birch_wand": ["wand", "one_hand"], "bronze_scepter": ["scepter", "two_handed"],
		"apprentice_grimoire": ["book", "off_hand"], "bronze_square_shield": ["shield", "off_hand"]})
	var p := Party.create(db, ["toma"], {"tinkers_pistol": 1, "longbarrel_rifle": 1, "oak_staff": 1, "birch_wand": 1,
		"bronze_scepter": 1, "apprentice_grimoire": 1, "bronze_square_shield": 1, "iron_crossbow": 1})
	var m := p.member("toma")
	m.level = 10
	m.gear.erase("weapon")
	m.job = "wizard"
	check_eq(p.equip_problem(db, m, "shield", "bronze_square_shield"), "Wizards can't wield shields.")
	check_eq(p.equip_problem(db, m, "weapon", "bronze_scepter"), "Wizards can't wield this weapon.")
	check_eq(p.equip_problem(db, m, "shield", "apprentice_grimoire"), "An off-hand book needs a wand in the main hand.")
	check(p.equip(db, m, "weapon", "oak_staff"))
	check_eq(p.equip_problem(db, m, "shield", "apprentice_grimoire"), "An off-hand book needs a wand in the main hand.", "not beside a staff")
	check(p.equip(db, m, "weapon", "birch_wand") and p.equip(db, m, "shield", "apprentice_grimoire"), "a wand and its book")
	check(p.equip(db, m, "weapon", "oak_staff"), "the staff goes back on...")
	check(not m.gear.has("shield") and p.owned("apprentice_grimoire") == 1 and p.owned("birch_wand") == 1, "...and the wand and book go back")
	check(p.equip(db, m, "weapon", "birch_wand") and p.equip(db, m, "shield", "apprentice_grimoire"))
	check(p.unequip(db, m, "weapon") and not m.gear.has("shield"), "taking the wand off puts the book away too")
	check_eq(p.owned("apprentice_grimoire"), 1)
	m.job = "white_mage"
	check(p.equip(db, m, "weapon", "birch_wand") and p.equip(db, m, "shield", "apprentice_grimoire"), "White Mages carry a wand and book too")
	check_eq(Party.gear_off_for(db, m, "time_caster").map(func(g: Dictionary) -> String: return g.item), ["birch_wand", "apprentice_grimoire"], "Time Casters hold only staves")
	check_eq(Party.gear_off_for(db, m, "priest").map(func(g: Dictionary) -> String: return g.reason),
		["Priests can't wield this weapon.", "Priests can't carry off-hand books."])
	p.unequip(db, m, "weapon")
	m.job = "priest"
	check_eq(p.slot_options(db, m, "weapon").filter(func(o: Dictionary) -> bool: return o.enabled).map(func(o: Dictionary) -> String: return o.id), ["bronze_scepter"], "a Priest wields only scepters")
	m.job = "chemist"
	check(p.equip(db, m, "weapon", "tinkers_pistol"))
	check_eq(p.equip_problem(db, m, "shield", "bronze_square_shield"), "Chemists can't wield shields.")
	check_eq(Party.loadout_problems(db, ["tinkers_pistol", "iron_crossbow"], 10, "chemist"), PackedStringArray(["iron_crossbow: Chemists can't dual wield."]))
	db.get_record("jobs", "chemist").shields = true  # a shield beside a pistol, for this test
	check_eq(Party.loadout_problems(db, ["tinkers_pistol", "bronze_square_shield"], 10, "chemist"), PackedStringArray(["bronze_square_shield: A pistol keeps the off hand free."]))
	check(p.equip(db, m, "shield", "bronze_square_shield"), "an off-hand item...")
	check(not m.gear.has("weapon") and p.owned("tinkers_pistol") == 1, "...sends the pistol back to the stash")
	check(p.equip(db, m, "weapon", "tinkers_pistol") and not m.gear.has("shield"), "and the pistol frees the off hand again")
	db.get_record("jobs", "chemist").shields = false
	check(p.equip(db, m, "weapon", "longbarrel_rifle") and p.battle_unit(db, m).attack == "rifle_shot", "a Chemist can take up the rifle")
	check(p.battle_unit(db, m).hands_full(db), "the rifle takes both hands")
	check(p.equip(db, m, "weapon", "tinkers_pistol") and not p.battle_unit(db, m).hands_full(db), "the pistol leaves a hand free")


func test_older_saves_put_gear_the_hands_rules_refuse_back_in_the_stash() -> void:
	var db := GameData.load_all()
	var p := Party.create(db, ["toma", "practice_chemist"], {})
	var saved := p.to_dict()
	saved.version = 6
	saved.members[0].gear = {"weapon": "oak_staff", "shield": "bronze_square_shield"}
	saved.members[1].gear = {"weapon": "tinkers_pistol", "shield": "bronze_square_shield"}
	check(Party.validate_dict(db, saved).is_empty(), "\n".join(Party.validate_dict(db, saved)))
	var loaded := Party.from_dict(db, saved)
	check_eq(loaded.member("toma").gear, {"weapon": "oak_staff"} as Dictionary[String, String])
	check_eq(loaded.member("practice_chemist").gear, {"weapon": "tinkers_pistol"} as Dictionary[String, String])
	check_eq(loaded.owned("bronze_square_shield"), 2, "both shields went to the stash")
	saved.version = Party.VERSION
	check("Wizards can't wield shields." in "\n".join(Party.validate_dict(db, saved)), "current saves must already follow the rules")


func test_jobs_wear_armor_up_to_their_weight() -> void:
	var db := GameData.load_all()
	db.get_record("jobs", "knight").weapons.clear()  # any weapon, for this test
	var p := Party.create(db, ["rhen"], {"steel_armor": 1, "chain_coat": 1, "leather_vest": 1, "iron_helm": 1})
	var rhen := p.member("rhen")
	rhen.level = 10
	check_eq(p.equip_problem(db, rhen, "armor", "steel_armor"), "", "heavy by default")
	db.get_record("jobs", "knight").armor = "medium"
	check_eq(p.equip_problem(db, rhen, "armor", "steel_armor"), "Knights can't wear heavy armor.")
	check_eq(p.equip_problem(db, rhen, "armor", "chain_coat"), "", "medium fits")
	check_eq(p.equip_problem(db, rhen, "armor", "leather_vest"), "", "lighter fits too")
	db.get_record("jobs", "knight").armor = "light"
	check_eq(p.equip_problem(db, rhen, "armor", "chain_coat"), "Knights can't wear medium armor.")
	check_eq(p.equip_problem(db, rhen, "head", "iron_helm"), "", "pieces without a weight fit every job")
	check_eq(Party.gear_off_for(db, rhen, "knight"), [{"slot": "armor", "item": "chain_coat", "reason": "Knights can't wear medium armor."}] as Array[Dictionary])
	check(db.validate().is_empty(), "\n".join(db.validate()))
	db.get_record("items", "bronze_square_shield").armor_class = "heavy"
	check("weapons and shields have no armor_class" in "\n".join(db.validate()))


func test_dual_wield_puts_a_one_handed_weapon_in_the_off_hand() -> void:
	var db := GameData.load_all()
	db.get_record("jobs", "knight").weapons.clear()  # any weapon, for this test
	var grip := GameData.new_record("abilities")
	grip.merge({"name": "Twin Grip", "kind": "passive", "menu": "passive", "dual_wield": true, "unlock_level": 2}, true)
	db.tables["abilities"]["twin_grip"] = grip
	db.get_record("jobs", "knight").abilities.append("twin_grip")
	check(db.validate().is_empty(), "\n".join(db.validate()))
	var p := Party.create(db, ["rhen"], {"iron_dagger": 2, "bronze_two_handed_sword": 1, "bronze_square_shield": 1})
	var rhen := p.member("rhen")
	rhen.level = 10
	rhen.job_level = 1
	check_eq(p.equip_problem(db, rhen, "shield", "iron_dagger"), "Requires Twin Grip (Job Lv 2).")
	check(not "iron_dagger" in p.slot_options(db, rhen, "shield").map(func(o: Dictionary) -> String: return o.id), "the shield slot lists weapons only once learned")
	rhen.job_level = 2
	check("iron_dagger" in p.slot_options(db, rhen, "shield").map(func(o: Dictionary) -> String: return o.id))
	check(p.equip(db, rhen, "weapon", "iron_dagger") and p.equip(db, rhen, "shield", "iron_dagger"), "a dagger in each hand")
	check_eq(p.owned("iron_dagger"), 0)
	check_eq(p.battle_unit(db, rhen).atk, p.battle_unit(db, rhen, ["iron_blade"]).atk - 4 + 3 + 3, "both weapons add ATK")
	check_eq(p.equip_problem(db, rhen, "shield", "bronze_two_handed_sword"), "Two-handed weapons can't go in the off hand.")
	check(Party.from_dict(db, p.to_dict()) != null, "an off-hand weapon saves")
	check_eq(Party.gear_from_list(db, ["iron_dagger", "leather_vest", "iron_dagger"]), {"weapon": "iron_dagger", "armor": "leather_vest", "shield": "iron_dagger"} as Dictionary[String, String])
	check(Party.loadout_problems(db, ["iron_dagger", "iron_dagger"], 10, "knight", 2).is_empty())
	check_eq(Party.loadout_problems(db, ["iron_dagger", "iron_dagger"], 10, "knight", 1), PackedStringArray(["iron_dagger: Requires Twin Grip (Job Lv 2)."]))
	check_eq(Party.gear_off_for(db, rhen, "squire").map(func(g: Dictionary) -> String: return g.reason), ["Squires can't dual wield."], "the off hand empties for a job without it")
	check(p.equip(db, rhen, "weapon", "bronze_two_handed_sword"), "a two-handed weapon...")
	check(not rhen.gear.has("shield") and p.owned("iron_dagger") == 2, "...sends the off-hand weapon back")


func test_victories_earn_jp_in_the_job_fought_as() -> void:
	var db := GameData.load_all()
	var p := Party.create(db, ["lincs", "imani"])
	var lincs := p.member("lincs")
	check_eq(Party.earn_jp(lincs, "squire", 99), 0)
	check_eq([lincs.job_level, lincs.jp_in("squire")], [1, 99])
	check_eq(Party.earn_jp(lincs, "squire", 1), 1, "100 JP reach Job Lv 2")
	check_eq([lincs.job_level, lincs.jp_in("squire")], [2, 0])
	check_eq(Party.earn_jp(lincs, "squire", 700), 2, "200 and 300 more reach Lv 4, 200 banked")
	check_eq([lincs.job_level, lincs.jp_in("squire")], [4, 200])
	var won := p.award_jp([{"unit": "lincs", "job": "squire", "jp": 100}, {"unit": "imani", "job": "squire", "jp": 100},
		{"unit": "odran", "job": "white_knight", "jp": 100}])
	check_eq(won.map(func(w: Dictionary) -> Array: return [w.unit, w.job_level, w.gained]), [["lincs", 4, 0], ["imani", 2, 1]], "members only")
	check_eq(lincs.jp_in("squire"), 300)
	Party.earn_jp(lincs, "chemist", 300)
	check_eq([lincs.level_in("chemist"), lincs.job, lincs.job_level], [3, "squire", 4], "JP goes to the job fought as")
	lincs.set_job_level("squire", Jobs.MAX_LEVEL)
	check_eq(Party.earn_jp(lincs, "squire", 10000), 0)
	check_eq(lincs.jp_in("squire"), 0, "nothing to bank at the top level")


func test_job_progress_round_trips_through_json() -> void:
	var db := GameData.load_all()
	var p := Party.create(db, ["lincs", "pip"])
	var lincs := p.member("lincs")
	lincs.job_level = 5
	Party.earn_jp(lincs, "squire", 120)
	check(p.change_job(db, lincs, "chemist"))
	Party.earn_jp(lincs, "chemist", 50)
	var saved := p.to_dict()
	check_eq(saved.version, Party.VERSION)
	check_eq(saved.members[0].jobs, {"chemist": {"level": 1, "jp": 50}, "squire": {"level": 5, "jp": 120}})
	check_eq(saved.members[1].jobs, {"squire": {"level": 1, "jp": 0}})
	var text := JSON.stringify(saved)
	var loaded := Party.from_dict(db, JSON.parse_string(text))
	check(loaded != null, ", ".join(Party.validate_dict(db, JSON.parse_string(text))))
	if loaded == null:
		return
	check_eq(JSON.stringify(loaded.to_dict()), text, "same data after a trip through JSON")
	var back := loaded.member("lincs")
	check_eq([back.job, back.job_level, back.level_in("squire"), back.jp_in("squire")], ["chemist", 1, 5, 120])


func test_monk_and_warden_change_jobs_with_the_right_gear() -> void:
	var db := GameData.load_all()
	var p := _party({"great_axe": 1, "great_sword": 1, "warden_plate": 1, "bronze_square_shield": 1})
	var m := p.member("lincs")
	m.set_job_level("white_knight", 5)
	m.set_job_level("black_knight", 5)
	check(p.unequip(db, m, "armor"))
	check(p.change_job(db, m, "warden"))
	check_eq(m.gear.armor, "warden_plate")
	check(m.gear.weapon in ["great_axe", "great_sword"])
	check(not m.gear.has("shield"))
	check(p.equip_problem(db, m, "weapon", "grandfathers_sword") != "")
	check(p.equip_problem(db, m, "shield", "bronze_square_shield") != "")
	for id in ["great_axe", "great_sword", "bronze_two_handed_sword"]:
		check(Party.is_two_handed(db, id))
		check(Party.loadout_problems(db, [id], 1, "warden").is_empty())
	for job: String in Jobs.tree_order(db):
		if job != "warden":
			check(not Party.loadout_problems(db, ["warden_plate"], 99, job).is_empty(), job)
			check(db.get_record("jobs", job).def < db.get_record("jobs", "warden").def)
			check(db.get_record("jobs", job).armor != "extra_heavy")
	m.set_job_level("squire", 3)
	m.set_job_level("brawler", 6)
	m.set_job_level("white_mage", 3)
	check(p.change_job(db, m, "monk"))
	check(not m.gear.has("weapon") and not m.gear.has("shield"))
	check_eq(p.owned("warden_plate"), 1)
	for id: String in db.table("items"):
		if db.get_record("items", id).slot in ["weapon", "shield"]:
			check(not Party.loadout_problems(db, [id], 99, "monk", 10).is_empty(), id)


func test_v5_retired_jobs_keep_earned_jp_and_return_incompatible_gear() -> void:
	var db := GameData.load_all()
	var save := _party().to_dict()
	save.version = 5
	var caster: Dictionary = save.members[0]
	caster.job = "starseer"
	caster.jobs = {"starseer": {"level": 3, "jp": 30}, "stormcaller": {"level": 2, "jp": 20},
		"wizard": {"level": 3, "jp": 10}}
	caster.gear = {"weapon": "oak_staff", "armor": "chain_coat"}
	var tank: Dictionary = save.members[1]
	tank.job = "warden"
	tank.gear = {"weapon": "bronze_dagger", "shield": "bronze_square_shield"}
	tank.jobs.warden = {"level": 4, "jp": 25}
	var p := Party.from_dict(db, save)
	check(p != null, str(Party.validate_dict(db, save)))
	if p == null:
		return
	var m := p.member("lincs")
	check_eq([m.job, m.job_level, m.jp_in(m.job)], ["white_mage", 3, 30])
	check_eq([m.level_in("wizard"), m.jp_in("wizard")], [3, 130])
	check_eq(m.gear, {"weapon": "oak_staff"})
	check_eq(p.member("imani").job_level, 4)
	check(p.member("imani").gear.is_empty())
	check_eq(p.inventory, {"chain_coat": 1, "bronze_dagger": 1, "bronze_square_shield": 1})
	check_eq(Party.from_dict(db, p.to_dict()).to_dict(), p.to_dict(), "no double conversion")
	save.version = 6
	check(Party.from_dict(db, save) == null, "new saves reject retired IDs")
