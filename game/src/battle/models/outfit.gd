extends "res://src/battle/models/figure_mesh.gd"
## Build the articulated figure once per distinct outfit. Pivots are in model
## coordinates, so the collar, shoulders, hips and wrists share a fitting space.

const Head := preload("res://src/battle/models/heads.gd")
const GRIP := Vector3(-26, 49, 7)
const ELBOW := Vector3(-24, 66, 0)
const GOLD := Color("#efad45")
const STEEL := Color("#aecee0")
const SILVER := Color("#e0e7f1")
const NAVY := Color("#302c50")
const BOOT := Color("#6f3727")
const LEATHER := Color("#9c5232")
const BELT := Color("#46212a")
const LINEN := Color("#f5dbaa")
const TEAL := Color("#185563")
const RED := Color("#bd2236")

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


var parts: Dictionary[String, Part] = {}
var gear := {}
var trim := {}
var id: String
var job: String
var weapon := ""  # the held weapon's class
var off_hand := ""  # the off-hand item's type: shield, book, or a second weapon's class
const BOWS := ["short_bow", "long_bow", "crossbow"]  # drawn alike until each has art
var palette: Array
var skin: Color
var cloth: Color
var edge: Color
var plate: Color
var female := false
var goblin := false
var knight := false
var armored := false
var armor_rarity := ""


func _part(key: String, parent: String, pivot: Vector3, mesh: ArrayMesh = null) -> void:
	var part := Part.new()
	part.parent = parent
	part.pivot = pivot
	part.mesh = mesh if mesh else finish(pivot)
	parts[key] = part


## Simpler versions of a dense piece. Godot swaps one in only while it differs from the full
## mesh by less than a pixel on screen, so zoomed-out views and the sun's shadow pass draw far
## fewer triangles and close-ups keep every detail. Exports read the full mesh.
static func with_lods(mesh: ArrayMesh) -> ArrayMesh:
	var source := ImporterMesh.new()
	source.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0))
	source.generate_lods(60.0, 25.0, [])
	return source.get_mesh()


## `cache` keeps heads between outfits: a head full of curls is most of a figure's triangles,
## so a new weapon or a stolen sword reuses the sculpted head and its simpler versions.
func build(db: GameData, art: CharacterArt, u: BattleUnit, cache: Dictionary = {}) -> Dictionary:
	id = u.data_id
	job = u.job
	female = u.gender == "female"
	if job == "beast":
		_wolf()
		return parts
	goblin = job == "goblin"
	knight = job == "white_knight"
	for item in u.equipment:
		var record := db.get_record("items", item)
		if record.is_empty():
			continue
		var accent := art.rarity_accent(record.rarity)
		gear[record.slot] = item
		trim[record.slot] = accent if accent.a > 0.0 else GOLD
		if record.slot == "armor":
			armor_rarity = record.rarity
		if record.slot == "weapon" and weapon == "":
			weapon = record.weapon_class
		elif record.slot in ["weapon", "shield"]:
			off_hand = record.weapon_class
	_fit(db, u)
	var bare := CharacterArt.bareheaded_in_battle(id)
	var hat := "" if bare else str(gear.get("head", ""))
	var head_key := "head:%s/%s" % [id, u.gender]
	if not bare:
		head_key += "/%s/%s/%s" % [job, u.team, hat]
	if not cache.has(head_key):
		# Job hats and equipped helms are separate. Lincs always uses his uncovered portrait.
		var sculptor := Head.new() if bare else _head_style()
		sculptor.female = female
		var mesh := sculptor.sculpt(id, skin, Color(palette[1]), Color(palette[2]), hat, trim.get("head", GOLD))
		cache[head_key] = with_lods(mesh)
	var head: ArrayMesh = cache[head_key]
	_torso()
	_part("Head", "Torso", Vector3(0, 115, 1), head)
	for side: int in [-1, 1]:
		var suffix := "R" if side < 0 else "L"
		_leg(side, suffix)
		_arm(side, suffix)
	if weapon != "":
		_weapon()
	if off_hand == "book":
		_off_hand_book()
	elif off_hand == "shield":
		_shield()
	return parts


