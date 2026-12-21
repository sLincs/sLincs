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
const TABLES: PackedStringArray = [
	"terrain", "jobs", "abilities", "items", "equipment_sets", "loot", "units",
	"kingdoms", "settlements", "world_story", "road_battles", "roads",
]
const FAILED_OUTCOMES: PackedStringArray = ["miss", "dodge", "block", "resist"]

## Field -> default value. The type of the default is the type the field must have.
const SCHEMA := {
	"kingdoms": {"name": "", "quarter": "sw", "after": "", "x": 0, "y": 0},
	"settlements": {"name": "", "kingdom": "", "x": 0, "y": 0, "major": false},
	"world_story": {"name": "", "place": "", "order": 1, "text": ""},
	"roads": {"name": "", "from": "", "to": "", "after": "", "path": [], "battles": []},  # a fight picks one battle at random
	"road_battles": {"name": "", "map": "", "enemies": [], "rewards": [], "chest": ""},
	"terrain": {"name": "", "color": "#808080", "move_cost": 1, "walkable": true, "prop": "", "submerges": false},
	"jobs": {
		"name": "", "description": "",
		"hp": 30, "mp": 10, "atk": 5, "def": 5, "mag": 5, "res": 5, "spd": 6,
		"acc": 0, "eva": 0,  # accuracy and evade, flat percentage points (see Combat.dodge_chance)
		"move": 4, "jump": 2, "move_pattern": "free", "attack": "strike", "abilities": [],
		"weapons": [], "shields": true,  # weapon classes the job wields (empty: any); shield use
		"books": false,  # an off-hand book beside a wand (GameData.BOOK_PAIRS)
		"armor": "heavy",  # heaviest items.armor_class the job wears: light through extra heavy
		"undead": false,  # healing and revival hurt this job (see Combat.effect_kind)
		"assignable": false,  # in the job tree: party members can take it in Job Assignment
		"requirements": {},  # {"job_id": job_level} it takes to unlock; none: a starting job (see Jobs)
	},
	"abilities": {
		"name": "", "description": "", "kind": "physical", "target": "enemy", "menu": "skill",
		"power": 1.0, "range": 1, "min_range": 1, "vertical": 2, "mp_cost": 0, "unlock_level": 1,
		"miss": 0, "dodge": 0, "block": 0, "resist": 0,
		"weapon_class": "",  # a passive that lets its job wield this class once learned
		"command": "",  # a passive that unlocks a battle command once learned: item or throw
		"dual_wield": false,  # a passive that lets the off hand (shield slot) hold a one-handed weapon
		"clear_path": false,  # trees, rocks and high ground between user and target block it
		"area": 0,  # tiles around the target it also reaches (Manhattan distance), like items.area
		"life_steal": 0,  # percent of the damage dealt that heals the user
		"needs_free_hand": false,  # unusable with both hands full: two-handed weapon, shield or second weapon
		"status": "", "status_chance": 100, "status_turns": 3,  # a timed status a hit adds (BattleUnit.STATUSES)
	},
	"items": {
		"name": "", "description": "", "slot": "weapon", "rarity": "common", "level": 1,
		"atk": 0, "def": 0, "mag": 0, "res": 0, "spd": 0, "acc": 0, "eva": 0, "price": 0, "ability": "",
		"restore_hp": 0, "restore_mp": 0,  # fixed amounts for healing and reviving items
		"weapon_class": "",  # weapon type, or the off-hand type of a shield-slot item (shield, book)
		"hands": "",  # one_hand, two_handed or off_hand, set on weapons and off-hand items (HAND_TYPES)
		"jobs": [],
		"armor_class": "",  # light through extra heavy, against jobs.armor; "" fits every job
		"attack": "",  # a weapon's own Attack (such as a gun's long shot); none: the job's attack
		"area": 0,  # tiles around the target an item also reaches when used or thrown (potions: 1)
		"discard": "drop",  # how the Items screen removes it: drop, empty, destroy or keep (never)
		"categories": [],  # extra Items screen filters, beyond the one its slot gives (Items.FILTERS)
	},
	"equipment_sets": {"name": "", "job": "", "pieces": []},
	"loot": {"name": "", "items": {}},  # items: {"item_id": percent}; see Loot
	"units": {
		"name": "", "team": "player", "gender": "male", "job": "", "level": 1, "job_level": 1, "equipment": [],
		"special": false, "ai_controlled": false,
		"loot": "",  # what the gem holds when this unit perishes in battle
	},
}

## Fields that hold ids from another table (a string or an array of strings).
const REFS := {
	"kingdoms": {"after": "world_story"},
	"settlements": {"kingdom": "kingdoms"},
	"world_story": {"place": "settlements"},
	"roads": {"from": "settlements", "to": "settlements", "after": "world_story", "battles": "road_battles"},
	"road_battles": {"enemies": "units", "rewards": "loot", "chest": "loot"},
	"jobs": {"attack": "abilities", "abilities": "abilities"},
	"items": {"ability": "abilities", "jobs": "jobs", "attack": "abilities"},
	"equipment_sets": {"job": "jobs", "pieces": "items"},
	"units": {"job": "jobs", "equipment": "items", "loot": "loot"},
}

