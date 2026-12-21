@tool
class_name Party
extends RefCounted
## The player's roster and shared stash between battles, with the equip rules. Plain data with no
## nodes: the party and equipment screens read it and send intents (equip, unequip). to_dict() and
## from_dict() keep it ready for a save system.
##
## Members join from data/units.json with their starting job, level and gear, then keep their own.
## Each member keeps a level and JP for every job they have taken. Jobs (the job tree) decides
## which jobs they can change to. Stats come from BattleUnit.from_record, so the screens show the
## numbers a battle uses. Guests explicitly added to a roster have story-locked gear and jobs. A
## member who perishes leaves for good with the gear they wore. HP and MP aren't kept between
## battles: victory restores every survivor. The party also keeps its money (GP) and Quest Points
## (QP). Nothing earns or spends them yet; the party menu shows both.
##
## Start files use the battle-file keys: "party" (unit ids in
## roster order) and "inventory" ({"item_id": count}), plus optional "gp", "qp", "label" and "note".

signal balances_changed

const VERSION := 7  # v2 job level, v3 MP potions, v4 per job, v5 balances, v6 retired jobs, v7 hands
const RETIRED_JOBS := {"stormcaller": "wizard", "starseer": "white_mage"}
const MAX_BALANCE := (1 << 53) - 1  # largest safe integer after a JSON round trip
const LEGACY_POTIONS := {
	"elixir_potion": "magic_potion",
	"large_elixir_potion": "large_magic_potion",
	"super_elixir_potion": "super_magic_potion",
	"huge_elixir_potion": "huge_magic_potion",
}
const MAX_LEVEL := 99
## Gear slots in screen order. Potions and throwing items live only in the stash. Screens show
## the slots by Items.slot_name (armor is Chest, hands Gloves, feet Boots, amulet Necklace).
const GEAR_SLOTS: PackedStringArray = ["weapon", "shield", "head", "armor", "hands", "legs", "feet", "amulet", "ring", "belt"]
## Derived numbers, in screen order. Gear changes only BattleUnit.STATS (atk to eva).
const STATS: PackedStringArray = ["hp", "mp", "atk", "def", "mag", "res", "spd", "acc", "eva", "move", "jump"]


## One member's state between battles.
class Member:
	extends RefCounted
	var unit_id := ""  # key in data/units.json: name, team, special and ai_controlled come from there
	var job := ""
	var level := 1
	var job_levels: Dictionary[String, int] = {}  # job id -> job level; a job never taken is Lv 1
	var jp: Dictionary[String, int] = {}  # job id -> JP banked toward that job's next level
	var gear: Dictionary[String, String] = {}  # slot -> item id; empty slots are absent
	var gear_locked := false  # story-locked: the player can't change this member's gear or job
	## The current job's level, which unlocks that job's abilities.
	var job_level: int:
		get:
			return level_in(job)
		set(value):
			job_levels[job] = value

	func level_in(job_id: String) -> int:
		return job_levels.get(job_id, 1)

	func jp_in(job_id: String) -> int:
		return jp.get(job_id, 0)

	## Sets a job's level (1 to Jobs.MAX_LEVEL) and clears its banked JP. For dev tools and story grants.
	func set_job_level(job_id: String, value: int) -> void:
		job_levels[job_id] = clampi(value, 1, Jobs.MAX_LEVEL)
		jp.erase(job_id)

	## Worn item ids in slot order, the way battles and CharacterArt read them.
	func equipment() -> PackedStringArray:
		return Party.ordered(gear)

	func copy() -> Member:
		var c := Member.new()
		c.unit_id = unit_id
		c.job = job
		c.level = level
		c.job_levels = job_levels.duplicate()
		c.jp = jp.duplicate()
		c.gear = gear.duplicate()
		c.gear_locked = gear_locked
		return c


var members: Array[Member] = []
var inventory: Dictionary[String, int] = {}  # the shared stash: item id -> count
var gp := 0:  # the party's money
	set(value):
		gp = clampi(value, 0, MAX_BALANCE)
		balances_changed.emit()
var qp := 0:  # Quest Points
	set(value):
		qp = clampi(value, 0, MAX_BALANCE)
		balances_changed.emit()


## A new party: units join in roster order with their starting gear; `stash` ({"item_id": count})
## fills the shared inventory.
static func create(db: GameData, roster: PackedStringArray, stash: Dictionary = {}) -> Party:
	var p := Party.new()
	for unit_id in roster:
		p.join(db, unit_id)
	for item_id: Variant in stash:
		p.add_item(str(item_id), int(stash[item_id]))
	return p


## A party from a start file (see the header). Null if it is missing or invalid.
static func load_start(db: GameData, path: String) -> Party:
	var def: Variant = JsonUtil.load_file(path)
	var errors := validate_start(db, def)
	for e in errors:
		push_error("%s: %s" % [path, e])
	if not errors.is_empty():
		return null
	var p := create(db, PackedStringArray(def.get("party", [])), def.get("inventory", {}))
	p.gp = int(def.get("gp", 0))
	p.qp = int(def.get("qp", 0))
	return p


