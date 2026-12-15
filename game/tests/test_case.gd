class_name TestCase
extends RefCounted
## Base for tests. Write methods named test_*; use check()/check_eq().

var failures := PackedStringArray()


func check(condition: bool, message: String = "check failed") -> void:
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if actual != expected:
		failures.append("%sexpected %s, got %s" % [message + ": " if message != "" else "", expected, actual])


## Flat map helper: rows of heights as strings, e.g. ["000", "010"].
func make_map(rows: PackedStringArray, terrain_rows: PackedStringArray = []) -> BattleMap:
	var m := BattleMap.create(rows[0].length(), rows.size())
	for z in rows.size():
		for x in rows[z].length():
			m.set_height(Vector2i(x, z), rows[z][x].to_int())
			if terrain_rows.size() > z:
				m.set_terrain(Vector2i(x, z), terrain_rows[z][x])
	return m


func make_unit(stats: Dictionary = {}) -> BattleUnit:
	var u := BattleUnit.new()
	u.max_hp = 50
	u.hp = 50
	u.atk = 10
	u.def = 5
	u.mag = 10
	u.res = 5
	u.spd = 6
	for k in stats:
		u.set(k, stats[k])
	return u
