extends RefCounted
## A poseable Sculpted figure. Art recipes may change each piece independently.
## Item stats and the legal contents of the two hands still come from Party.

const FigureMesh := preload("res://src/battle/models/figure_mesh.gd")
const EQUIPMENT := preload("res://art/sculpted/equipment.json")
const CREATURES := ["big_parrot", "bat", "ghost", "fire_bomb", "water_bomb", "rock_crab", "earthworm", "water_creature"]
const BRUTES := ["skeletal_remains", "demon", "swamp_monster", "rock_monster"]
const ROBES := ["wizard", "priest", "time_caster", "white_mage", "warlock", "saint"]
# A later job reuses a tailored base, with its own cloth, facing, armor and crest.
const VARIANTS := {
	"white_knight": ["knight", "edeaff", "9581df", "d6d9ed", "Laurel"],
	"black_knight": ["knight", "372248", "b83353", "363450", "Horns"],
	"lancer": ["knight", "1c767d", "8be4de", "468ca0", "Crescent"],
	"warden": ["knight", "154c48", "68c288", "375552", "Diadem"],
	"samurai": ["knight", "ae2839", "f1a33c", "6f283b", "Crescent"],
	"archer": ["fletcher", "2c715b", "c1d38b", "a37743", ""],
	"ranger": ["fletcher", "153a3b", "58b674", "675130", "Laurel"],
	"thief": ["brigand_archer", "255776", "48c1bc", "a45538", "Veil"],
	"ninja": ["brigand_archer", "241e3a", "9294df", "444468", "Veil"],
	"assassin": ["brigand_archer", "491e42", "e34866", "652c50", "Horns"],
	"monk": ["brawler", "dc762e", "703844", "a06648", "Diadem"],
	"gunslinger": ["chemist", "994b34", "293452", "ac6433", ""],
	"warlock": ["wizard", "30204b", "bc4fb5", "48325c", "Horns"],
	"saint": ["priest", "fff5e5", "7094d8", "d4e3ff", "Laurel"],
}
# Blue facings replace the rival reds.
const ALLIES := {
	"knight": ["194aad", "17264b"],
	"squire": ["1554bf", "ffe1a2"],
	"chemist": ["e8992e", "104bc5"],
	"fletcher": ["153fa6", "299bff"],
	"brawler": ["1556cf", "27253c"],
	"wizard": ["123dc0", "e6a440"],
	"priest": ["f6d398", "1843a9"],
	"time_caster": ["13646c", "183eb4"],
	"white_mage": ["fff8df", "145de0"],
}
# Complexion, hair and iris. The four squires and their opponents follow the portrait atlas.
const COLORS := {
	"lincs": ["ffc38a", "392454", "208b9e"],
	"imani": ["af6041", "2f1e45", "d9821a"],
	"pip": ["ffbb82", "bc3917", "367559"],
	"lys": ["ffc39b", "b897d1", "7639aa"],
	"odran": ["de904c", "352537", "378cce"],
	"goblin": ["abb34b", "104854", "ffc82e"],
	"rhen": ["be774d", "553023", "5579a2"],
	"ilsa": ["edac79", "c98133", "488658"],
	"toma": ["c5896b", "2f3658", "62a495"],
	"wren": ["ecae82", "94614c", "6a9a90"],
	"kestrel": ["aa6142", "302439", "a92426"],
	"brigand": ["bf7450", "502e2d", "ad4c22"],
	"brigand_archer": ["ab5f41", "1d2538", "db851a"],
	"hedge_mage": ["bb865d", "afa699", "9c4a68"],
	"practice_chemist": ["dd9361", "743634", "43a87a"],
}


class Part:
	var parent: String
	var pivot: Vector3
	var mesh: ArrayMesh
	var upright := false
	var grip := Vector3.ZERO


# Indices correspond to pigment() in art-source/sculpted/mesh.py.
enum { FIXED, SKIN, HAIR, IRIS, CLOTH, EDGE, TEAM, JEWEL, METAL, TRIM, GLOVE, BOOT, LEG }
const DEFAULTS := {
	"head": "OpenHelm", "armor": "Breastplate", "hands": "Glove", "legs": "Greave",
	"feet": "Boot", "amulet": "Pendant", "ring": "Ring", "belt": "Belt",
}

const BODY_DYES := {"hands": GLOVE, "feet": BOOT, "legs": LEG, "armor": METAL}