static func validate_start(db: GameData, def: Variant) -> PackedStringArray:
	if not def is Dictionary:
		return PackedStringArray(["expected an object with party and inventory"])
	var errors := PackedStringArray()
	var roster: Variant = def.get("party")
	if not roster is Array or roster.is_empty():
		errors.append("party: expected a list of unit ids")
	else:
		var seen := {}
		for unit_id: Variant in roster:
			var rec := db.get_record("units", str(unit_id))
			if rec.is_empty():
				errors.append("party: unknown unit '%s'" % unit_id)
				continue
			if seen.has(str(unit_id)):
				errors.append("party: %s is listed twice" % unit_id)
			seen[str(unit_id)] = true
			var level := int(rec.get("level", 1))
			for problem in loadout_problems(db, rec.get("equipment", []), level, str(rec.job), int(rec.get("job_level", level))):
				errors.append("party: %s starts with %s" % [unit_id, problem])
	errors.append_array(_inventory_problems(db, def.get("inventory", {})))
	errors.append_array(_purse_problems(def, false))
	return errors


## A unit from data/units.json joins with its starting job, level and gear. AI-controlled allies
## join as guests with story-locked gear. Someone already in the party isn't added twice.
func join(db: GameData, unit_id: String) -> Member:
	if member(unit_id) != null:
		return member(unit_id)
	var rec := db.get_record("units", unit_id)
	var m := Member.new()
	m.unit_id = unit_id
	m.job = str(rec.get("job", ""))
	m.level = clampi(int(rec.get("level", 1)), 1, MAX_LEVEL)
	m.job_level = clampi(int(rec.get("job_level", m.level)), 1, Jobs.MAX_LEVEL)
	m.gear = gear_from_list(db, rec.get("equipment", []))
	m.gear_locked = is_guest(db, unit_id)
	members.append(m)
	return m


func member(unit_id: String) -> Member:
	for m in members:
		if m.unit_id == unit_id:
			return m
	return null


## A member perished: gone for good, and the gear they wore goes with them instead of back to the
## stash. Returns the lost item ids.
func perish(unit_id: String) -> PackedStringArray:
	var m := member(unit_id)
	if m == null:
		return PackedStringArray()
	members.erase(m)
	return m.equipment()


static func display_name(db: GameData, m: Member) -> String:
	return str(db.get_record("units", m.unit_id).get("name", m.unit_id))


## An AI-controlled ally: always played by the AI, shown in the roster as a guest.
static func is_guest(db: GameData, unit_id: String) -> bool:
	return bool(db.get_record("units", unit_id).get("ai_controlled", false))


# --- stash -----------------------------------------------------------------

func owned(item_id: String) -> int:
	return inventory.get(item_id, 0)


func add_item(item_id: String, count: int = 1) -> void:
	if count > 0:
		inventory[item_id] = owned(item_id) + count


## Takes copies out of the stash. False, and nothing taken, when there aren't enough.
func take_item(item_id: String, count: int = 1) -> bool:
	if count < 1 or owned(item_id) < count:
		return false
	if owned(item_id) == count:
		inventory.erase(item_id)
	else:
		inventory[item_id] -= count
	return true


## Why the Items screen can't drop, empty or destroy `count` stash copies, or "" when it can.
## Worn gear isn't in the stash. Items whose `discard` is "keep" never leave.
func discard_problem(db: GameData, item_id: String, count: int = 1) -> String:
	var item := db.get_record("items", item_id)
	if item.is_empty():
		return "Unknown item."
	if Items.discard_verb(item) == "":
		return "%s can't be discarded." % item.get("name", item_id)
	if count < 1 or owned(item_id) < count:
		return "Not enough in the stash."
	return ""


## Drops, empties or destroys stash copies for good. False, and nothing removed, when
## discard_problem() has a reason.
func discard(db: GameData, item_id: String, count: int = 1) -> bool:
	return discard_problem(db, item_id, count) == "" and take_item(item_id, count)


# --- equipment -------------------------------------------------------------

static func slot_of(db: GameData, item_id: String) -> String:
	return str(db.get_record("items", item_id).get("slot", ""))


