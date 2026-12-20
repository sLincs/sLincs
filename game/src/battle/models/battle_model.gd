extends Node3D
## An articulated miniature with the origin at its feet. Each instance owns its
## joint transforms and borrows immutable meshes from this battle's outfit cache.

const Outfit := preload("res://src/battle/models/outfit.gd")
const EnemyOutfit := preload("res://src/battle/models/enemy_outfit.gd")
const Brutes := preload("res://src/battle/models/brutes.gd")
const Creatures := preload("res://src/battle/models/creatures.gd")
const CreatureMotion := preload("res://src/battle/models/creature_motion.gd")
const ENAMEL := preload("res://src/battle/models/enamel.gdshader")

var height := 1.62
var walking := false
var down := false
var strike := 0.0
var _beast := false
var _design := ""
var _rig := Node3D.new()
var _joints: Dictionary[String, MeshInstance3D] = {}
var _outfit := ""
var _holstered := Vector3.ZERO
var _upright_weapon := false
var _time := 0.0
var _stride := 0.0
static var _material: ShaderMaterial  # one for every figure, so matching joints draw together


func _init() -> void:
	_rig.name = "Rig"
	add_child(_rig)
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = ENAMEL


## Stable unit IDs for the preview and glTF exporter. No encounter data required.
static func chapter_one_enemies() -> Array:
	return EnemyOutfit.LOOKS.keys() + Brutes.HEIGHT.keys() + Creatures.HEIGHT.keys()


## Species define their own rigs. For shared jobs keep each named character's
## outfit, including the original brigand and hedge mage.
static func _enemy_design(unit: BattleUnit) -> String:
	if unit.job in Creatures.HEIGHT or unit.job in Brutes.HEIGHT or unit.job in EnemyOutfit.LOOKS:
		return unit.job
	return unit.data_id if unit.data_id in EnemyOutfit.LOOKS else ""


## The articulated parts for a unit's job, team and gear, built once per battle in `cache`.
static func outfit(db: GameData, art: CharacterArt, unit: BattleUnit, cache: Dictionary) -> Dictionary:
	var key := _outfit_key(unit)
	if not cache.has(key):
		var design := _enemy_design(unit)
		if design in Creatures.HEIGHT:
			cache[key] = Creatures.new().sculpt(design)
		elif design in Brutes.HEIGHT:
			cache[key] = Brutes.new().sculpt(design)
		else:
			var builder := EnemyOutfit.new() if design in EnemyOutfit.LOOKS else Outfit.new()
			cache[key] = builder.build(db, art, unit, cache)
	return cache[key]


static func _outfit_key(unit: BattleUnit) -> String:
	return "%s/%s/%s/%s" % [unit.data_id, unit.job, unit.team, ",".join(unit.equipment)]


func dress(db: GameData, art: CharacterArt, unit: BattleUnit, cache: Dictionary) -> void:
	down = unit.is_down()
	var key := _outfit_key(unit)
	if key != _outfit:
		_outfit = key
		_design = _enemy_design(unit)
		_beast = unit.job in ["beast", "wolf"]
		_assemble(outfit(db, art, unit, cache))
		var size := art.scale_of(unit.data_id)
		if unit.job == "goblin":
			size = 0.74
		elif _beast:
			size = 0.84
		elif _design == "enemy_squire":
			size = 0.9
		var crown := 106 if _beast else (176 if unit.data_id == "imani" else 161)
		if _design in Creatures.HEIGHT:
			crown = Creatures.HEIGHT[_design]
		elif _design in Brutes.HEIGHT:
			crown = Brutes.HEIGHT[_design]
		elif _design in EnemyOutfit.LOOKS:
			crown = EnemyOutfit.LOOKS[_design][5]
		height = crown * size * 0.01
		var width := 1.11 if unit.data_id in ["pip", "odran", "enemy_brawler"] else 1.0
		_rig.scale = Vector3(width, 1, 1) * size * 0.01
		_time = float(hash(unit.id) % 100) * 0.17
	pose(0.0)


func _assemble(parts: Dictionary) -> void:
	for child in _rig.get_children():
		child.free()
	_joints.clear()
	for key: String in parts:
		var joint := MeshInstance3D.new()
		joint.name = key
		joint.mesh = parts[key].mesh
		joint.material_override = _material
		_joints[key] = joint
		var parent: String = parts[key].parent
		if parent.is_empty():
			_rig.add_child(joint)
			joint.position = parts[key].pivot
		else:
			_joints[parent].add_child(joint)
			joint.position = parts[key].pivot - parts[parent].pivot
	_upright_weapon = parts.has("Weapon") and parts.Weapon.upright
	if _joints.has("Sheath"):
		_holstered = _joints.Weapon.position


func _process(delta: float) -> void:
	if not down and is_visible_in_tree() and not _joints.is_empty():
		pose(delta)