func _fit(db: GameData, u: BattleUnit) -> void:
	palette = COLORS.get(id, ["d89764", "47242d", "bb652c"])
	skin = Color(palette[0])
	cloth = {"squire": LINEN, "archer": Color("#35745b"), "ranger": Color("#2c5e3c"), "thief": Color("#207682"),
		"wizard": Color("#644689"), "white_mage": Color("#eeedd3"), "chemist": Color("#da9139"),
		"white_knight": SILVER}.get(job, Color("#415e84"))
	if u.team == "enemy":
		cloth = Color("#ac4d2d") if goblin else Color("#913640")
	edge = BELT if u.team == "enemy" else TEAL
	armored = gear.has("armor") and gear.armor not in ["cloth_tunic", "leather_vest"]
	plate = SILVER if knight else STEEL
	if armor_rarity == "epic":
		plate = Color("#988dcc")
	elif armor_rarity == "legendary":
		plate = Color("#ffd172")
	elif str(gear.get("armor", "")).begins_with("bronze"):
		plate = Color("#bc7950")
	if not Party.completed_set(db, job, u.equipment).is_empty():
		plate = Color("#ffe19c")
		edge = Color("#752e29")


func _head_style() -> Head:
	return Head.new()


func _torso() -> void:
	var body := plate if armored else cloth
	if gear.get("armor") == "leather_vest":
		body = LEATHER
	var binding: Color = trim.armor if armored else edge
	# Anchor the hem to the hips so a lunge can twist above the belt.
	_waist(body, binding)
	var neck := Vector3(0, 91, 0)
	oval(neck, Vector3(9, 12, 9), skin)
	if not goblin:
		loft(neck, [[-6, 15, 11], [-3, 13, 12], [0, 11, 10.5], [1, 8, 8]], binding)
	loft(Vector3.ZERO, [[54, 0, 0], [56, 14, 10], [62, 15, 11], [67, 15.5, 12],
		[78, 19, 14, 1], [84, 18, 12], [89, 10, 10], [90, 0, 0]], body, 16)
	if goblin:
		rod(Vector3(-12, 63, 8), Vector3(9, 85, 13), 4.3, BOOT)
	else:
		for s: int in [-1, 1]:
			sweep([Vector3(10*s, 89, 6), Vector3(8*s, 85, 12), Vector3(5*s, 81, 15),
				Vector3(0, 74, 15.5)], [3, 3.4, 3, 1.2], binding, 0.5)
		if armored:
			oval(Vector3(0, 77, 15), Vector3(5.6, 8, 2.4), GOLD, Basis.IDENTITY, 4)
			oval(Vector3(0, 77, 17), Vector3(3.7, 5.6, 2.3), binding, Basis.IDENTITY, 4)
	if armor_rarity in ["epic", "legendary"]:
		for side: int in [-1, 1]:
			for i in 2:
				var p := Vector3(0, 64 + i*5, 14)
				sweep([p, p + Vector3(side*10, 6, -1), p + Vector3(side*17, 15, -5)],
					[1, 2.5, 0], binding if i == 0 else SILVER, 0.53, Vector3.UP)
	if gear.has("amulet"):
		oval(Vector3(0, 76, 18), Vector3(3.4, 5, 2.6), trim.amulet)
	var has_cape := job in ["archer", "ranger", "wizard", "thief", "white_mage"] or knight
	if id == "lincs" or has_cape:
		var mantle := RED if id == "lincs" else (Color("#365087") if knight else cloth.darkened(0.3))
		oval(neck - Vector3.UP*2, Vector3(18, 7, 15), mantle)
		oval(neck + Vector3(1, 0, 2), Vector3(16, 6, 14), mantle.lightened(0.11))
		sweep([Vector3(-14, 89, 7), Vector3(-5, 85, 14), Vector3(3, 83, 16), Vector3(11, 89, 10)],
			[4, 6, 6.4, 2.5], mantle, 0.56, Vector3.UP)
	_part("Torso", "", Vector3(0, 59, 0))
	if has_cape:
		_cape()
	if id == "lincs":
		oval(Vector3(-9, 89, -15), Vector3(7, 6, 6), RED)
		for s: int in [-1, 1]:
			sweep([Vector3(-9, 89, -14), Vector3(-18, 90 + 4*s, -21), Vector3(-25, 89 + 6*s, -29),
				Vector3(-30, 83 + 6*s, -38), Vector3(-42, 85 + 7*s, -47)],
				[4, 5.8, 6, 5, 1], RED.lightened(0.08 * (s + 1)), 0.26, Vector3.UP)
		_part("Mantle", "Torso", Vector3(-9, 89, -14))
	elif has_cape:
		_part("Mantle", "Torso", Vector3(0, 86, -10))


