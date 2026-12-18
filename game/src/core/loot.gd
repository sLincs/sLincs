@tool
class_name Loot
extends RefCounted
## Loot tables from data/loot.json: {"name", "items": {"item_id": percent}}. A gem, a chest, the
## lucky tile and a victory reward each roll one table once. One roll from 1 to 100 walks the
## entries in file order, the way Combat.roll walks miss, dodge, block and resist. Whatever the
## percentages leave over finds nothing. Battles roll with their own loot RNG, so picking things up
## never changes a combat roll.


## The item found, or "" for nothing. A certain result uses no RNG.
static func roll(db: GameData, table_id: String, rng: RandomNumberGenerator) -> String:
	var items: Dictionary = db.get_record("loot", table_id).get("items", {})
	var odds := _odds(items)
	if odds.is_empty():
		return ""
	if odds.size() == 1 and int(odds[0][1]) >= 100:
		return str(odds[0][0])
	var die := rng.randi_range(1, 100)
	for entry: Array in odds:
		if die <= int(entry[1]):
			return str(entry[0])
		die -= int(entry[1])
	return ""


## [{"item", "percent"}] in file order, for screens that show the odds. Empty entries are left out.
static func odds(db: GameData, table_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Array in _odds(db.get_record("loot", table_id).get("items", {})):
		out.append({"item": entry[0], "percent": entry[1]})
	return out


static func _odds(items: Variant) -> Array:
	var out := []
	if not items is Dictionary:
		return out
	for item_id: Variant in items:
		var pct: Variant = items[item_id]
		if (pct is int or pct is float) and int(pct) > 0:
			out.append([str(item_id), int(pct)])
	return out


## Why a table's items can't be rolled: unknown items, percentages that aren't whole numbers from 0
## to 100, or a total over 100. Empty means it is fine.
static func problems(db: GameData, items: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	var total := 0
	for item_id: Variant in items:
		if db.get_record("items", str(item_id)).is_empty():
			errors.append("unknown item '%s'" % item_id)
		var pct: Variant = items[item_id]
		if not (pct is int or pct is float) or pct < 0 or pct > 100 or pct != int(pct):
			errors.append("%s: expected a whole percent from 0 to 100" % item_id)
			continue
		total += int(pct)
	if total > 100:
		errors.append("percentages add up to %d%%, over 100%%" % total)
	return errors