func pose(delta: float) -> void:
	_time += delta
	if down:
		_wilt()
		return
	_rig.rotation = Vector3.ZERO
	_rig.position = Vector3.ZERO
	_stride = _stride + delta * TAU / 0.32 if walking else 0.0
	var step := sin(_stride)
	var breath := sin(_time * 2.8)
	if _beast:
		_prowl(step, breath)
		return
	if _design in Creatures.HEIGHT:
		CreatureMotion.pose(_design, _joints, _time, _stride, walking, strike)
		return
	var torso := _joints.Torso
	torso.position.y = 59.0 + 0.74 * breath + 0.95 * step * step
	torso.rotation = Vector3(0.12 * absf(step) + 0.27 * strike, 0.14 * step + 0.34 * strike, 0)
	var gaze := -0.29 + 0.022 * breath - 0.08 * strike
	_joints.Head.rotation = Vector3(gaze, 0, 0)
	if _design == "zombie":
		_joints.Head.rotation.z = 0.26 + 0.12 * breath
	if _design == "demon":
		_joints.Tail.rotation.y = 0.16 * breath - 0.25 * step
	if _joints.has("Mantle"):
		_joints.Mantle.rotation.x = -0.13 + 0.08 * sin(_time * 3.6) + absf(step) * 0.25
	for side: int in [-1, 1]:
		var suffix := "L" if side == 1 else "R"
		var swing := side * (step if walking else 0.21)
		var bend := maxf(0, -cos(_stride) * side) if walking else 0.0
		var spread := side * 0.06
		_joints["Thigh" + suffix].rotation = Vector3(0.59 * swing - 0.26 * bend, 0, spread)
		_joints["Shin" + suffix].rotation = Vector3(0.66 * bend, 0, -spread)
		if not walking:
			# Stagger the stance, keeping both soles flat.
			_joints["Shin" + suffix].rotation.x = -0.59 * swing
		var reach := strike * (1.06 if side == -1 else 0.42)
		_joints["Arm" + suffix].rotation = Vector3(-0.53 * swing - reach, 0, side * (0.055 + 0.024 * breath))
		_joints["Hand" + suffix].rotation.x = -0.32 - 0.22 * absf(step) - reach * 0.28
		if _design == "enemy_brawler":
			_joints["Hand" + suffix].rotation.x = -1.4 + 0.73 * reach + 0.08 * breath
		elif _design == "zombie":
			_joints["Arm" + suffix].rotation.x = -1.13 + side * 0.25 - 0.14 * swing - 0.4 * reach

	if _joints.has("Sheath"):
		_draw_sword()
	elif _upright_weapon:
		_joints.Weapon.rotation.x = 0.56 + 1.1 * strike + 0.3 * absf(step) - 0.53 * step
	elif _joints.has("Weapon"):
		# Keep a held blade pointing ahead as its wrist comes up.
		_joints.Weapon.rotation.x = 1.3 * strike


func _draw_sword() -> void:
	var weapon := _joints.Weapon
	if strike <= 0.0:
		weapon.position = _holstered
		weapon.rotation = Vector3.ZERO
		return
	var wrist := _joints.ArmR.transform * _joints.HandR.transform
	weapon.position = wrist * (Outfit.GRIP - Outfit.ELBOW)
	weapon.rotation = Vector3(-3.65 + 1.34 * strike, -0.74 + 0.49 * strike, 0)


## Each forepaw moves with the opposite hind paw. On a bite both paws
## plant ahead of the shoulders and the head drives forward with the spine.
func _prowl(step: float, breath: float) -> void:
	_joints.Torso.position.y = 49.0 + breath + 2.0 * step * step
	_joints.Torso.rotation.x = 0.14 * strike + 0.04 * step
	_joints.Head.rotation.x = -0.16 + 0.04 * breath - 0.15 * strike
	_joints.Tail.rotation.y = sin(_time * 3.8) * 0.23 + 0.17 * step
	for side: int in [-1, 1]:
		var suffix := "L" if side == 1 else "R"
		var swing := side * step
		var bend := side * cos(_stride) if walking else 0.0
		_joints["Thigh" + suffix].rotation.x = 0.56 * swing + 0.14 * strike
		_joints["Shin" + suffix].rotation.x = 0.5 * minf(0.0, bend)
		_joints["Arm" + suffix].rotation.x = -0.56 * swing - 0.26 * strike
		_joints["Hand" + suffix].rotation.x = 0.46 * maxf(0.0, bend)


func _wilt() -> void:
	if _joints.has("Sheath"):
		_joints.Weapon.position = _holstered
	for joint: MeshInstance3D in _joints.values():
		joint.rotation = Vector3.ZERO
	if _design in Creatures.HEIGHT and not _beast:
		if _design == "rock_crab":
			_rig.rotation = Vector3(PI, 0, 0)
			_rig.position = Vector3.UP*0.79
		else:
			_rig.rotation = Vector3(0, 0, PI*0.5)
			_rig.position = Vector3(height*0.5, 0.28, 0)
			if _joints.has("FinL"):
				_joints.FinL.rotation.y = 1.4
				_joints.FinR.rotation.y = -1.4
			if _joints.has("WingL"):
				for s: int in [-1, 1]:
					var side := "L" if s > 0 else "R"
					_joints["Wing"+side].rotation.y = 1.3*s
					_joints["Tip"+side].rotation.z = -s
		return
	if _beast:
		_rig.rotation = Vector3(0, 0, PI * 0.5)
		_rig.position = Vector3(height * 0.42, height * 0.24, 0)
		return
	_rig.rotation = Vector3(-PI * 0.5, 0, 0)
	_rig.position = Vector3(0, height * 0.18, height * 0.46)
	if _design == "enemy_knight" and _joints.has("Weapon"):
		_joints.Weapon.rotation.x = PI * 0.5
	_joints.Head.rotation.y = -0.45
	_joints.ArmR.rotation.z = -0.8
	_joints.ArmL.rotation.z = 0.55
	_joints.ThighR.rotation.x = -0.45
	_joints.ShinR.rotation.x = 0.7
