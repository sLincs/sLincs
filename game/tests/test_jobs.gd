extends TestCase
## The job tree: what each member sees in Job Assignment, from the job levels they have earned.

const HIDDEN := Jobs.State.HIDDEN
const LOCKED := Jobs.State.LOCKED
const UNLOCKED := Jobs.State.UNLOCKED


## Job ids a player sees, in list order.
func _shown(db: GameData, levels: Dictionary, current: String = "squire") -> Array:
	return Jobs.listed(db, levels, current).map(func(e: Dictionary) -> String: return e.id)


func test_a_new_squire_sees_squire_chemist_and_priest() -> void:
	var db := GameData.load_all()
	check_eq(_shown(db, {"squire": 1}), ["squire", "chemist", "priest"])
	for job in ["wizard", "knight", "white_knight"]:
		check_eq(Jobs.state(db, job, {}, "squire"), HIDDEN, job)
	check_eq(Jobs.state(db, "squire", {}, "squire"), UNLOCKED)
	check(not "goblin" in _shown(db, {"squire": 99, "chemist": 99, "priest": 99}), "monster jobs are never in the tree")


func test_developers_list_every_job_in_tree_order_with_its_player_state() -> void:
	var db := GameData.load_all()
	check_eq(Array(Jobs.tree_order(db)), ["squire", "chemist", "priest", "wizard", "knight", "fletcher", "brawler", "white_mage", "time_caster", "thief", "white_knight", "archer", "ninja", "warlock", "saint", "black_knight", "lancer", "monk", "ranger", "warden", "samurai", "assassin", "gunslinger"], "starting jobs first")
	var everything := Jobs.listed(db, {"squire": 3}, "squire", true)
	check_eq(everything.map(func(e: Dictionary) -> String: return e.id), Array(Jobs.tree_order(db)))
	check_eq(everything.map(func(e: Dictionary) -> Jobs.State: return e.state), [UNLOCKED, UNLOCKED, UNLOCKED, LOCKED, HIDDEN, HIDDEN, HIDDEN, HIDDEN, HIDDEN, UNLOCKED, HIDDEN, HIDDEN, HIDDEN, HIDDEN, HIDDEN, HIDDEN, HIDDEN, HIDDEN, HIDDEN, HIDDEN, HIDDEN, HIDDEN, HIDDEN])


func test_wizard_appears_at_squire_3_and_unlocks_at_chemist_3() -> void:
	var db := GameData.load_all()
	check_eq(Jobs.state(db, "wizard", {"squire": 2, "chemist": 2}), HIDDEN)
	check_eq(Jobs.state(db, "wizard", {"squire": 3}), LOCKED, "visible, greyed out: only Chemist is short")
	check_eq(_shown(db, {"squire": 3}), ["squire", "chemist", "priest", "wizard", "thief"])
	check_eq(Jobs.missing_text(db, "wizard", {"squire": 3}), "Chemist Job Lv 3")
	check_eq(Jobs.state(db, "wizard", {"squire": 3, "chemist": 3}), UNLOCKED)
	check_eq(Jobs.state(db, "wizard", {"chemist": 3}), LOCKED, "the same rule either way round")


func test_knight_needs_squire_5_and_chemist_5() -> void:
	var db := GameData.load_all()
	check_eq(Jobs.state(db, "knight", {"squire": 4, "chemist": 4}), HIDDEN)
	check_eq(Jobs.state(db, "knight", {"squire": 5, "chemist": 4}), LOCKED)
	check_eq(Jobs.state(db, "knight", {"squire": 5, "chemist": 5}), UNLOCKED)
	check_eq(_shown(db, {"squire": 5, "chemist": 5}), ["squire", "chemist", "priest", "wizard", "knight", "fletcher", "brawler", "time_caster", "thief"])