## Reference fields that may be left empty ("" means none).
const OPTIONAL_REFS := {"items": ["ability", "attack"], "units": ["loot"], "kingdoms": ["after"]}

## Weapon classes for jobs.weapons, and the hands each takes. Weapons carry both as
## items.weapon_class and items.hands. A two-handed weapon leaves nothing in the off hand.
const WEAPON_HANDS := {
	"dagger": "one_hand", "short_sword": "one_hand", "long_sword": "one_hand", "great_sword": "two_handed",
	"short_bow": "two_handed", "long_bow": "two_handed", "crossbow": "one_hand",
	"pistol": "one_hand", "rifle": "two_handed",
	"staff": "two_handed", "wand": "one_hand", "scepter": "two_handed", "tome": "two_handed",
	"polearm": "one_hand", "great_axe": "two_handed",
}
const WEAPON_CLASSES := [
	"dagger", "short_sword", "long_sword", "great_sword", "short_bow", "long_bow", "crossbow",
	"pistol", "rifle", "staff", "wand", "scepter", "tome", "polearm", "great_axe",
]
## Off-hand types for shield-slot items (hands "off_hand"). jobs.shields and jobs.books allow them.
const OFF_HAND_CLASSES := ["shield", "book"]
const WEAPON_CLASS_OR_NONE := [""] + WEAPON_CLASSES
## items.hands values: "" for everything that isn't held.
const HAND_TYPES := ["", "one_hand", "two_handed", "off_hand"]
## One-handed weapons that keep the other hand empty: nothing goes in the off hand beside them.
const FREE_HAND := ["pistol"]
## Main-hand weapon classes an off-hand book goes with.
const BOOK_PAIRS := ["wand"]
## Armor weights, lightest first. A job wears its `armor` weight and anything lighter.
const ARMOR_CLASSES := ["light", "medium", "heavy", "extra_heavy"]
## Item types. The gear slots are Party.GEAR_SLOTS. A consumable (potion) is used with the Item
## command. Throwing items can only be thrown. Misc and quest items stay in the stash.
const ITEM_SLOTS := ["weapon", "shield", "head", "armor", "hands", "legs", "feet", "amulet", "ring", "belt", "consumable", "throwing", "misc", "quest"]
## Items screen filters an item can join through `categories` (see Items.FILTERS for the rest).
const ITEM_CATEGORIES := ["items", "head", "necklace", "chest", "belt", "gloves", "ring", "legs", "boots", "weapons", "shields"]