func _cape() -> void:
	var cape := Color("#284483") if knight else cloth.darkened(0.18)
	loft(Vector3.ZERO, [[26, 22, 3, -25], [30, 25, 5, -24], [54, 21, 6, -18],
		[79, 19, 5, -12], [89, 12, 3, -10], [90, 0, 0, -10]], cape)
	rod(Vector3(-22, 29, -28), Vector3(22, 29, -28), 1.3, GOLD)


func _waist(body: Color, binding: Color) -> void:
	# Flared tunic and hem over the trousers, tapering at the waist.
	loft(Vector3.ZERO, [[43, 0, 0], [43, 21, 15], [46, 20.8, 15], [59, 15, 11], [61, 0, 0]], body, 16)
	loft(Vector3.ZERO, [[42, 19, 14], [43, 21.8, 15.6], [46, 21.7, 15.6], [47, 19, 14]], binding, 16)
	if goblin:
		for i in 9:
			var dir := Vector3(sin(TAU*i/9), 0, cos(TAU*i/9))
			sweep([dir * 14 + Vector3.UP * 55, dir * 16 + Vector3.UP * 47, dir * 20 + Vector3.UP * (36 + i%3 * 2)],
				[5, 7, 0], cloth, 0.43, dir.cross(Vector3.UP))
	else:
		for s: int in [-1, 1]:
			rod(Vector3(0, 60, 11.7), Vector3(4*s, 44, 15.4), 1.34, binding)
		oval(Vector3(0, 46, 15.5), Vector3(2.4, 3.8, 1.1), GOLD, Basis.IDENTITY, 4)
	if armor_rarity in ["epic", "legendary"]:
		# Overlapping hip plates, kept on the waist during a stride.
		for s: int in [-1, 1]:
			for i in 2:
				var p := Vector3((14+4*i)*s, 47-8*i, 6)
				var turn := Basis(Vector3.BACK, s*0.36)
				loft(p, [[-10, 0, 0], [-5, 8, 11], [3, 8, 11], [10, 5, 7]], plate, 6, turn)
				loft(p, [[-9, 2, 3], [-6, 8, 11], [-4, 9, 12]], binding, 6, turn)
				oval(p + Vector3(0, 1, 10), Vector3(2.5, 4, 2), binding, turn, 4)
	# Belt, keeper and rivets.
	loft(Vector3.ZERO, [[55, 15, 11], [56, 17.5, 13], [63, 17.5, 13], [64, 15, 11]], BELT, 18)
	loft(Vector3.ZERO, [[56, 17.6, 13.2], [62.4, 17.6, 13.2]], BOOT, 18)
	for s: int in [-1, 1]:
		rod(Vector3(s*5, 55.5, 14), Vector3(s*5, 63.5, 14), 1.25, GOLD)
		rod(Vector3(-5, 59.5 + 3.8*s, 14), Vector3(5, 59.5 + 3.8*s, 14), 1.25, GOLD)
		oval(Vector3(s*10, 59.5, 11), Vector3.ONE * 1.25, GOLD)
	if gear.has("belt"):
		oval(Vector3(-13, 57, 12), Vector3(6, 7, 4.6), LEATHER)
		oval(Vector3(-13, 59, 16), Vector3.ONE * 1.9, trim.belt)
	_part("Waist", "", Vector3(0, 59, 0))