var parts: Dictionary[String, Part] = {}
var _kit: Dictionary
var _gear: Dictionary = FigureMesh.kits.gear.pieces
var _paint := PackedColorArray()
var _worn := {}
var _recipes := {}
var _dyes := {}
var _layers: Dictionary[String, FigureMesh] = {}


func build(db: GameData, art: CharacterArt, u: BattleUnit, cache: Dictionary, preview: bool) -> Dictionary:
	var job := u.job
	var design := str(VARIANTS[job][0]) if VARIANTS.has(job) else job
	if job == "beast":
		design = "ashfang"
	elif u.data_id in ["brigand", "brigand_archer", "hedge_mage"]:
		design = u.data_id
	_kit = FigureMesh.kits.get(design, FigureMesh.kits.squire)
	if not _kit.palette.is_empty():
		_fit(db, art, u)
	for key: String in _kit.joints:
		var joint: Array = _kit.joints[key]
		_joint(key, joint[0], joint[1])
		_layers[key].add(_kit.pieces[key], _paint)
	if not _kit.palette.is_empty():
		_head(u, preview)
		_dress(u, Party.completed_set(db, u.job, u.equipment))
		_hand(u, "weapon", "R")
		_hand(u, "shield", "L")
	for key: String in parts:
		parts[key].mesh = _layers[key].finish(cache, key == "Head")
	return parts


func _joint(key: String, parent: String, pivot: Vector3) -> void:
	var part := Part.new()
	part.parent = parent
	part.pivot = pivot
	parts[key] = part
	_layers[key] = FigureMesh.new()


func _fit(db: GameData, art: CharacterArt, u: BattleUnit) -> void:
	var colors: Array = _kit.palette
	var identity: Array = COLORS.get(u.data_id, [colors[3], colors[2], colors[4]])
	var friendly := u.team == "player"
	var cloth: Array = ALLIES.get(u.job, colors) if friendly else colors
	var metal := "ab6336" if u.job == "knight" else "444860"
	if VARIANTS.has(u.job) and _kit.id == VARIANTS[u.job][0]:
		cloth = VARIANTS[u.job].slice(1, 3)
		metal = VARIANTS[u.job][3]
	var glove := "462733" if _kit.id != "brawler" else "444660"
	_paint = PackedColorArray([Color.WHITE, Color(identity[0]), Color(identity[1]), Color(identity[2]),
		Color(cloth[0]), Color(cloth[1]), Color("1857ce" if friendly else "bd1832"),
		Color("27acff" if friendly else "ff1937"), Color(metal), Color("edb450"),
		Color(glove), Color("784131"), Color("2e2837")])
	_worn = Party.gear_from_list(db, Array(u.equipment))
	for slot: String in _worn:
		var id: String = _worn[slot]
		var item := db.get_record("items", id)
		var recipe: Dictionary = EQUIPMENT.data.get(id, {})
		_recipes[slot] = recipe.duplicate()
		_recipes[slot].shape = recipe.get(u.job, recipe.get("shape", DEFAULTS.get(slot, item.weapon_class)))
		var dyes := _paint.duplicate()
		var accent := art.rarity_accent(item.rarity)
		dyes[METAL] = Color(recipe.get("metal", "bed4e6"))
		dyes[TRIM] = Color(recipe.trim) if recipe.has("trim") else (accent if accent.a else _paint[TRIM])
		if recipe.has("jewel"):
			dyes[JEWEL] = Color(recipe.jewel)
		_dyes[slot] = dyes
	for slot: String in BODY_DYES:
		if _dyes.has(slot):
			var channel: int = BODY_DYES[slot]
			_paint[channel] = _dyes[slot][METAL]