## Fields limited to a fixed set of values. On a list field, every entry must be one of them.
const ENUMS := {
	"kingdoms": {"quarter": ["sw", "nw", "ne", "se"]},
	"terrain": {"prop": ["", "tree"]},  # model drawn on top of the tile
	"jobs": {"move_pattern": ["free", "line", "fly"], "weapons": WEAPON_CLASSES + ["fists"], "armor": ARMOR_CLASSES},
	"abilities": {
		"kind": ["physical", "magical", "heal", "revive", "guard", "steal", "status", "passive"],
		"status": ["", "haste", "slow", "protect", "shell", "ward", "sleep", "stop", "charm", "taunt"],
		"target": ["enemy", "ally"],
		"menu": ["skill", "shield", "passive"],
		"weapon_class": WEAPON_CLASS_OR_NONE,
		"command": ["", "item", "throw"],
	},
	"items": {
		"slot": ITEM_SLOTS,
		"weapon_class": WEAPON_CLASS_OR_NONE + OFF_HAND_CLASSES,
		"hands": HAND_TYPES,
		"armor_class": [""] + ARMOR_CLASSES,
		"rarity": ["common", "uncommon", "rare", "epic", "legendary"],
		"discard": ["drop", "empty", "destroy", "keep"],
		"categories": ITEM_CATEGORIES,
	},
	"units": {"team": ["player", "enemy"], "gender": ["male", "female", "none"]},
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


func equipment_set_for(item_id: String) -> Dictionary:
	for gear_set: Dictionary in table("equipment_sets").values():
		if item_id in gear_set.pieces:
			return gear_set
	return {}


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


## Weapons need a weapon class and its hands, shield-slot items an off-hand type and "off_hand",
## everything else neither.
static func _validate_hands(rec: Dictionary, where: String, errors: PackedStringArray) -> void:
	var kind := str(rec.get("weapon_class", ""))
	var hands := str(rec.get("hands", ""))
	match rec.get("slot"):
		"weapon":
			if not kind in WEAPON_CLASSES:
				errors.append("%s: a weapon needs a weapon_class from %s" % [where, WEAPON_CLASSES])
			elif hands != WEAPON_HANDS[kind]:
				errors.append("%s.hands: a %s is %s" % [where, kind, WEAPON_HANDS[kind]])
		"shield":
			if not kind in OFF_HAND_CLASSES:
				errors.append("%s: an off-hand item needs a weapon_class from %s" % [where, OFF_HAND_CLASSES])
			if hands != "off_hand":
				errors.append("%s.hands: off-hand items are off_hand" % where)
		_:
			if kind != "" or hands != "":
				errors.append("%s: only weapons and off-hand items have a weapon_class and hands" % where)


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
				var values: Variant = rec.get(field, [])
				for value: Variant in values if values is Array else [values]:
					if not str(value) in ENUMS[t][field]:
						errors.append("%s.%s: '%s' is not one of %s" % [where, field, value, ENUMS[t][field]])
			if t == "items":
				_validate_hands(rec, where, errors)
			if t == "abilities" and (rec.get("menu") == "passive") != (rec.get("kind") == "passive"):
				errors.append("%s: passive abilities require passive kind and menu" % where)
			if t == "abilities" and rec.get("weapon_class", "") != "" and rec.get("kind") != "passive":
				errors.append("%s: only a passive can grant a weapon class" % where)
			if t == "abilities":
				var unlock: Variant = rec.get("unlock_level")
				if (unlock is float or unlock is int) and (unlock < 1 or unlock > Jobs.MAX_LEVEL or unlock != int(unlock)):
					errors.append("%s.unlock_level: expected a whole Job Lv from 1 to %d" % [where, Jobs.MAX_LEVEL])
			if t == "abilities" and rec.get("dual_wield", false) == true and rec.get("kind") != "passive":
				errors.append("%s: only a passive can grant dual wield" % where)
			if t == "items" and rec.get("armor_class", "") != "" and rec.get("slot") in ["weapon", "shield"]:
				errors.append("%s: weapons and shields have no armor_class" % where)
			if t == "abilities" and rec.get("command", "") != "" and rec.get("kind") != "passive":
				errors.append("%s: only a passive can grant a command" % where)
			if t == "units":
				var rank: Variant = rec.get("job_level")
				if (rank is float or rank is int) and (rank < 1 or rank > Jobs.MAX_LEVEL or rank != int(rank)):
					errors.append("%s.job_level: expected a whole level from 1 to %d" % [where, Jobs.MAX_LEVEL])
			if t == "items":
				var area: Variant = rec.get("area", 0)
				if (area is float or area is int) and (area < 0 or area != int(area)):
					errors.append("%s.area: expected a whole number of tiles from 0 up" % where)
				_validate_restoration(rec, where, errors)
			if t == "loot" and rec.get("items") is Dictionary:
				for problem in Loot.problems(self, rec.items):
					errors.append("%s.items: %s" % [where, problem])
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
	_validate_sets(errors)
	errors.append_array(Jobs.problems(self))
	if errors.is_empty():
		errors.append_array(WorldTravel.problems(self))
	return errors


func _validate_restoration(item: Dictionary, where: String, errors: PackedStringArray) -> void:
	for field in ["restore_hp", "restore_mp"]:
		var amount: Variant = item.get(field)
		if not (amount is float or amount is int):
			return  # type error reported above
		if amount < 0 or amount != int(amount):
			errors.append("%s.%s: expected a whole amount from 0 up" % [where, field])
	var effect: Variant = table("abilities").get(str(item.get("ability", "")))
	var kind := str(effect.get("kind", "")) if effect is Dictionary else ""
	if kind == "revive" and item.restore_hp <= 0:
		errors.append("%s: a revival item needs positive HP" % where)
	elif kind == "heal" and item.restore_hp + item.restore_mp <= 0:
		errors.append("%s: a healing item needs HP or MP" % where)
	elif kind not in ["heal", "revive"] and (item.restore_hp != 0 or item.restore_mp != 0):
		errors.append("%s: restoration needs a heal or revive ability" % where)


func _validate_sets(errors: PackedStringArray) -> void:
	var assigned := {}
	for id in table("equipment_sets"):
		var gear_set: Variant = table("equipment_sets")[id]
		if not gear_set is Dictionary or not gear_set.get("pieces") is Array:
			continue  # type error already reported
		var where := "equipment_sets.%s" % id
		if gear_set.pieces.is_empty():
			errors.append("%s: requires at least one piece" % where)
		var slots := {}
		for key: Variant in gear_set.pieces:
			var item: Variant = table("items").get(str(key))
			if not item is Dictionary:
				continue
			var slot := str(item.get("slot", ""))
			if item.get("rarity") != "legendary" or not slot in Party.GEAR_SLOTS:
				errors.append("%s: %s must be Legendary gear" % [where, key])
			if assigned.has(key) or slots.has(slot):
				errors.append("%s: duplicate piece or slot for %s" % [where, key])
			assigned[key] = true
			slots[slot] = true
			var jobs: Variant = item.get("jobs")
			if jobs is Array and not jobs.is_empty() and not gear_set.get("job") in jobs:
				errors.append("%s: %s excludes the set's job" % [where, key])