## Worn item ids in slot order.
static func ordered(gear: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for slot in GEAR_SLOTS:
		if gear.has(slot):
			out.append(str(gear[slot]))
	return out


## Why m can't put item_id in slot, or "" when it can. Only items in the stash count.
func equip_problem(db: GameData, m: Member, slot: String, item_id: String) -> String:
	var item := db.get_record("items", item_id)
	if m.gear_locked:
		return "%s's gear is story-locked." % display_name(db, m)
	if item.is_empty() or not slot in GEAR_SLOTS:
		return "Unknown item or slot."
	if not Items.can_equip(item):
		return "%s can't be worn." % item.get("name", item_id)
	if not fits_slot(db, item_id, slot):
		return "Goes in the %s slot." % Items.slot_name(str(item.get("slot", "")))
	if owned(item_id) < 1:
		return "Not in the stash."
	return _gear_problem(db, _gear_with(db, m.gear, slot, item_id), slot, m.job, m.level, m.job_level)


## Worn gear ({slot: item_id}) from a list of item ids, such as a unit's starting equipment: each
## item in its own slot, a second weapon in the off hand (the shield slot). Extras are dropped.
static func gear_from_list(db: GameData, items: Array) -> Dictionary[String, String]:
	var gear: Dictionary[String, String] = {}
	for value: Variant in items:
		var item_id := str(value)
		var slot := slot_of(db, item_id)
		if slot == "weapon" and gear.has("weapon"):
			slot = "shield"
		if slot in GEAR_SLOTS and not gear.has(slot):
			gear[slot] = item_id
	return gear


## Whether item_id can sit in slot at all: its own slot, or a weapon in the off hand (shield slot).
## The off hand still needs dual wield (see _gear_problem).
static func fits_slot(db: GameData, item_id: String, slot: String) -> bool:
	var own := slot_of(db, item_id)
	return own == slot or (slot == "shield" and own == "weapon")


## A weapon that takes both hands (items.hands "two_handed").
static func is_two_handed(db: GameData, item_id: String) -> bool:
	var item := db.get_record("items", item_id)
	return item.get("slot") == "weapon" and item.get("hands") == "two_handed"


## A weapon that leaves nothing in the off hand: two-handed, or one-handed with the other hand
## kept free (GameData.FREE_HAND, such as a pistol).
static func fills_both_hands(db: GameData, item_id: String) -> bool:
	var item := db.get_record("items", item_id)
	return is_two_handed(db, item_id) or (item.get("slot") == "weapon" and str(item.get("weapon_class", "")) in GameData.FREE_HAND)


## Why the main hand's weapon ("" for none) and the off hand's item can't go together, or "".
## An off-hand book needs a wand (GameData.BOOK_PAIRS) in the main hand.
static func _hands_problem(db: GameData, weapon_id: String, off_id: String) -> String:
	if off_id == "":
		return ""
	var weapon := db.get_record("items", weapon_id)
	var weapon_class := str(weapon.get("weapon_class", ""))
	if weapon_id != "" and is_two_handed(db, weapon_id):
		return "The two-handed weapon needs both hands."
	if weapon_id != "" and weapon_class in GameData.FREE_HAND:
		return "A %s keeps the off hand free." % weapon_class.replace("_", " ")
	if db.get_record("items", off_id).get("weapon_class") == "book" and not weapon_class in GameData.BOOK_PAIRS:
		return "An off-hand book needs a %s in the main hand." % " or ".join(GameData.BOOK_PAIRS).replace("_", " ")
	return ""


## gear with slot holding item_id ("" empties it). The newest choice wins the hands: a weapon
## that fills both hands, or one an off-hand book doesn't go with, empties the off hand, and an
## off-hand item takes off a weapon that fills both hands.
static func _gear_with(db: GameData, gear: Dictionary, slot: String, item_id: String) -> Dictionary:
	var out := gear.duplicate()
	if item_id == "":
		out.erase(slot)
	else:
		out[slot] = item_id
	if not out.has("shield"):
		return out
	var weapon := str(out.get("weapon", ""))
	if slot == "weapon" and _hands_problem(db, weapon, str(out["shield"])) != "":
		out.erase("shield")
	elif slot == "shield" and item_id != "" and weapon != "" and fills_both_hands(db, weapon):
		out.erase("weapon")
	return out


## Worn items in `before` that `after` no longer holds in the same slot. `changed` names a slot
## whose item comes off even when the same item id goes back on.
static func _taken_off(before: Dictionary, after: Dictionary, changed: String = "") -> PackedStringArray:
	var out := PackedStringArray()
	for slot in GEAR_SLOTS:
		if before.has(slot) and (slot == changed or after.get(slot, "") != before[slot]):
			out.append(str(before[slot]))
	return out


## Why gear[slot] can't be worn alongside the rest of gear, or "" when it can: the item's own wear
## rules, then the hands (_hands_problem). The off hand (shield slot) holds a one-handed weapon
## only once the job has learned dual wield.
static func _gear_problem(db: GameData, gear: Dictionary, slot: String, job: String, level: int, job_level: int) -> String:
	var item_id := str(gear[slot])
	if slot == "shield" and slot_of(db, item_id) == "weapon":
		if is_two_handed(db, item_id):
			return "Two-handed weapons can't go in the off hand."
		var no_dual := dual_wield_problem(db, job, job_level)
		if no_dual != "":
			return no_dual
	var reason := _wear_problem(db, item_id, job, level, job_level)
	if reason != "" or slot != "shield":
		return reason
	return _hands_problem(db, str(gear.get("weapon", "")), item_id)


## Why job (at job_level) can't hold a weapon in each hand, or "" once a learned passive with
## `dual_wield` allows it.
static func dual_wield_problem(db: GameData, job: String, job_level: int) -> String:
	var job_rec := db.get_record("jobs", job)
	var learned := BattleUnit.learned_skills(db, job, job_level)
	for id: Variant in job_rec.get("abilities", []):
		var skill := db.get_record("abilities", str(id))
		if skill.get("dual_wield", false):
			if str(id) in learned:
				return ""
			return "Requires %s (Job Lv %d)." % [skill.get("name", id), int(skill.get("unlock_level", 1))]
	return "%ss can't dual wield." % job_rec.get("name", job)


## Shared by the equipment screen, starting loadouts and save validation. Empty jobs means
## general gear. The set's job applies to every piece, even before the set is complete.
static func _wear_problem(db: GameData, item_id: String, job: String, level: int, job_level: int) -> String:
	var item := db.get_record("items", item_id)
	if int(item.get("level", 1)) > level:
		return "Requires Lv %d." % int(item.get("level", 1))
	var gear_set := db.equipment_set_for(item_id)
	if not gear_set.is_empty() and gear_set.job != job:
		return "Requires %s." % db.get_record("jobs", gear_set.job).name
	var allowed: Array = item.get("jobs", [])
	if not allowed.is_empty() and not job in allowed:
		return "Can't be worn by this job."
	var job_rec := db.get_record("jobs", job)
	if item.get("slot") == "shield" and item.get("weapon_class") == "book" and not job_rec.get("books", false):
		return "%ss can't carry off-hand books." % job_rec.get("name", job)
	if item.get("slot") == "shield" and item.get("weapon_class") != "book" and not job_rec.get("shields", true):
		return "%ss can't wield shields." % job_rec.get("name", job)
	var weight := str(item.get("armor_class", ""))
	if weight != "" and GameData.ARMOR_CLASSES.find(weight) > GameData.ARMOR_CLASSES.find(str(job_rec.get("armor", "heavy"))):
		return "%ss can't wear %s armor." % [job_rec.get("name", job), weight.replace("_", " ")]
	if item.get("slot") == "weapon":
		return _weapon_problem(db, str(item.get("weapon_class", "")), job, job_level)
	return ""


## The job's `weapons` list (empty: any class), plus classes its learned passives add.
static func _weapon_problem(db: GameData, weapon_class: String, job: String, job_level: int) -> String:
	var job_rec := db.get_record("jobs", job)
	var classes: Array = job_rec.get("weapons", [])
	if classes.is_empty() or weapon_class in classes:
		return ""
	var learned := BattleUnit.learned_skills(db, job, job_level)
	for id: Variant in job_rec.get("abilities", []):
		var skill := db.get_record("abilities", str(id))
		if skill.get("weapon_class", "") == weapon_class:
			if str(id) in learned:
				return ""
			return "Requires %s (Job Lv %d)." % [skill.get("name", id), int(skill.get("unlock_level", 1))]
	return "%ss can't wield this weapon." % job_rec.get("name", job)


## Art changes only when the wearer has every exact Legendary piece of a set for their job.
static func completed_set(db: GameData, job: String, worn: PackedStringArray) -> String:
	for id in db.table("equipment_sets"):
		var gear_set := db.get_record("equipment_sets", id)
		if gear_set.job != job or gear_set.pieces.is_empty():
			continue
		var complete := true
		for item_id in gear_set.pieces:
			if not item_id in worn or db.get_record("items", item_id).get("rarity") != "legendary" \
					or _wear_problem(db, item_id, job, MAX_LEVEL, Jobs.MAX_LEVEL) != "":
				complete = false
				break
		if complete:
			return id
	return ""


## Puts an owned item in slot. Whatever the slot held goes back to the stash, and so does
## whatever the hands rules push off (_gear_with): the off hand's item under a two-handed weapon
## or a pistol, a pistol or two-handed weapon when an off-hand item goes on. False when
## equip_problem() has a reason.
func equip(db: GameData, m: Member, slot: String, item_id: String) -> bool:
	if equip_problem(db, m, slot, item_id) != "":
		return false
	take_item(item_id)
	_wear(m, _gear_with(db, m.gear, slot, item_id), slot)
	return true


## Takes off what slot holds and returns it to the stash, with an off-hand book its wand leaves
## behind. False for an empty or story-locked slot.
func unequip(db: GameData, m: Member, slot: String) -> bool:
	if m.gear_locked or not m.gear.has(slot):
		return false
	_wear(m, _gear_with(db, m.gear, slot, ""), slot)
	return true


## Gives m the gear `after` in place of what `changed` held, returning what came off to the stash.
func _wear(m: Member, after: Dictionary, changed: String) -> void:
	for item_id in _taken_off(m.gear, after, changed):
		add_item(item_id)
	m.gear.clear()
	for slot: String in after:
		m.gear[slot] = str(after[slot])


## Owned items that fit slot, best first: [{"id", "count", "enabled", "reason"}]. Menus list only
## what the party owns. A member who has learned dual wield also sees weapons for the shield slot. Items m can't wear yet stay listed, disabled, with the reason.
func slot_options(db: GameData, m: Member, slot: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var off_hand := slot == "shield" and dual_wield_problem(db, m.job, m.job_level) == ""
	for item_id in inventory:
		if (slot_of(db, item_id) == slot or (off_hand and slot_of(db, item_id) == "weapon")) and owned(item_id) > 0:
			var reason := equip_problem(db, m, slot, item_id)
			out.append({"id": item_id, "count": owned(item_id), "enabled": reason == "", "reason": reason})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _lists_before(db, a, b))
	return out


## Wearable first, then higher level, rarer, and by name.
static func _lists_before(db: GameData, a: Dictionary, b: Dictionary) -> bool:
	if a.enabled != b.enabled:
		return a.enabled
	var ia := db.get_record("items", a.id)
	var ib := db.get_record("items", b.id)
	if int(ia.get("level", 1)) != int(ib.get("level", 1)):
		return int(ia.get("level", 1)) > int(ib.get("level", 1))
	if rarity_rank(ia) != rarity_rank(ib):
		return rarity_rank(ia) > rarity_rank(ib)
	if str(ia.get("name", "")) != str(ib.get("name", "")):
		return str(ia.get("name", "")) < str(ib.get("name", ""))
	return str(a.id) < str(b.id)


## 0 for Common up to 4 for Legendary.
static func rarity_rank(item: Dictionary) -> int:
	return maxi(0, Array(GameData.ENUMS.items.rarity).find(str(item.get("rarity", "common"))))


## Problems with worn items at a level: unknown or unwearable items, two items in one slot, or an
## item above the level. Empty means the loadout is valid.
static func loadout_problems(db: GameData, equipment: Array, level: int, job: String, job_level: int = -1) -> PackedStringArray:
	var problems := PackedStringArray()
	if job_level == -1:
		job_level = level
	var taken := {}
	for value: Variant in equipment:
		var item_id := str(value)
		var item := db.get_record("items", item_id)
		var slot := str(item.get("slot", ""))
		if item.is_empty():
			problems.append("unknown item '%s'" % item_id)
		elif not slot in GEAR_SLOTS:
			problems.append("%s, which can't be worn" % item_id)
		else:
			if slot == "weapon" and taken.has("weapon"):
				slot = "shield"  # a second weapon goes in the off hand
			if taken.has(slot):
				problems.append("%s and %s in one %s slot" % [taken[slot], item_id, slot])
			else:
				taken[slot] = item_id
	for slot: String in taken:
		var reason := _gear_problem(db, taken, slot, job, level, job_level)
		if reason != "":
			problems.append("%s: %s" % [taken[slot], reason])
	return problems


# --- derived numbers -------------------------------------------------------

## The record a battle would build m from: data/units.json with m's job, level and gear.
## `equipment` (an Array or PackedStringArray of item ids) replaces the worn gear for a what-if.
func unit_record(db: GameData, m: Member, equipment: Variant = null) -> Dictionary:
	var rec := db.get_record("units", m.unit_id).duplicate(true)
	rec["job"] = m.job
	rec["level"] = m.level
	rec["job_level"] = m.job_level
	rec["equipment"] = Array(m.equipment() if equipment == null else equipment)
	return rec


## m as a battle would field it, at full HP and MP: stats, learned skills and gear.
func battle_unit(db: GameData, m: Member, equipment: Variant = null) -> BattleUnit:
	return BattleUnit.from_record(db, unit_record(db, m, equipment), m.unit_id)


## {stat: value} over STATS. HP and MP are the maximums.
func stats(db: GameData, m: Member, equipment: Variant = null) -> Dictionary:
	var u := battle_unit(db, m, equipment)
	var out := {"hp": u.max_hp, "mp": u.max_mp}
	for s in BattleUnit.STATS:
		out[s] = int(u.get(s))
	out["move"] = u.move
	out["jump"] = u.jump
	return out


## The worn items if slot held item_id instead ("" leaves the slot empty). A two-handed weapon
## takes the off hand's item off too.
func equipment_with(db: GameData, m: Member, slot: String, item_id: String) -> PackedStringArray:
	return ordered(_gear_with(db, m.gear, slot, item_id))


## What putting item_id in slot ("" takes it off) would do, for the screen to show before the
## player commits: {"before": stats, "after": stats, "change": {stat: after - before}}.
func compare(db: GameData, m: Member, slot: String, item_id: String) -> Dictionary:
	var before := stats(db, m)
	var after := stats(db, m, equipment_with(db, m, slot, item_id))
	var change := {}
	for s in STATS:
		change[s] = int(after[s]) - int(before[s])
	return {"before": before, "after": after, "change": change}


# --- jobs ------------------------------------------------------------------

## Why m can't become job_id, or "" when they can. `any_job` skips the job tree's requirements,
## for developers; story locks still apply.
static func job_problem(db: GameData, m: Member, job_id: String, any_job: bool = false) -> String:
	if m.gear_locked:
		return "%s's job is story-locked." % display_name(db, m)
	if not Jobs.is_assignable(db, job_id):
		return "Unknown job."
	if job_id == m.job:
		return "%s is already a %s." % [display_name(db, m), Jobs.job_name(db, job_id)]
	var missing := Jobs.missing_text(db, job_id, m.job_levels)
	if not any_job and missing != "":
		return "Requires %s." % missing
	return ""


## Worn gear job_id can't use, which goes back to the stash on the change: [{"slot", "item",
## "reason"}] in slot order. The usual wear rules apply at m's level in that job.
static func gear_off_for(db: GameData, m: Member, job_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var gear := m.gear.duplicate()
	for slot in GEAR_SLOTS:
		if gear.has(slot):
			var reason := _gear_problem(db, gear, slot, job_id, m.level, m.level_in(job_id))
			if reason != "":
				out.append({"slot": slot, "item": gear[slot], "reason": reason})
				gear.erase(slot)
	return out


## A copy of m as job_id would leave them, without the gear that job can't use. For previews.
static func as_job(db: GameData, m: Member, job_id: String) -> Member:
	var trial := m.copy()
	for off in gear_off_for(db, m, job_id):
		trial.gear.erase(off.slot)
	trial.job = job_id
	return trial


## Stash gear that would fill m's empty slots as m's job wears it: [{"slot", "item"}] in slot
## order, the weapon first so a two-handed one or a pistol leaves the off hand empty and an off-hand
## book only joins a wand. Nothing already worn comes off. Each slot takes the first
## wearable item in slot_options order (higher level, then rarer). `extra` ({item_id: count})
## counts as stash too, for previews where gear is about to come off.
func best_gear(db: GameData, m: Member, extra: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var gear := m.gear.duplicate()
	var left := inventory.duplicate()
	for item_id: String in extra:
		left[item_id] = int(left.get(item_id, 0)) + int(extra[item_id])
	for slot in GEAR_SLOTS:
		if gear.has(slot):
			continue
		var best := {}
		for item_id: String in left:
			if int(left[item_id]) < 1 or not fits_slot(db, item_id, slot) or not Items.can_equip(db.get_record("items", item_id)):
				continue
			var trial := _gear_with(db, gear, slot, item_id)
			if not _taken_off(gear, trial).is_empty() or _gear_problem(db, trial, slot, m.job, m.level, m.job_level) != "":
				continue
			var entry := {"id": item_id, "enabled": true}
			if best.is_empty() or _lists_before(db, entry, best):
				best = entry
		if not best.is_empty():
			gear[slot] = best.id
			left[best.id] = int(left[best.id]) - 1
			out.append({"slot": slot, "item": best.id})
	return out


## What becoming job_id puts on m from the stash (best_gear after gear_off_for). For previews.
func gear_on_for(db: GameData, m: Member, job_id: String) -> Array[Dictionary]:
	var freed := {}
	for off in gear_off_for(db, m, job_id):
		freed[off.item] = int(freed.get(off.item, 0)) + 1
	return best_gear(db, as_job(db, m, job_id), freed)


## A copy of m as job_id would leave them: gear that job can't use off, then the best stash gear
## in every empty slot. For previews; as_job() skips the stash.
func preview_job(db: GameData, m: Member, job_id: String) -> Member:
	var trial := as_job(db, m, job_id)
	for on in gear_on_for(db, m, job_id):
		trial.gear[on.slot] = on.item
	return trial


## Makes job_id m's job, keeping every job's level and JP. Gear the new job can't use goes back to
## the stash, then each empty slot takes the best stash gear the new job can wear (best_gear).
## False, and nothing changes, when job_problem() has a reason.
func change_job(db: GameData, m: Member, job_id: String, any_job: bool = false) -> bool:
	if job_problem(db, m, job_id, any_job) != "":
		return false
	for off in gear_off_for(db, m, job_id):
		unequip(db, m, off.slot)
	m.job = job_id
	m.job_level = m.level_in(job_id)
	for on in best_gear(db, m):
		equip(db, m, on.slot, on.item)
	return true


## Banks JP in one of m's jobs and raises its level at each Jobs.jp_to_next threshold. Returns the
## job levels gained.
static func earn_jp(m: Member, job_id: String, amount: int) -> int:
	var level := m.level_in(job_id)
	var banked := m.jp_in(job_id) + maxi(0, amount)
	var gained := 0
	while level < Jobs.MAX_LEVEL and banked >= Jobs.jp_to_next(level):
		banked -= Jobs.jp_to_next(level)
		level += 1
		gained += 1
	m.job_levels[job_id] = level
	m.jp[job_id] = banked if level < Jobs.MAX_LEVEL else 0
	return gained


## A won battle's JP (BattleState.end_battle "jp": [{"unit", "job", "jp"}]): each member still in
## the party earns it in the job they fought as. Returns [{"unit", "job", "jp", "job_level",
## "gained"}] for the members who earned it.
func award_jp(entries: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in entries:
		var m := member(str(e.unit))
		if m == null:
			continue
		var gained := earn_jp(m, str(e.job), int(e.jp))
		out.append({"unit": m.unit_id, "job": str(e.job), "jp": int(e.jp), "job_level": m.level_in(str(e.job)), "gained": gained})
	return out


# --- saving ----------------------------------------------------------------

func to_dict() -> Dictionary:
	var list := []
	for m in members:
		var gear := {}
		for slot in GEAR_SLOTS:
			if m.gear.has(slot):
				gear[slot] = m.gear[slot]
		var jobs := {m.job: {}}
		for job_id in m.job_levels:
			jobs[job_id] = {}
		for job_id: String in jobs:
			jobs[job_id] = {"level": m.level_in(job_id), "jp": m.jp_in(job_id)}
		list.append({"unit": m.unit_id, "job": m.job, "level": m.level, "jobs": jobs,
			"gear": gear, "gear_locked": m.gear_locked})
	var stash := {}
	for item_id in inventory:
		stash[item_id] = inventory[item_id]
	return {"version": VERSION, "members": list, "inventory": stash, "gp": gp, "qp": qp}


## Only older saves use the placeholder Elixir IDs. New content must use current IDs.
static func _saved_item_id(id: String, version: int) -> String:
	return LEGACY_POTIONS.get(id, id) if version < 3 else id


## A party from to_dict() output, often parsed back from JSON. Null when validate_dict() finds
## problems, so a bad save never half-loads.
static func from_dict(db: GameData, data: Variant) -> Party:
	if not validate_dict(db, data).is_empty():
		return null
	var p := Party.new()
	for e: Dictionary in data.members:
		var m := Member.new()
		m.unit_id = str(e.unit)
		m.job = str(e.job)
		m.level = int(e.level)
		if int(data.version) >= 4:
			m.job_level = 1
			for job_id: Variant in e.jobs:
				m.job_levels[str(job_id)] = mini(int(e.jobs[job_id].level), Jobs.MAX_LEVEL)
				m.jp[str(job_id)] = int(e.jobs[job_id].jp)
		else:
			m.job_level = mini(int(e.get("job_level", m.level)), Jobs.MAX_LEVEL)
		for slot in GEAR_SLOTS:
			if e.gear.has(slot):
				m.gear[slot] = str(e.gear[slot])
		m.gear_locked = e.gear_locked
		if int(data.version) < 6:
			p._migrate_jobs(db, m)
		p.members.append(m)
	for item_id: Variant in data.inventory:
		p.add_item(_saved_item_id(str(item_id), int(data.version)), int(data.inventory[item_id]))
	if int(data.version) < 7:
		for m in p.members:
			p._drop_unfit_gear(db, m)
	if int(data.version) >= 5:
		p.gp = int(data.gp)
		p.qp = int(data.qp)
	return p


## Roll retired jobs into their closest surviving school, including JP spent to gain levels.
## Old Wardens lose their shield and one-handed weapons, old casters their heavier armor.
func _migrate_jobs(db: GameData, m: Member) -> void:
	var recheck := m.job == "warden" or RETIRED_JOBS.has(m.job)
	for old: String in RETIRED_JOBS:
		if not m.job_levels.has(old):
			continue
		var points := m.jp_in(old)
		for lv in range(1, m.level_in(old)):
			points += Jobs.jp_to_next(lv)
		earn_jp(m, RETIRED_JOBS[old], points)
		m.job_levels.erase(old)
		m.jp.erase(old)
	if recheck:
		m.job = RETIRED_JOBS.get(m.job, m.job)
		for off in gear_off_for(db, m, m.job):
			m.gear.erase(off.slot)
			add_item(off.item)


## Saves before v7 predate the hands rules (no shields for casters and Chemists, a pistol's free
## hand, a book beside a wand): gear m's job can't use now goes back to the stash.
func _drop_unfit_gear(db: GameData, m: Member) -> void:
	for off in gear_off_for(db, m, m.job):
		m.gear.erase(off.slot)
		add_item(off.item)


## Validate old saves against their original equipment rules before migrating any member.
static func _legacy_job_data(db: GameData) -> GameData:
	var legacy := GameData.new()
	legacy.tables = db.tables.duplicate()
	legacy.tables.jobs = db.table("jobs").duplicate()
	for id: String in RETIRED_JOBS:
		legacy.tables.jobs[id] = {"weapons": ["staff"], "shields": false, "armor": "heavy"}
	legacy.tables.jobs.warden = {"weapons": ["long_sword", "dagger"], "shields": true, "armor": "heavy"}
	return legacy


## Why data can't load as a party: types, known ids, levels 1 to MAX_LEVEL, gear in the right slot
## (and, from v7, wearable as saved), and a version this game can read. Empty means from_dict() accepts it.
static func validate_dict(db: GameData, data: Variant) -> PackedStringArray:
	if not data is Dictionary:
		return PackedStringArray(["party data must be an object"])
	var errors := PackedStringArray()
	var version := int(data.version) if _is_whole(data.get("version")) else 0
	if version < 1:
		errors.append("version: expected a whole number")
	elif version > VERSION:
		errors.append("version %d is newer than this game reads (%d)" % [version, VERSION])
	if version < 6:
		db = _legacy_job_data(db)
	var list: Variant = data.get("members")
	if not list is Array:
		errors.append("members: expected a list")
		list = []
	var seen := {}
	for i in list.size():
		var e: Variant = list[i]
		var where := "members[%d]" % i
		if not e is Dictionary:
			errors.append(where + ": expected an object")
			continue
		var unit_id := str(e.get("unit", ""))
		if db.get_record("units", unit_id).is_empty():
			errors.append("%s.unit: unknown unit '%s'" % [where, unit_id])
		elif seen.has(unit_id):
			errors.append("%s.unit: %s is listed twice" % [where, unit_id])
		seen[unit_id] = true
		var job := str(e.get("job", ""))
		if db.get_record("jobs", job).is_empty():
			errors.append("%s.job: unknown job '%s'" % [where, e.get("job", "")])
		var level: Variant = e.get("level")
		var level_ok := _is_level(level)
		if not level_ok:
			errors.append("%s.level: expected a whole number from 1 to %d" % [where, MAX_LEVEL])
		var job_level: Variant = 1
		var job_level_ok := true
		if version >= 4:
			var jobs: Variant = e.get("jobs")
			job_level_ok = _check_jobs(db, jobs, where, errors)
			if job_level_ok:
				job_level = jobs.get(job, {"level": 1}).level
		else:
			job_level = e.get("job_level", level if version == 1 else null)
			job_level_ok = _is_level(job_level)
			if not job_level_ok:
				errors.append("%s.job_level: expected a whole number from 1 to %d" % [where, MAX_LEVEL])
		if not e.get("gear_locked") is bool:
			errors.append("%s.gear_locked: expected true or false" % where)
		var gear: Variant = e.get("gear")
		if not gear is Dictionary:
			errors.append("%s.gear: expected an object" % where)
			continue
		for slot: Variant in gear:
			var item_id := str(gear[slot])
			if not str(slot) in GEAR_SLOTS:
				errors.append("%s.gear: unknown slot '%s'" % [where, slot])
			elif not fits_slot(db, item_id, str(slot)):
				errors.append("%s.gear.%s: '%s' doesn't go in this slot" % [where, slot, item_id])
			elif level_ok and job_level_ok and version >= 7:  # older gear meets today's hands on loading
				var reason := _gear_problem(db, gear, str(slot), job, int(level), int(job_level))
				if reason != "":
					errors.append("%s.gear.%s: %s: %s" % [where, slot, item_id, reason])
	errors.append_array(_inventory_problems(db, data.get("inventory"), version))
	if version >= 5:
		errors.append_array(_purse_problems(data, true))
	return errors


## Starting parties can omit either balance. A save must include both.
static func _purse_problems(data: Dictionary, required: bool) -> PackedStringArray:
	var errors := PackedStringArray()
	for key: String in ["gp", "qp"]:
		if not required and not data.has(key):
			continue
		var v: Variant = data.get(key)
		if not _is_whole(v) or v < 0 or v > MAX_BALANCE:
			errors.append("%s: expected a whole number from 0 to %d" % [key, MAX_BALANCE])
	return errors


## Checks a member's "jobs" ({"job_id": {"level", "jp"}}) since v4 and adds any problems to errors.
## True when the levels are usable.
static func _check_jobs(db: GameData, jobs: Variant, where: String, errors: PackedStringArray) -> bool:
	if not jobs is Dictionary:
		errors.append("%s.jobs: expected an object of job levels and JP" % where)
		return false
	var ok := true
	for job_id: Variant in jobs:
		var entry: Variant = jobs[job_id]
		var at := "%s.jobs.%s" % [where, job_id]
		if db.get_record("jobs", str(job_id)).is_empty():
			errors.append("%s: unknown job '%s'" % [at, job_id])
			ok = false
		elif not entry is Dictionary or not _is_level(entry.get("level")):
			errors.append("%s.level: expected a whole number from 1 to %d" % [at, MAX_LEVEL])
			ok = false
		elif not _is_whole(entry.get("jp")) or entry.jp < 0:
			errors.append("%s.jp: expected a whole number from 0 up" % at)
			ok = false
	return ok


static func _is_level(v: Variant) -> bool:
	return _is_whole(v) and int(v) >= 1 and int(v) <= MAX_LEVEL


static func _inventory_problems(db: GameData, inv: Variant, version: int = VERSION) -> PackedStringArray:
	if not inv is Dictionary:
		return PackedStringArray(["inventory: expected an object of item counts"])
	var errors := PackedStringArray()
	for item_id: Variant in inv:
		if db.get_record("items", _saved_item_id(str(item_id), version)).is_empty():
			errors.append("inventory: unknown item '%s'" % item_id)
		elif not _is_whole(inv[item_id]) or int(inv[item_id]) < 1:
			errors.append("inventory.%s: expected a count of 1 or more" % item_id)
	return errors


## JSON numbers load as floats, so 3.0 counts as whole.
static func _is_whole(v: Variant) -> bool:
	return v is int or (v is float and is_finite(v) and v == floorf(v))