func _head(u: BattleUnit, preview: bool) -> void:
	_joint("Head", "Torso", _kit.sockets.Head)
	var head := _layers.Head
	var female := u.gender == "female"
	var face := "FaceF" if female else "FaceM"
	if CharacterArt.bareheaded_in_battle(u.data_id) and not (preview and _worn.has("head")):
		head.add(FigureMesh.kits.squire.pieces[face], _paint)
		head.add(_gear.Lincs, _paint)
		return
	head.add(_kit.pieces[face], _paint)
	var hat := str(_recipes.get("head", {}).get("shape", ""))
	var helmet := not hat.is_empty() and hat != "Leather"
	if helmet:
		_add("Head", "head")
		if female and hat != "Visor":
			head.add(_gear.Braid, _paint)
	else:
		var crown := "Hat" if _kit.pieces.has("Hat") else ("HairF" if female else "HairM")
		# A job helmet gets its own metal, independent of the chest piece.
		var colors := _paint.duplicate()
		colors[METAL] = Color(VARIANTS[u.job][3] if VARIANTS.has(u.job) else "ab6336")
		if hat == "Leather" and _kit.id == "squire":
			_add("Head", "head", Vector3.ZERO, false, "cap")
			head.add(_gear.Nape, _paint)
			if u.data_id == "lincs":
				head.add(_gear.Forelock, _paint)
		else:
			head.add(_kit.pieces[crown], colors)
		if hat == "Leather":
			_add("Head", "head")
		if VARIANTS.has(u.job) and VARIANTS[u.job][4] != "":
			head.add(_gear[VARIANTS[u.job][4]], colors)
		if u.data_id == "imani" and _kit.id in ["squire", "brawler", "chemist"]:
			head.add(_gear.Puff, _paint)
		if u.data_id == "pip" and _kit.id in ["squire", "brawler", "chemist"]:
			head.add(_gear.Curls, _paint)
	if u.data_id in ["imani", "lys", "pip", "odran"] and hat != "Visor" and (helmet or _kit.id != "knight"):
		head.add(_gear[u.data_id.capitalize()], _paint)
	if hat != "Visor" and not female and _kit.pieces.has("Beard") and u.data_id in ["enemy_wizard", "brigand", "hedge_mage"]:
		head.add(_kit.pieces.Beard, _paint)


func _add(joint: String, slot: String, offset := Vector3.ZERO, mirror := false, field := "shape") -> void:
	var recipe: Dictionary = _recipes.get(slot, {})
	if not recipe.has(field):
		return
	_layers[joint].add(_gear[recipe[field]], _dyes[slot], offset, mirror)
	if field == "shape" and recipe.has("detail"):
		_layers[joint].add(_gear[recipe.detail], _dyes[slot], offset, mirror)


func _dress(u: BattleUnit, complete: String) -> void:
	if not parts.has("Mantle") and (u.data_id == "lincs" or _gear.has(complete)):
		_joint("Mantle", "Torso", Vector3(0, 134, -9))
	if _gear.has(complete):
		_layers.Mantle.add(_gear[complete], _dyes.get("armor", _paint))
	if u.data_id == "lincs":
		_layers.Mantle.add(_gear.Scarf, _paint, -parts.Mantle.pivot)
	_add("Torso", "armor", -parts.Torso.pivot)
	_add("Insignia", "amulet")
	_add("Waist", "armor", Vector3.ZERO, false, "hip")
	_add("Waist", "belt")
	_add("HandR", "ring", _kit.sockets.GripR - parts.HandR.pivot)
	for side: String in ["R", "L"]:
		var arm := "Arm" + side
		var hand := "Hand" + side
		var shin := "Shin" + side
		_add(arm, "armor", Vector3.ZERO, side == "R", "shoulder")
		_add(arm, "armor", Vector3.ZERO, side == "R", "wings")
		_add(hand, "hands", _kit.sockets["Grip" + side] - parts[hand].pivot, side == "R")
		_add(shin, "legs", Vector3.ZERO, side == "R")
		_add(shin, "feet", _kit.sockets["Foot" + side] - parts[shin].pivot, side == "R")


func _hand(u: BattleUnit, slot: String, side: String) -> void:
	if not _recipes.has(slot):
		return
	var shape: String = _recipes[slot].shape
	var grip: Vector3 = _kit.sockets["Grip" + side]
	var hand := "Hand" + side
	var key := "Weapon" if side == "R" else "Shield"
	if side == "R" and _recipes[slot].has("sheath") and u.team == "player":
		var hip := Vector3(-22, 87, 5)
		_joint("Sheath", "Torso", hip)
		_add("Sheath", slot, Vector3.ZERO, false, "sheath")
		_joint(key, "Torso", hip)
		parts[key].grip = grip - parts[hand].pivot
	else:
		_joint(key, hand, grip)
	parts[key].upright = shape in ["staff", "lily", "clock", "wand", "scepter", "rifle", "polearm", "great_axe", "short_bow", "long_bow"]
	_add(key, slot, Vector3.ZERO, side == "L" and shape not in ["shield", "book"])