func _leg(s: int, suffix: String) -> void:
	var hip := Vector3(s*8.6, 47, 0)
	var knee := Vector3(s*11, 29, 1)
	var trousers := cloth.darkened(0.45) if job == "fletcher" else NAVY
	sweep([hip + Vector3.UP*3, hip, hip.lerp(knee, 0.6), knee, knee - Vector3.UP*6],
		[1, 7.5, 9.6, 9.2, 2], Color("#49302e") if goblin else trousers)
	if not goblin:
		oval(knee + Vector3(0, 4, 0), Vector3(10.2, 4, 10.2), trousers, Basis(Vector3.BACK, -s * 0.22))
	_part("Thigh" + suffix, "", hip)
	var foot := Vector3(12.5*s, 0, 0)
	if goblin:
		rod(knee, foot, 6.8, skin)
		oval(foot + Vector3(0, 6, 5), Vector3(8.5, 6, 13), skin)
		for i in 3:
			oval(foot + Vector3((i-1)*5, 4, 15), Vector3(2.5, 2.6, 4), LINEN)
	else:
		var metal := gear.has("legs")
		var boot := plate if metal else (LEATHER if gear.has("feet") else BOOT)
		loft(foot, [[0, 0, 0], [0.3, 9.8, 14, 4], [3.5, 10.5, 14.6, 4], [5, 10, 14, 4]], BELT)
		loft(foot, [[3.2, 10.2, 14, 4], [7, 10.6, 14, 4], [10, 10, 13, 4], [13, 8.8, 9, 1],
			[17, 8, 8.5], [24, 10, 10], [29, 9, 9], [32, 0, 0]], boot)
		loft(foot, [[18, 9, 9], [20, 11.5, 11.5], [26, 12, 11], [27, 9.5, 9]],
			trim.legs if metal else BOOT.lightened(0.12))
		if metal:
			oval(knee + Vector3.BACK*7, Vector3(10, 10, 6), plate)
			oval(foot + Vector3(0, 9, 10), Vector3(10.5, 5, 9.6), SILVER)
		elif gear.has("feet"):
			oval(foot + Vector3(7*s, 23, 8), Vector3.ONE*1.7, GOLD)
	_part("Shin" + suffix, "Thigh" + suffix, knee)


## Part of the upper arm so each plate follows its shoulder on an attack.
func _pauldron(shoulder: Vector3, s: int) -> void:
	var enamel: Color = trim.armor
	loft(shoulder, [[-7, 10, 12], [-4, 14, 14], [5, 12, 12], [10, 7, 9], [12, 0, 0]], plate)
	loft(shoulder, [[-6, 14, 14], [-3, 14.5, 14.5]], enamel)
	if armor_rarity not in ["epic", "legendary"]:
		return
	var legendary := armor_rarity == "legendary"
	var rim := Color("#ffedb2") if legendary else SILVER
	var cap := shoulder + Vector3(5*s, 1, 0)
	var turn := Basis(Vector3.BACK, 0.25*s)
	loft(cap, [[-5, 11, 13], [-2, 16, 16], [6, 14, 14], [11, 4, 6], [12, 0, 0]], plate, 8, turn)
	loft(cap, [[-4, 15, 15], [-2, 17, 17], [0, 16, 16]], rim, 8, turn)
	oval(cap + Vector3(2*s, 1, 15), Vector3(6, 8, 2), rim, turn, 4)
	oval(cap + Vector3(2*s, 1, 16), Vector3(4, 6, 2), enamel, turn, 4)
	# Epic crystal spurs give way to three long gilt feathers on Legendary gear.
	for i in (3 if legendary else 2):
		var root := cap + Vector3(8*s, i*4-2, 0)
		var tip := root + Vector3(s*(18+i*3), 5+i*6, -12) * (1.0 if legendary else 0.66)
		var mid := root.lerp(tip, 0.45)
		sweep([root, mid, tip], [4, 6, 0], enamel.lightened(i*0.14), 0.66, Vector3.UP, 5)
		rod(root + Vector3.BACK*3, mid + Vector3.BACK*3.6, 1.35, rim)
		rod(mid + Vector3.BACK*3.6, tip, 0.88, rim)


