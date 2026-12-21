@tool
class_name Items
extends RefCounted
## What an item can do and where the Items screen lists it, read from its record in
## data/items.json. Battles (the Item and Throw Item commands) and the party screens share these rules.
##
## Use: a potion (slot consumable) with the Item command. Throw: any potion, any weapon and any
## throwing item with the Throw Item command, except items the party must keep. Equip: anything that
## goes in a gear slot (Party.GEAR_SLOTS). Discard: the Items screen drops, empties or destroys
## stash copies, as the item's `discard` says. "keep" items can't be discarded or thrown.

## Items screen filters in screen order: id -> [label, slots]. "all" lists everything. An item
## also shows under every filter in its `categories` (GameData.ITEM_CATEGORIES).
const FILTERS := {
	"all": ["All", []],
	"items": ["Items", ["consumable", "misc", "quest"]],
	"head": ["Head", ["head"]],
	"necklace": ["Necklace", ["amulet"]],
	"chest": ["Chest", ["armor"]],
	"belt": ["Belt", ["belt"]],
	"gloves": ["Gloves", ["hands"]],
	"ring": ["Ring", ["ring"]],
	"legs": ["Legs", ["legs"]],
	"boots": ["Boots", ["feet"]],
	"weapons": ["Weapons", ["weapon", "throwing"]],
	"shields": ["Shields", ["shield"]],
}
## Slot names on screen, in the words of the filters.
const SLOT_NAMES := {
	"weapon": "Weapon", "shield": "Shield", "head": "Head", "armor": "Chest", "hands": "Gloves",
	"legs": "Legs", "feet": "Boots", "amulet": "Necklace", "ring": "Ring", "belt": "Belt",
	"consumable": "Potion", "throwing": "Throwing", "misc": "Miscellaneous", "quest": "Quest item",
}
## items.hands on screen.
const HAND_NAMES := {"one_hand": "One Hand", "two_handed": "Two-Handed", "off_hand": "Off-Hand"}
const DISCARD_VERBS := {"drop": "Drop", "empty": "Empty", "destroy": "Destroy", "keep": ""}
const THROWN_SLOTS: PackedStringArray = ["consumable", "weapon", "throwing"]


static func slot_name(slot: String) -> String:
	return str(SLOT_NAMES.get(slot, slot.capitalize()))


## A held item's type on screen, hands first ("Two-Handed · Staff", "Off-Hand · Book"), or its
## slot name for everything else ("Chest").
static func type_name(item: Dictionary) -> String:
	var hands := str(item.get("hands", ""))
	if hands == "":
		return slot_name(str(item.get("slot", "")))
	return "%s · %s" % [HAND_NAMES.get(hands, hands), str(item.get("weapon_class", "")).capitalize()]


static func in_filter(item: Dictionary, filter: String) -> bool:
	if item.is_empty() or not FILTERS.has(filter):
		return false
	if filter == "all":
		return true
	return str(item.get("slot", "")) in FILTERS[filter][1] or filter in item.get("categories", [])


static func is_potion(item: Dictionary) -> bool:
	return str(item.get("slot", "")) == "consumable"


static func can_equip(item: Dictionary) -> bool:
	return str(item.get("slot", "")) in Party.GEAR_SLOTS


static func can_throw(item: Dictionary) -> bool:
	return str(item.get("slot", "")) in THROWN_SLOTS and str(item.get("discard", "drop")) != "keep"


## Whether a battle command ("item" or "throw") lists the item at all.
static func fits_command(item: Dictionary, command: String) -> bool:
	match command:
		"item":
			return is_potion(item)
		"throw":
			return can_throw(item)
	return false


## Why the command can't use the item in battle, or "" when it can. A potion acts through its
## `ability`. A thrown weapon or throwing item hits even without one.
static func command_problem(item: Dictionary, command: String) -> String:
	if not fits_command(item, command):
		return "Can't be used with this command."
	if str(item.get("ability", "")) != "":
		return ""
	if command == "throw" and str(item.get("slot", "")) in ["weapon", "throwing"]:
		return ""
	return "No effect in battle yet."


## "Drop", "Empty" or "Destroy": the Items screen action that removes it. "" for keep items.
static func discard_verb(item: Dictionary) -> String:
	return str(DISCARD_VERBS.get(str(item.get("discard", "drop")), ""))


## What the item can do, for menus: any of "Use", "Throw" and "Equip".
static func uses(item: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if is_potion(item):
		out.append("Use")
	if can_throw(item):
		out.append("Throw")
	if can_equip(item):
		out.append("Equip")
	return out
