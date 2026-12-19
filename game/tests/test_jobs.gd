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
	check_eq(Array(Jobs.tree_order(db)), ["squire", "chemist", "priest", "wizard", "knight", "fletcher", "brawler", "herbalist", "white_knight", "shade", "stormcaller", "warden", "skyreaver", "runeblade", "starseer", "bladedancer"], "starting jobs first")
	var everything := Jobs.listed(db, {"squire": 3}, "squire", true)
	check_eq(everything.map(func(e: Dictionary) -> String: return e.id), Array(Jobs.tree_order(db)))
	check_eq(everything.map(func(e: Dictionary) -> Jobs.State: return e.state), [UNLOCKED, UNLOCKED, UNLOCKED, LOCKED, HIDDEN, UNLOCKED, HIDDEN, HIDDEN, HIDDEN, LOCKED, HIDDEN, HIDDEN, HIDDEN, HIDDEN, HIDDEN, HIDDEN])


func test_wizard_appears_at_squire_3_and_unlocks_at_chemist_3() -> void:
	var db := GameData.load_all()
	check_eq(Jobs.state(db, "wizard", {"squire": 2, "chemist": 2}), HIDDEN)
	check_eq(Jobs.state(db, "wizard", {"squire": 3}), LOCKED, "visible, greyed out: only Chemist is short")
	check_eq(_shown(db, {"squire": 3}), ["squire", "chemist", "priest", "wizard", "fletcher", "shade"])
	check_eq(Jobs.missing_text(db, "wizard", {"squire": 3}), "Chemist Job Lv 3")
	check_eq(Jobs.state(db, "wizard", {"squire": 3, "chemist": 3}), UNLOCKED)
	check_eq(Jobs.state(db, "wizard", {"chemist": 3}), LOCKED, "the same rule either way round")


func test_knight_needs_squire_5_and_chemist_5() -> void:
	var db := GameData.load_all()
	check_eq(Jobs.state(db, "knight", {"squire": 4, "chemist": 4}), HIDDEN)
	check_eq(Jobs.state(db, "knight", {"squire": 5, "chemist": 4}), LOCKED)
	check_eq(Jobs.state(db, "knight", {"squire": 5, "chemist": 5}), UNLOCKED)
	check_eq(_shown(db, {"squire": 5, "chemist": 5}), ["squire", "chemist", "priest", "wizard", "knight", "fletcher", "brawler", "herbalist", "shade"])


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
	check_eq(_shown(db, {"white_knight": 50}, "white_knight"), ["squire", "chemist", "priest", "white_knight"], "Odran")
	check_eq(_shown(db, {"vanguard": 3}, "vanguard"), ["vanguard", "squire", "chemist", "priest"], "a job outside the tree comes first")


func test_a_single_requirement_stays_hidden_until_it_unlocks() -> void:
	var db := GameData.load_all()
	db.get_record("jobs", "priest").requirements = {"chemist": 4}
	check(db.validate().is_empty(), "\n".join(db.validate()))
	check_eq(Jobs.state(db, "priest", {"chemist": 3}), HIDDEN, "nothing met yet")
	check_eq(Jobs.state(db, "priest", {"chemist": 4}), UNLOCKED)


func test_jp_curve() -> void:
	check_eq([Jobs.jp_to_next(1), Jobs.jp_to_next(2), Jobs.jp_to_next(5)], [100, 200, 500])
	check_eq(Jobs.jp_to_next(Party.MAX_LEVEL), 0, "nothing after the top level")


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
	for level: Variant in [1, 100, 2.5, "5"]:
		var db := GameData.load_all()
		db.get_record("jobs", "knight").requirements.squire = level
		check("jobs.knight.requirements.squire: expected a whole Job Lv from 2 to 99" in "\n".join(db.validate()), str(level))
