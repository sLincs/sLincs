extends RefCounted
## A poseable Sculpted figure. Art recipes may change each piece independently.
## Item stats and the legal contents of the two hands still come from Party.
##
## Every job has its own kit for each sex ("knight", "knight~f"). Kit pieces named
## "<joint>/<slot>" belong to that joint but stay off while the slot is filled
## ("<joint>/<slot>.<field>" when the worn recipe has that field), so a boot replaces the
## foot under it instead of clipping through. Gear goes on through the kit's frames, which
## the bake measures from each body: Chest, Hips, Shoulder*, Grip*, Wrist*, Shin*, Foot*,
## Ankle* and Head. Right-side frames are mirror images, as gear is modelled on the left.

const FigureMesh := preload("res://src/battle/models/figure_mesh.gd")
const EQUIPMENT := preload("res://art/sculpted/equipment.json")
const CREATURES := ["big_parrot", "bat", "ghost", "fire_bomb", "water_bomb", "rock_crab", "earthworm", "water_creature"]
const BRUTES := ["skeletal_remains", "demon", "swamp_monster", "rock_monster"]
## Long sleeves and skirts: these casters swing their arms less.
const ROBES := ["wizard", "priest", "time_caster", "white_mage", "warlock", "saint", "hedge_mage"]
## Jobs whose enemy uniforms appear in Chapter I. Every other job is player-only for now.
const SHARED := ["knight", "squire", "chemist", "fletcher", "brawler", "wizard", "priest", "time_caster", "white_mage"]
## Allied cloth and facing for every job. Enemies use the kit palette (their reds).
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
	"white_knight": ["eef0f7", "2a5bd7"],
	"black_knight": ["262433", "3d6fe0"],
	"lancer": ["1d3f86", "e2bc58"],
	"warden": ["5a4a3c", "2453b8"],
	"samurai": ["1f3f8a", "1b1d2e"],
	"archer": ["6b4a2e", "2c63c9"],
	"ranger": ["46562c", "2b5fc0"],
	"thief": ["2c4f86", "e0ae4a"],
	"ninja": ["1e2238", "3a6fe0"],
	"assassin": ["232338", "3f67d6"],
	"gunslinger": ["6e4a32", "2d5ab8"],
	"warlock": ["1d1d48", "6a8dff"],
	"saint": ["fbf6ea", "2f62d0"],
	"monk": ["d8701f", "1e4fb8"],
}
## The finish of each job's own armor (dyed by worn body armor).
const METALS := {
	"knight": "ab6336", "white_knight": "d6dbec", "black_knight": "35324a", "lancer": "8696aa",
	"warden": "6d6a78", "samurai": "5d2433", "squire": "8a5a3a",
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
## Characters whose own hair pieces sit on the short base cut.
const NAMED := ["imani", "lys", "pip", "odran"]
const BEARDS := {"enemy_wizard": "BeardLong", "hedge_mage": "BeardShort", "brigand": "Stubble"}


class Part:
	var parent: String
	var pivot: Vector3
	var mesh: ArrayMesh
	var upright := false
	var grip := Vector3.ZERO
	var kit := {}  # the kit's motion notes (step, reach, follow), on the Torso


# Indices correspond to pigment() in art-source/sculpted/mesh.py.
enum { FIXED, SKIN, HAIR, IRIS, CLOTH, EDGE, TEAM, JEWEL, METAL, TRIM, GLOVE, BOOT, LEG }
const DEFAULTS := {
	"head": "OpenHelm", "armor": "Breastplate", "hands": "Glove", "legs": "Greave",
	"feet": "Boot", "amulet": "Pendant", "ring": "Ring", "belt": "Belt",
}

const BODY_DYES := {"hands": GLOVE, "feet": BOOT, "legs": LEG, "armor": METAL}

var parts: Dictionary[String, Part] = {}
var meta: Dictionary = {}
var _kit: Dictionary
var _gear: Dictionary = FigureMesh.kits.gear.pieces
var _heads: Dictionary = FigureMesh.kits.heads.pieces
var _female := false
var _paint := PackedColorArray()
var _worn := {}
var _recipes := {}
var _dyes := {}
var _layers: Dictionary[String, FigureMesh] = {}


## The kit for a unit: its job (or story design) in the unit's sex when both exist.
static func kit_for(u: BattleUnit) -> Dictionary:
	var design := u.job
	if u.job == "beast":
		design = "ashfang"
	elif u.data_id in ["brigand", "brigand_archer", "hedge_mage"]:
		design = u.data_id
	var kits: Dictionary = FigureMesh.kits
	if u.gender == "female" and kits.has(design + "~f"):
		return kits[design + "~f"]
	return kits.get(design, kits.squire)


func build(db: GameData, art: CharacterArt, u: BattleUnit, cache: Dictionary, preview: bool) -> Dictionary:
	_kit = kit_for(u)
	meta = _kit.get("meta", {})
	_female = u.gender == "female"
	var person: bool = not _kit.palette.is_empty()
	if person:
		_fit(db, art, u)
	for key: String in _kit.joints:
		var joint: Array = _kit.joints[key]
		_joint(key, joint[0], joint[1])
		_layers[key].add(_kit.pieces[key], _paint)
	if person:
		for key: String in _kit.pieces:
			var owner := key.get_slice("/", 0)
			if "/" in key and _layers.has(owner) and not _covered(key.get_slice("/", 1)):
				_layers[owner].add(_kit.pieces[key], _paint)
		_head(u, preview)
		_dress(u, Party.completed_set(db, u.job, u.equipment))
		_hand(u, "weapon", "R")
		_hand(u, "shield", "L")
	for key: String in parts:
		parts[key].mesh = _layers[key].finish(cache, key == "Head")
	if parts.has("Torso"):
		parts.Torso.kit = meta
	return parts


## True while worn gear replaces a kit piece. rule: "<slot>" or "<slot>.<field>".
func _covered(rule: String) -> bool:
	var slot := rule.get_slice(".", 0)
	if not _worn.has(slot):
		return false
	return not "." in rule or _recipes[slot].has(rule.get_slice(".", 1))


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
	var metal: String = METALS.get(u.job, "444860")
	var glove := "462733" if u.job != "brawler" else "444660"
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
	var face := "FaceF" if _female else "FaceM"
	if CharacterArt.bareheaded_in_battle(u.data_id) and not (preview and _worn.has("head")):
		head.add(_heads[face], _paint)
		head.add(_gear.Lincs, _paint)
		return
	head.add(_kit.pieces.get("Face", _heads[face]), _paint)
	if _kit.pieces.has("Ornament"):
		head.add(_kit.pieces.Ornament, _paint)
	var hat := str(_recipes.get("head", {}).get("shape", ""))
	var helmet := not hat.is_empty() and hat != "Leather"
	var named := u.data_id in NAMED
	var design := str(_kit.id).get_slice("~", 0)
	var masked: bool = meta.get("masked", false) and not helmet and hat != "Leather"
	if helmet:
		_add("Head", "head", "Head")
		if _female and hat != "Visor":
			head.add(_gear.Braid, _paint)
	else:
		# A job helmet gets its own metal, independent of the chest piece.
		var colors := _paint.duplicate()
		colors[METAL] = Color(METALS.get(u.job, "ab6336"))
		if hat == "Leather" and design == "squire":
			_add("Head", "head", "Head", "cap")
			head.add(_gear.Nape, _paint)
			if u.data_id == "lincs":
				head.add(_gear.Forelock, _paint)
		elif _kit.pieces.has("Hat"):
			head.add(_kit.pieces.Hat, colors)
			# The kit says what hair shows with its headwear (see Look.hat in people.py).
			match str(meta.get("hair", "under")):
				"base":
					head.add(_heads[_hair(u)], _paint)
				"short":
					head.add(_heads["HairF" if _female else "HairM"], _paint)
			if _kit.pieces.has("HatHair") and not named:
				head.add(_kit.pieces.HatHair, _paint)
		else:
			head.add(_heads[_hair(u)], _paint)
		if hat == "Leather":
			_add("Head", "head", "Head")
		if u.data_id == "imani" and design in ["squire", "brawler", "chemist"]:
			head.add(_gear.Puff, _paint)
		if u.data_id == "pip" and design in ["squire", "brawler", "chemist"]:
			head.add(_gear.Curls, _paint)
	if named and hat != "Visor" and not masked:
		head.add(_gear[u.data_id.capitalize()], _paint)
	if hat != "Visor" and not masked and not _female and BEARDS.has(u.data_id):
		head.add(_heads[BEARDS[u.data_id]], _paint)


## The base cut for a bareheaded job. Named characters build on the short cuts.
func _hair(u: BattleUnit) -> String:
	if not _female:
		return "HairM"
	return "HairF" if u.data_id in NAMED else "HairLong"


## A gear piece, in its women's cut when the kit is a woman's and one exists.
func _piece(key: String) -> Dictionary:
	if _female and _gear.has(key + "~F"):
		return _gear[key + "~F"]
	return _gear[key]


## A kit frame moved into the joint's space.
func _place(frame: String, joint: String) -> Transform3D:
	var f: Transform3D = _kit.frames.get(frame, Transform3D.IDENTITY)
	return Transform3D(f.basis, f.origin - parts[joint].pivot)


func _add(joint: String, slot: String, frame: String, field := "shape") -> void:
	var recipe: Dictionary = _recipes.get(slot, {})
	if not recipe.has(field) or not _layers.has(joint):
		return
	var place := _place(frame, joint)
	_layers[joint].add(_piece(recipe[field]), _dyes[slot], place)
	if field == "shape" and recipe.has("detail"):
		_layers[joint].add(_piece(recipe.detail), _dyes[slot], place)


func _dress(u: BattleUnit, complete: String) -> void:
	if not parts.has("Mantle") and (u.data_id == "lincs" or _gear.has(complete)):
		var at: Array = meta.get("mantle", [0, 134, -9])
		_joint("Mantle", "Torso", Vector3(at[0], at[1], at[2]))
	if _gear.has(complete):
		_layers.Mantle.add(_gear[complete], _dyes.get("armor", _paint))
	if u.data_id == "lincs":
		_layers.Mantle.add(_gear.Scarf, _paint, Transform3D(Basis.IDENTITY, -parts.Mantle.pivot))
	_add("Torso", "armor", "Chest")
	_add("Insignia", "amulet", "Chest")
	_add("Waist", "armor", "Hips", "hip")
	_add("Waist", "belt", "Hips")
	_add("HandR", "ring", "GripR")
	for side: String in ["R", "L"]:
		var arm := "Arm" + side
		var hand := "Hand" + side
		var shin := "Shin" + side
		_add(arm, "armor", "Shoulder" + side, "shoulder")
		_add(arm, "armor", "Shoulder" + side, "wings")
		_add(hand, "hands", "Grip" + side)
		_cuff(hand, "hands", "Wrist" + side)
		_add(shin, "legs", "Shin" + side)
		_add(shin, "feet", "Foot" + side)
		_cuff(shin, "feet", "Ankle" + side)


## Gloves and boots close over the sleeve or trouser on the limb's own axis.
func _cuff(joint: String, slot: String, frame: String) -> void:
	var recipe: Dictionary = _recipes.get(slot, {})
	if recipe.has("shape") and _gear.has(str(recipe.shape) + "Cuff"):
		_layers[joint].add(_piece(str(recipe.shape) + "Cuff"), _dyes[slot], _place(frame, joint))


func _hand(u: BattleUnit, slot: String, side: String) -> void:
	if not _recipes.has(slot):
		return
	var shape: String = _recipes[slot].shape
	var grip: Vector3 = _kit.sockets["Grip" + side]
	var hand := "Hand" + side
	var key := "Weapon" if side == "R" else "Shield"
	if side == "R" and _recipes[slot].has("sheath") and u.team == "player":
		var at: Array = meta.get("sheath", [-22, 87, 5])
		var hip := Vector3(at[0], at[1], at[2])
		_joint("Sheath", "Torso", hip)
		_layers.Sheath.add(_piece(_recipes[slot].sheath), _dyes[slot])
		_joint(key, "Torso", hip)
		parts[key].grip = grip - parts[hand].pivot
	else:
		_joint(key, hand, grip)
	parts[key].upright = shape in ["staff", "lily", "clock", "wand", "scepter", "rifle", "polearm", "great_axe", "short_bow", "long_bow"]
	var mirror := side == "L" and shape not in ["shield", "book"]
	_layers[key].add(_piece(shape), _dyes[slot], Transform3D(Basis.FLIP_X if mirror else Basis.IDENTITY, Vector3.ZERO))
	if _recipes[slot].has("detail"):
		_layers[key].add(_piece(_recipes[slot].detail), _dyes[slot], Transform3D(Basis.FLIP_X if mirror else Basis.IDENTITY, Vector3.ZERO))