func _arm(s: int, suffix: String) -> void:
	var shoulder := Vector3(18*s, 81, 0)
	var elbow := ELBOW * Vector3(-s, 1, 1)
	var fist := GRIP * Vector3(-s, 1, 1)
	var metal: bool = gear.has("hands") and gear.hands != "leather_gloves"
	rod(shoulder, elbow - Vector3.UP*3, 6.6, skin)
	if not goblin:
		sweep([shoulder + Vector3.UP*7, shoulder, elbow + Vector3.UP*6,
			elbow + Vector3.UP*2, elbow], [1, 9.5, 9.8, 9, 6], cloth)
		loft(elbow, [[1, 8.8, 8.8], [1.7, 10.4, 10.4], [4.5, 10.2, 10.2]], edge)
		loft(elbow, [[3.5, 10.5, 10.5], [6, 10.7, 10.7], [8.5, 8.8, 8.8]], cloth.darkened(0.1))
		if armored:
			_pauldron(shoulder, s)
		oval(shoulder + Vector3(0, 1, 10), Vector3.ONE*2.5, GOLD)
	_part("Arm" + suffix, "Torso", shoulder)
	var glove := (plate if metal else BOOT) if gear.has("hands") else skin
	rod(elbow + Vector3.UP*3, fist, 6.2, glove)
	if gear.has("hands") or goblin:
		rod(elbow - Vector3.UP*4, elbow + Vector3.UP*1.5, 8, LINEN if goblin else (trim.hands if metal else LEATHER))
		rod(elbow.lerp(fist, 0.42), elbow.lerp(fist, 0.7), 7.2, glove)
	oval(fist, Vector3(6.9, 8, 7.6), glove)
	oval(fist + Vector3(-s*4, 3, 4), Vector3(3.6, 4.5, 4), glove.lightened(0.08))
	if gear.has("ring") and s > 0:
		oval(fist + Vector3(0, 1, 7.1), Vector3.ONE * 2.4, trim.ring)
	_part("Hand" + suffix, "Arm" + suffix, elbow)