func test_archery_runs_chemist_fletcher_archer_ranger() -> void:
	var db := GameData.load_all()
	check_eq(Jobs.state(db, "fletcher", {"chemist": 2}), HIDDEN)
	check_eq(Jobs.state(db, "fletcher", {"chemist": 3}), UNLOCKED, "Chemist 3")
	check_eq(Jobs.state(db, "archer", {"chemist": 3, "fletcher": 7}), HIDDEN)
	check_eq(Jobs.state(db, "archer", {"fletcher": 8}), UNLOCKED, "Fletcher 8")
	check_eq(Jobs.state(db, "ranger", {"archer": 10}), LOCKED, "greyed out: Knight is short")
	check_eq(Jobs.missing_text(db, "ranger", {"archer": 10, "knight": 6}), "Knight Job Lv 7")
	check_eq(Jobs.state(db, "ranger", {"knight": 7, "archer": 9}), LOCKED)
	check_eq(Jobs.state(db, "ranger", {"knight": 7, "archer": 10}), UNLOCKED, "Knight 7 and Archer 10")
	var weapons := {}
	for job in ["chemist", "fletcher", "archer", "ranger"]:
		weapons[job] = db.get_record("jobs", job).weapons
	check_eq(weapons, {"chemist": ["pistol", "rifle"], "fletcher": ["short_bow"], "archer": ["short_bow", "long_bow"],
		"ranger": ["short_bow", "long_bow", "crossbow"]})
	check_eq(db.get_record("abilities", db.get_record("items", "tinkers_pistol").attack).range, 5, "a Chemist's gun shoots 5 tiles")
	check(db.get_record("jobs", "ranger").shields and not db.get_record("jobs", "archer").shields, "only the Ranger adds a shield")
	check_eq(Array(BattleUnit.learned_skills(db, "ranger", Jobs.MAX_LEVEL)), ["item", "throw"], "the Ranger uses and throws items")


func test_job_levels_stop_at_10() -> void:
	check_eq(Jobs.MAX_LEVEL, 10)
	var db := GameData.load_all()
	db.get_record("jobs", "archer").requirements = {"fletcher": 11}
	db.get_record("abilities", "far_shot").unlock_level = 11
	var problems := "\n".join(db.validate())
	check("jobs.archer.requirements.fletcher: expected a whole Job Lv from 2 to 10" in problems, problems)
	check("abilities.far_shot.unlock_level: expected a whole Job Lv from 1 to 10" in problems, problems)


func test_white_knight_shows_greyed_out_one_job_away() -> void:
	var db := GameData.load_all()
	var full := {"priest": 6, "knight": 6, "chemist": 5, "squire": 5}
	check_eq(Jobs.state(db, "white_knight", full), UNLOCKED)
	check_eq(Jobs.state(db, "white_knight", {}), HIDDEN)
	for job: String in full:
		var short := full.duplicate()
		short[job] -= 1
		check_eq(Jobs.state(db, "white_knight", short), LOCKED, "only %s short" % job)
		for other: String in full:
			if other != job:
				var two := short.duplicate()
				two[other] -= 1
				check_eq(Jobs.state(db, "white_knight", two), HIDDEN, "%s and %s short" % [job, other])
	var rows := Jobs.requirements(db, "white_knight", {"priest": 6, "knight": 2})
	check_eq(rows.map(func(r: Dictionary) -> Array: return [r.job, r.level, r.have, r.met]),
		[["priest", 6, 6, true], ["knight", 6, 2, false], ["chemist", 5, 1, false], ["squire", 5, 1, false]], "data order")
	check_eq(Jobs.missing_text(db, "white_knight", {"priest": 6, "knight": 5, "chemist": 5, "squire": 5}), "Knight Job Lv 6")


func test_the_current_job_is_always_listed() -> void:
	var db := GameData.load_all()
	check_eq(_shown(db, {"white_knight": 50}, "white_knight"), ["squire", "chemist", "priest", "white_knight", "warden"], "Odran is one prerequisite away from Warden")
	check_eq(_shown(db, {"goblin": 3}, "goblin"), ["goblin", "squire", "chemist", "priest"], "a job outside the tree comes first")


func test_a_single_requirement_stays_hidden_until_it_unlocks() -> void:
	var db := GameData.load_all()
	db.get_record("jobs", "priest").requirements = {"chemist": 4}
	check(db.validate().is_empty(), "\n".join(db.validate()))
	check_eq(Jobs.state(db, "priest", {"chemist": 3}), HIDDEN, "nothing met yet")
	check_eq(Jobs.state(db, "priest", {"chemist": 4}), UNLOCKED)


