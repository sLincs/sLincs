extends TestCase
## Guards the real game content: run after any data or map edit.


func test_data_is_consistent() -> void:
	var errors := GameData.load_all().validate()
	check(errors.is_empty(), "\n      ".join(errors))


func test_maps_load_and_validate() -> void:
	var db := GameData.load_all()
	var maps := GameData.list_maps()
	check(maps.size() > 0, "at least one map")
	for path in maps:
		var m := BattleMap.load_file(path)
		check(m != null, "%s loads" % path)
		if m != null:
			var errors := m.validate(db)
			check(errors.is_empty(), "%s: %s" % [path, ", ".join(errors)])
			check_eq(BattleMap.from_dict(m.to_dict()).to_dict(), m.to_dict(), path + " round-trips")


func test_battles_load_and_validate() -> void:
	var db := GameData.load_all()
	var battles := GameData.list_battles()
	check(battles.size() > 0, "at least one battle")
	for path in battles:
		var def := BattleState.load_battle(path)
		var errors := BattleState.validate_battle(db, def)
		check(errors.is_empty(), "%s: %s" % [path, ", ".join(errors)])
		check(BattleState.from_battle(db, def) != null, "%s starts" % path)


func test_units_build_from_data() -> void:
	var db := GameData.load_all()
	for id in db.table("units"):
		var u := BattleUnit.from_data(db, id)
		check(u.max_hp > 0 and u.spd > 0 and u.abilities.size() > 0, "%s has hp, speed and abilities" % id)


func test_character_and_monster_genders() -> void:
	var db := GameData.load_all()
	for id: String in db.table("units"):
		var u := BattleUnit.from_data(db, id)
		if Jobs.is_assignable(db, u.job) or u.job == "elf":
			check(u.gender in ["male", "female"], id)
		else:
			check_eq(u.gender, "none", id)
	db.get_record("units", "lincs").gender = "invalid"
	check("units.lincs.gender" in "\n".join(db.validate()))


func test_json_files_are_canonical() -> void:
	var paths := GameData.list_maps()
	paths.append_array(GameData.list_battles())
	for t in GameData.TABLES:
		paths.append("%s/%s.json" % [GameData.DATA_DIR, t])
	for path in paths:
		var text := FileAccess.get_file_as_string(path)
		check_eq(text, JsonUtil.pretty(JsonUtil.load_file(path)) + "\n", path + " is formatted (run scripts/format-data.sh)")


func test_ability_outcome_percentages_are_checked() -> void:
	var db := GameData.load_all()
	var strike := db.get_record("abilities", "strike")
	strike.miss = 95
	check("exceed 100%" in "\n".join(db.validate()))
	for value in [-1, 1.5, 101]:
		strike.miss = value
		check("whole percent" in "\n".join(db.validate()))