func _weapon() -> void:
	var hand := GRIP
	var accent: Color = trim.weapon
	if weapon in BOWS:
		var line := [Vector3(-37, 5, -8), Vector3(-40, 12, -6), Vector3(-35, 24, 7),
			Vector3(-27, 49, 9), Vector3(-36, 74, 7), Vector3(-43, 86, -6), Vector3(-40, 93, -8)]
		sweep(line, [1, 2.1, 2.6, 3.4, 2.6, 2.1, 1], LEATHER)
		rod(line.front(), line.back(), 0.66, LINEN)
		rod(Vector3(-28, 42, 9), Vector3(-28, 56, 9), 3.8, GOLD)
		for tip: int in [0, -1]:
			oval(line[tip], Vector3(2.2, 3.8, 2.2), GOLD)
	elif weapon == "staff":
		rod(Vector3(-21, 3, 7), Vector3(-41, 111, 17), 2.6, BOOT)
		rod(Vector3(-37, 92, 15), Vector3(-40, 103, 16), 3.6, GOLD)
		oval(Vector3(-41, 111, 17), Vector3(6, 10, 6), Color("#7bd9d3"), Basis.IDENTITY, 6)
		for s: int in [-1, 1]:
			sweep([Vector3(-40, 99, 16), Vector3(-41+8*s, 107, 17), Vector3(-42+10*s, 118, 17)],
				[4, 3, 0], GOLD)
	elif weapon == "scepter":
		rod(Vector3(-21, 3, 7), Vector3(-39, 99, 16), 3, BOOT)
		rod(Vector3(-36, 84, 15), Vector3(-39, 93, 16), 4, GOLD)
		hoop(Vector3(-40, 104, 16), 9, 2.3, GOLD)
		oval(Vector3(-40, 104, 16), Vector3(4.5, 7, 4.5), Color("#7bd9d3"), Basis.IDENTITY, 4)
	elif weapon == "wand":
		_wand(hand, Color("#7bd9d3"))
	elif weapon == "pistol":
		_pistol(hand)
	elif weapon == "rifle":
		_rifle(hand)
	elif weapon == "tome":
		_book(hand + Vector3(-4, -5, 9), 1.25, Color("#5a2d6e"), accent)
	elif weapon == "dagger" or knight:
		var axis := Vector3(-0.36, 0.26, 0.9).normalized()
		var hilt := hand + axis * 10
		var end := hilt + axis * (65 if knight else 29)
		rod(hand - axis * 12, hilt, 2.5, BELT)
		rod(hilt - Vector3.UP * 9, hilt + Vector3.UP * 9, 2.5, GOLD)
		sweep([hilt, hilt + axis * 5, hilt.lerp(end, 0.7), end], [4, 6, 4.5, 0],
			STEEL if not goblin else Color("#b5876a"), 0.3, Vector3.UP, 4)
		rod(hilt, hilt.lerp(end, 0.78), 1.6, accent)
	else:
		# The blade rests inside a separate scabbard until the unit attacks.
		var hilt := Vector3(-20, 61, 12)
		var axis := Vector3(0.08, 0.88, 0.47).normalized()
		var pommel := hilt + axis * 21
		var end := hilt - axis * float({"great_sword": 68, "short_sword": 42}.get(weapon, 53))
		rod(hilt + axis, end, 4.5, BELT)
		rod(end, end + axis * 7, 4.6, GOLD)
		_part("Sheath", "Torso", hilt)
		sweep([hilt, hilt - axis*3, hilt.lerp(end, 0.8), end + axis*2],
			[2.6, 3.9, 3.3, 0], STEEL, 0.35, Vector3.RIGHT, 4)
		rod(hilt, hilt.lerp(end, 0.8), 1.6, SILVER)
		rod(hilt, pommel, 2.7, accent.darkened(0.43))
		for i in 4:
			rod(hilt + axis * (3+i*4), hilt + axis * (5+i*4), 3.1, accent)
		var crossbar := Vector3(8, 3, -6)
		rod(hilt - crossbar, hilt + crossbar, 2.8, GOLD)
		oval(pommel, Vector3.ONE*5, GOLD)
		oval(pommel + Vector3(-1.7, 2, 2), Vector3.ONE*3.4, accent)
		_part("Weapon", "Torso", hilt + axis*10)
		return
	_part("Weapon", "HandR", hand)
	parts.Weapon.upright = weapon in BOWS or weapon in ["staff", "scepter", "rifle"]


## A one-handed rod raised in the fist, with a stone at the tip.
func _wand(hand: Vector3, stone: Color) -> void:
	var axis := Vector3(-0.2, 0.93, 0.3).normalized()
	rod(hand - axis * 6, hand + axis * 36, 2, BOOT)
	rod(hand + axis * 6, hand + axis * 10, 2.8, GOLD)
	rod(hand + axis * 31, hand + axis * 34, 2.6, GOLD)
	oval(hand + axis * 39, Vector3(3.6, 5, 3.6), stone, Basis.IDENTITY, 6)