func test_jp_curve() -> void:
	check_eq([Jobs.jp_to_next(1), Jobs.jp_to_next(2), Jobs.jp_to_next(5)], [100, 200, 500])
	check_eq(Jobs.jp_to_next(Jobs.MAX_LEVEL), 0, "nothing after the top level")


func test_job_tree_data_is_checked() -> void:
	check(GameData.load_all().validate().is_empty())
	var cases := {
		"unknown jobs id 'jester'": func(db: GameData) -> void: db.get_record("jobs", "knight").requirements["jester"] = 2,
		"a job can't require itself": func(db: GameData) -> void: db.get_record("jobs", "knight").requirements["knight"] = 2,
		"goblin isn't assignable": func(db: GameData) -> void: db.get_record("jobs", "knight").requirements["goblin"] = 2,
		"white_knight leads back to squire": func(db: GameData) -> void: db.get_record("jobs", "squire").requirements = {"white_knight": 2},
		"only assignable jobs have requirements": func(db: GameData) -> void: db.get_record("jobs", "goblin").requirements = {"squire": 2},
		"jobs.knight.requirements: expected object": func(db: GameData) -> void: db.get_record("jobs", "knight").requirements = ["squire"],
		"no starting job": func(db: GameData) -> void:
			for id in ["squire", "chemist", "priest"]:
				db.get_record("jobs", id).assignable = false,
	}
	for phrase: String in cases:
		var db := GameData.load_all()
		cases[phrase].call(db)
		var errors := "\n".join(db.validate())
		check(phrase in errors, "%s: got %s" % [phrase, errors])
	for level: Variant in [1, 11, 2.5, "5"]:
		var db := GameData.load_all()
		db.get_record("jobs", "knight").requirements.squire = level
		check("jobs.knight.requirements.squire: expected a whole Job Lv from 2 to 10" in "\n".join(db.validate()), str(level))


func test_the_roster_and_its_requirements() -> void:
	var db := GameData.load_all()
	for gone in ["runeblade", "bladedancer", "herbalist", "shade", "skyreaver", "vanguard", "mender", "arcanist", "skirmisher", "starseer", "stormcaller"]:
		check(db.get_record("jobs", gone).is_empty(), gone + " is removed")
	var expected := {
		"monk": {"white_mage": 3, "squire": 3, "brawler": 6},
		"warden": {"white_knight": 5, "black_knight": 5},
		"thief": {"squire": 3}, "ninja": {"thief": 7, "chemist": 7, "squire": 7},
		"samurai": {"ninja": 10, "knight": 10}, "assassin": {"ninja": 10, "chemist": 10},
		"gunslinger": {"chemist": 10, "assassin": 10}, "warlock": {"time_caster": 10, "wizard": 10},
		"saint": {"knight": 10, "white_mage": 10}, "lancer": {"knight": 10, "brawler": 10},
		"white_mage": {"priest": 3}, "time_caster": {"priest": 3, "chemist": 3},
		"black_knight": {"knight": 6, "wizard": 6, "chemist": 5, "squire": 5},
	}
	for job: String in expected:
		check_eq(Jobs.requirements(db, job, {}).map(func(r: Dictionary) -> Array: return [r.job, r.level]),
			(expected[job] as Dictionary).keys().map(func(k: String) -> Array: return [k, expected[job][k]]), job)
		check(Jobs.is_assignable(db, job), job)


## The longest Attack range a job gets from any weapon it can hold.
func _weapon_reach(db: GameData, job: String) -> int:
	var best := 0
	var classes: Array = db.get_record("jobs", job).weapons
	for id: String in db.table("items"):
		var item := db.get_record("items", id)
		var allowed: Array = item.get("jobs", [])
		if item.get("slot") == "weapon" and item.weapon_class in classes and (allowed.is_empty() or job in allowed) and item.attack != "":
			best = maxi(best, int(db.get_record("abilities", item.attack).range))
	return best


