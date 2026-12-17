@tool
class_name GameData
extends RefCounted
## All content tables from res://data. Each file is { "record_id": { ...fields... } }.
##
## To add a field (a new stat, a flag...), add it to SCHEMA with a default value.
## The Data Editor and validation pick it up automatically.

const DATA_DIR := "res://data"
const MAP_DIR := "res://maps"
const BATTLE_DIR := "res://battles"
const TABLES: PackedStringArray = ["terrain", "jobs", "abilities", "items", "units"]
const FAILED_OUTCOMES: PackedStringArray = ["miss", "dodge", "block", "resist"]

## Field -> default value. The type of the default is the type the field must have.
const SCHEMA := {
	"terrain": {"name": "", "color": "#808080", "move_cost": 1, "walkable": true, "prop": "", "submerges": false},
	"jobs": {
		"name": "", "description": "",
		"hp": 30, "mp": 10, "atk": 5, "def": 5, "mag": 5, "res": 5, "spd": 6,
		"move": 4, "jump": 2, "move_pattern": "free", "attack": "strike", "abilities": [],
	},
	"abilities": {
		"name": "", "description": "", "kind": "physical", "target": "enemy", "menu": "skill",
		"power": 1.0, "range": 1, "min_range": 1, "vertical": 2, "mp_cost": 0, "unlock_level": 1,
		"miss": 0, "dodge": 0, "block": 0, "resist": 0,
	},
	"items": {
		"name": "", "description": "", "slot": "weapon", "rarity": "common", "level": 1,
		"atk": 0, "def": 0, "mag": 0, "res": 0, "spd": 0, "price": 0, "ability": "",
	},
	"units": {
		"name": "", "team": "player", "job": "", "level": 1, "equipment": [],
		"special": false, "ai_controlled": false,
	},
}

## Fields that hold ids from another table (a string or an array of strings).
const REFS := {
	"jobs": {"attack": "abilities", "abilities": "abilities"},
	"items": {"ability": "abilities"},
	"units": {"job": "jobs", "equipment": "items"},
}

## Reference fields that may be left empty ("" means none).
const OPTIONAL_REFS := {"items": ["ability"]}

## Fields limited to a fixed set of values.
const ENUMS := {
	"terrain": {"prop": ["", "tree"]},  # model drawn on top of the tile
	"jobs": {"move_pattern": ["free", "line"]},
	"abilities": {
		"kind": ["physical", "magical", "heal", "revive", "guard"],
		"target": ["enemy", "ally"],
		"menu": ["skill", "shield"],
	},
	"items": {
		"slot": ["weapon", "shield", "head", "armor", "hands", "feet", "accessory", "consumable"],
		"rarity": ["common", "uncommon", "rare", "epic", "legendary"],
	},
	"units": {"team": ["player", "enemy"]},
}

var tables: Dictionary = {}


static func load_all(dir: String = DATA_DIR) -> GameData:
	var db := GameData.new()
	for t in TABLES:
		var d: Variant = JsonUtil.load_file("%s/%s.json" % [dir, t])
		db.tables[t] = d if d is Dictionary else {}
	return db


static func list_maps(dir: String = MAP_DIR) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			out.append(dir.path_join(f))
	out.sort()
	return out


## Scripted battles: a map plus party, damage rules and story events (see BattleState).
static func list_battles(dir: String = BATTLE_DIR) -> PackedStringArray:
	return list_maps(dir)


func save_table(table_name: String, dir: String = DATA_DIR) -> Error:
	return JsonUtil.save_file("%s/%s.json" % [dir, table_name], table(table_name))


func table(table_name: String) -> Dictionary:
	return tables.get(table_name, {})


func get_record(table_name: String, id: String) -> Dictionary:
	return table(table_name).get(id, {})


## A fresh record with every schema field set to its default.
static func new_record(table_name: String) -> Dictionary:
	return SCHEMA.get(table_name, {}).duplicate(true)


static func is_optional_ref(table_name: String, field: String) -> bool:
	return field in OPTIONAL_REFS.get(table_name, [])


static func is_valid_id(table_name: String, id: String) -> bool:
	if table_name == "terrain":
		return id.length() == 1 and id != " " and id != "."
	var re := RegEx.create_from_string("^[a-z0-9_]+$")
	return re.search(id) != null


static func type_name(v: Variant) -> String:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			return "number"
		TYPE_STRING, TYPE_STRING_NAME:
			return "text"
		TYPE_BOOL:
			return "bool"
		TYPE_ARRAY:
			return "list"
		TYPE_DICTIONARY:
			return "object"
	return "unknown"


## Returns human-readable problems. Empty means the content is consistent.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	for t in TABLES:
		var schema: Dictionary = SCHEMA[t]
		for id in table(t):
			var rec: Variant = table(t)[id]
			var where := "%s.%s" % [t, id]
			if not is_valid_id(t, id):
				errors.append("%s: bad id (use lowercase_snake_case; terrain ids are one character)" % where)
			if not rec is Dictionary:
				errors.append("%s: record must be an object" % where)
				continue
			for field in schema:
				if not rec.has(field):
					errors.append("%s: missing field '%s'" % [where, field])
				elif type_name(rec[field]) != type_name(schema[field]):
					errors.append("%s.%s: expected %s, got %s" % [where, field, type_name(schema[field]), type_name(rec[field])])
			for field in ENUMS.get(t, {}):
				if rec.has(field) and not str(rec[field]) in ENUMS[t][field]:
					errors.append("%s.%s: '%s' is not one of %s" % [where, field, rec[field], ENUMS[t][field]])
			if t == "abilities":
				var total := 0
				for field in FAILED_OUTCOMES:
					var chance: Variant = rec.get(field, 0)
					if not (chance is float or chance is int):
						continue  # type error reported above
					if chance < 0 or chance > 100 or chance != int(chance):
						errors.append("%s.%s: expected a whole percent from 0 to 100" % [where, field])
					total += int(chance)
				if total > 100:
					errors.append("%s: miss, dodge, block and resist exceed 100%%" % where)
			for field in REFS.get(t, {}):
				var target: String = REFS[t][field]
				var value: Variant = rec.get(field)
				var ids: Array = value if value is Array else [value]
				for ref in ids:
					if str(ref) == "" and is_optional_ref(t, field):
						continue
					if not table(target).has(str(ref)):
						errors.append("%s.%s: unknown %s id '%s'" % [where, field, target, ref])
	return errors