## A one-handed pistol: grip, barrel ahead and a brass muzzle.
func _pistol(hand: Vector3) -> void:
	rod(hand - Vector3.UP * 8, hand + Vector3.UP * 10, 3.9, BOOT)
	var p := hand + Vector3.UP * 9
	rod(p - Vector3.BACK * 7, p + Vector3.BACK * 26, 4.4, NAVY.darkened(0.3))
	rod(p + Vector3.BACK * 19, p + Vector3.BACK * 27, 5.5, GOLD)
	oval(p + Vector3.BACK * 27, Vector3(3.4, 3.4, 1), NAVY.darkened(0.5))
	oval(p + Vector3.BACK * 6, Vector3(6, 6, 7), LEATHER)


## A two-handed rifle stood at the side like a staff, clear of the body: a wooden stock at the
## boots, a long dark barrel with brass bands rising past the shoulder.
func _rifle(hand: Vector3) -> void:
	var axis := Vector3(-0.3, 0.94, 0.16).normalized()
	var butt := hand - axis * 40
	sweep([butt, butt + axis * 14, hand + axis * 2], [6.8, 5.4, 3.8], LEATHER, 0.55, Vector3.BACK)
	rod(butt - axis, butt + axis * 2, 6.2, BELT)
	rod(hand - axis * 2, hand + axis * 38, 4, LEATHER)
	var bore := hand + Vector3.BACK * 3
	rod(bore, bore + axis * 64, 2.6, NAVY.darkened(0.35))
	for at: int in [10, 34]:
		rod(hand + axis * at, hand + axis * (at + 3), 4.6, GOLD)
	rod(bore + axis * 58, bore + axis * 64, 3.4, GOLD)
	rod(hand - axis * 9 + Vector3.BACK * 3.5, hand - axis * 2 + Vector3.BACK * 3.5, 2.2, GOLD)


## A closed book standing on its foot edge, spine toward the hand: covers, pages and brass corners.
func _book(center: Vector3, size: float, cover: Color, accent: Color, turn := Basis(Vector3.UP, 0.35)) -> void:
	var half := Vector3(3.6, 11, 8.5) * size
	box(center, half, cover, turn)
	box(center + turn.z * 0.8 * size, Vector3(half.x * 0.72, half.y - 1.1 * size, half.z - 0.6 * size), LINEN, turn)
	box(center - turn.z * (half.z - 1.2 * size), Vector3(half.x + 0.4, half.y + 0.3, 1.6 * size), cover.darkened(0.25), turn)
	for y: int in [-1, 1]:
		box(center + turn * Vector3(0, y * (half.y - 1.8 * size), half.z - 1.8 * size), Vector3(half.x + 0.5, 2 * size, 2 * size), GOLD, turn)
	oval(center + turn * Vector3(half.x + 0.4, 0, 1 * size), Vector3(0.8, 3, 3) * size, accent if accent.a > 0.0 else GOLD, turn, 6)


## An off-hand book in the left hand, beside a wand.
func _off_hand_book() -> void:
	var grip := Vector3(28, 54, 9)
	_book(grip + Vector3(4, -4, 8), 1.0, Color("#3f2a6b"), trim.get("shield", GOLD), Basis(Vector3.UP, -0.35))
	_part("Shield", "HandL", grip)


func _shield() -> void:
	var grip := Vector3(28, 54, 9)
	var tilt := Basis(Vector3.UP, 0.89)
	for i in 3:
		var r := 20 - i * 2
		var h := 28 - i * 2
		var at := grip + tilt.z * (4 + i * 1.45)
		loft(at, [[-h, 0, 0], [-h+14, r-3, 4], [h-8, r, 5], [h, 0, 0]],
			[BELT, GOLD, SILVER][i], 8, tilt)
	var boss := grip + tilt.z * 13
	for i in 8:
		var p := tilt * Vector3(sin(i*TAU/8) * 13, cos(i*TAU/8) * 16, -1)
		sweep([boss, boss + p * 0.5, boss + p], [3.8, 2.5, 0], trim.shield)
	oval(boss, Vector3.ONE * 6, GOLD)
	_part("Shield", "HandL", grip)