func test_only_the_chemist_and_gunslinger_hold_guns_and_the_gunslinger_outranges_the_ranger() -> void:
	var db := GameData.load_all()
	var gunners: Array = []
	for job: String in db.table("jobs"):
		var weapons: Array = db.get_record("jobs", job).weapons
		if Jobs.is_assignable(db, job) and (weapons.is_empty() or "pistol" in weapons or "rifle" in weapons):
			gunners.append(job)
	check_eq(gunners, ["chemist", "gunslinger"])
	check_eq(_weapon_reach(db, "chemist"), _weapon_reach(db, "gunslinger"), "both carry the rifle")
	check_eq(_weapon_reach(db, "gunslinger"), _weapon_reach(db, "ranger") + 1, "one tile past the Ranger's best long bow")


## {"range", "area", "power"}: the largest of each over a job's damaging skills.
func _offense(db: GameData, job: String) -> Dictionary:
	var out := {"range": 0, "area": 0, "power": 0.0}
	for id: String in db.get_record("jobs", job).abilities:
		var ab := db.get_record("abilities", id)
		if ab.kind in ["physical", "magical"]:
			out.range = maxi(out.range, int(ab.range))
			out.area = maxi(out.area, int(ab.area))
			out.power = maxf(out.power, float(ab.power))
	return out


func test_the_black_knight_trades_reach_for_area_damage_and_defense() -> void:
	var db := GameData.load_all()
	var white := _offense(db, "white_knight")
	var black := _offense(db, "black_knight")
	check_eq(white.range, int(db.get_record("abilities", "quick_shot").range), "the White Knight reaches as far as a short bow")
	check_eq(black.range, white.range - 1, "the Black Knight a little less")
	check(black.area > white.area, "with a bigger area")
	check(black.power > white.power, "and more damage")
	check(db.get_record("jobs", "black_knight").def > db.get_record("jobs", "white_knight").def, "and more defense")
	for job in ["white_knight", "black_knight"]:
		var drains := (db.get_record("jobs", job).abilities as Array).filter(func(id: String) -> bool: return int(db.get_record("abilities", id).life_steal) > 0)
		check(not drains.is_empty(), job + " has life-stealing skills")
	check_eq([db.get_record("jobs", "white_knight").armor, db.get_record("jobs", "saint").armor, db.get_record("jobs", "lancer").armor], ["medium", "medium", "medium"])


func test_job_identities() -> void:
	var db := GameData.load_all()
	var thieves: Array = []
	for job: String in db.table("jobs"):
		for id: String in db.get_record("jobs", job).abilities:
			if db.get_record("abilities", id).kind == "steal":
				thieves.append(job)
	check_eq(thieves, ["thief"], "only the Thief steals")
	for job in ["thief", "ninja", "assassin"]:
		check_eq([db.get_record("jobs", job).weapons, db.get_record("jobs", job).armor], [["dagger"], "light"], job)
	check("dual_wield" in db.get_record("jobs", "ninja").abilities)
	for job in ["samurai", "assassin"]:
		check(Array(BattleUnit.learned_skills(db, job, 1)).any(func(id: String) -> bool: return db.get_record("abilities", id).dual_wield), job + " dual wields from Job Lv 1")
	var samurai := db.get_record("jobs", "samurai")
	check(not samurai.shields and GameData.WEAPON_HANDS.long_sword == "one_hand", "a one-handed blade, but no shield")
	check((samurai.abilities as Array).filter(func(id: String) -> bool: return db.get_record("abilities", id).needs_free_hand).size() >= 3, "sword magic needs a free hand")
	check_eq(db.get_record("jobs", "saint").weapons, ["tome"])
	check_eq(GameData.WEAPON_HANDS.tome, "two_handed")
	check_eq(db.get_record("jobs", "lancer").weapons, ["polearm"])
	var statuses := {}
	for job in ["assassin", "time_caster", "priest"]:
		statuses[job] = (db.get_record("jobs", job).abilities as Array).map(func(id: String) -> String: return db.get_record("abilities", id).status).filter(func(s: String) -> bool: return s != "")
	check_eq(statuses, {"assassin": ["sleep", "charm"], "time_caster": ["haste", "slow", "sleep", "stop"], "priest": ["protect", "shell", "ward"]})