## Ashfang has a low spine, a bushy tail and digitigrade legs.
func _wolf() -> void:
	var fur := Color("#63586a")
	var ash := Color("#beb1a8")
	var coal := Color("#362539")
	oval(Vector3(0, 51, 0), Vector3(24, 23, 47), fur)
	oval(Vector3(0, 59, 25), Vector3(27, 28, 26), coal)
	for s: int in [-1, 1]:
		for i in 3:
			var root := Vector3(14*s, 65+i*6, 26-i*9)
			sweep([root, root + Vector3(s*4, 4, -13), root + Vector3(s*11, 10, -28)],
				[9, 10, 0], coal.lightened(0.08*i))
	_part("Torso", "", Vector3(0, 49, 0))
	sweep([Vector3(0, 54, -30), Vector3(0, 50, -48), Vector3(7, 42, -65), Vector3(14, 52, -82)],
		[7, 11, 12, 0], fur)
	sweep([Vector3(6, 43, -61), Vector3(10, 46, -69), Vector3(16, 55, -85)], [9, 10, 0], ash)
	_part("Tail", "Torso", Vector3(0, 54, -30))
	oval(Vector3(0, 68, 40), Vector3(22, 21, 24), fur)
	oval(Vector3(0, 59, 58), Vector3(13, 12, 17), ash)
	oval(Vector3(0, 62, 72), Vector3(8, 6, 6), coal)
	for s: int in [-1, 1]:
		sweep([Vector3(12*s, 77, 38), Vector3(15*s, 86, 36), Vector3(20*s, 102, 31)], [9, 8, 0], coal, 0.68)
		sweep([Vector3(12*s, 78, 43), Vector3(15*s, 84, 42), Vector3(19*s, 97, 34)], [4, 6, 0], BOOT, 0.34)
		var tilt := Basis(Vector3.BACK, s * 0.37)
		oval(Vector3(11*s, 72, 60), Vector3(6.4, 4.4, 3), coal, tilt)
		oval(Vector3(11*s, 72, 61), Vector3(5, 3.1, 3), GOLD, tilt)
		oval(Vector3(10*s, 72, 64), Vector3(1.6, 2.9, 1.1), coal)
		oval(Vector3(10*s - 1, 73, 65), Vector3.ONE * 0.9, LINEN)
		sweep([Vector3(9*s, 75, 54), Vector3(19*s, 73, 48), Vector3(31*s, 78, 36)], [4, 8, 0], fur)
		sweep([Vector3(9*s, 61, 64), Vector3(9*s, 55, 64), Vector3(8*s, 47, 61)], [1, 3, 0], LINEN)
		sweep([Vector3(8*s, 69, 48), Vector3(17*s, 58, 45), Vector3(26*s, 47, 35)], [5, 9, 0], ash)
	_part("Head", "Torso", Vector3(0, 62, 34))
	for s: int in [-1, 1]:
		var suffix := "R" if s < 0 else "L"
		for front: bool in [true, false]:
			var key := ("Arm" if front else "Thigh") + suffix
			var hip := Vector3(s*14, 52, 26 if front else -28)
			var knee := Vector3(s*16, 28, 22 if front else -19)
			sweep([hip + Vector3.UP*12, hip, knee, knee-Vector3.UP*5], [1, 12, 7, 0], fur)
			_part(key, "", hip)
			var paw := Vector3(s*16, 6, 32 if front else -29)
			sweep([knee + Vector3.UP*4, knee, paw - Vector3.BACK*4, paw], [3, 7, 6, 3], coal)
			oval(paw, Vector3(8, 6, 11), ash)
			for i in range(-1, 2):
				oval(paw + Vector3(4*i, -1, 8), Vector3(2, 2.5, 4), coal)
			_part(("Hand" if front else "Shin") + suffix, key, knee)
