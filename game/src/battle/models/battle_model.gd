extends Node3D
## An articulated miniature with the origin at its feet. Each instance owns its
## joint transforms and borrows immutable meshes from this battle's outfit cache.

const Outfit := preload("res://src/battle/models/outfit.gd")
const CreatureMotion := preload("res://src/battle/models/creature_motion.gd")
const ENAMEL := preload("res://src/battle/models/enamel.gdshader")

var preview_gear := false  # Units and Equip also show Lincs’s equipped helmet.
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
var _grip := Vector3.ZERO
var _torso_y := 0.0
var _upright_weapon := false
var _time := 0.0
var _stride := 0.0
var _reach := 1.0  # how far the arms swing; robes and fists swing less
var _step := 1.0  # leg swing; long skirts take shorter steps
var _follow := 0.85  # how much of each thigh's swing its skirt half follows
static var _material: ShaderMaterial  # one for every figure, so matching joints draw together


func _init() -> void:
	_rig.name = "Rig"
	add_child(_rig)
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = ENAMEL


## Stable unit IDs for the preview and glTF exporter. No encounter data required.
static func uniform_ids() -> Array:
	var ids := []
	for job: String in Outfit.SHARED:
		ids.append("enemy_" + job)
	return ids


static func chapter_one_enemies() -> Array:
	return uniform_ids() + ["elf", "vampire", "zombie", "wolf"] + Outfit.BRUTES + Outfit.CREATURES


## The articulated parts for a unit's job, team and gear, built once per battle in `cache`.
static func outfit(db: GameData, art: CharacterArt, unit: BattleUnit, cache: Dictionary, preview := false) -> Dictionary:
	var key := outfit_key(unit) + ("/preview" if preview else "")
	if not cache.has(key):
		cache[key] = Outfit.new().build(db, art, unit, cache, preview)
	return cache[key]


static func outfit_key(unit: BattleUnit) -> String:
	return "%s/%s/%s/%s/%s" % [unit.data_id, unit.job, unit.team, unit.gender, ",".join(unit.equipment)]


func dress(db: GameData, art: CharacterArt, unit: BattleUnit, cache: Dictionary) -> void:
	down = unit.is_down()
	var key := outfit_key(unit)
	if key != _outfit:
		_outfit = key
		_design = unit.job
		_beast = unit.job in ["beast", "wolf"]
		_assemble(outfit(db, art, unit, cache, preview_gear))
		var size := art.scale_of(unit.data_id)
		if _design == "goblin":
			size = 0.76
		elif _beast:
			size = 0.9
		elif unit.data_id == "enemy_squire":
			size = 0.93
		# Bodies carry their own sex and build; only two of the cast are stockier.
		var width := 1.07 if unit.data_id in ["pip", "odran"] else 1.0
		_rig.scale = Vector3(width, 1, width) * size * 0.0088
		height *= _rig.scale.y
		_time = float(hash(unit.id) % 100) * 0.17
	pose(0.0)


func _assemble(parts: Dictionary) -> void:
	for child in _rig.get_children():
		child.free()
	_joints.clear()
	var meta: Dictionary = parts.Torso.kit if parts.has("Torso") else {}
	_reach = float(meta.get("reach", 0.52 if _design in Outfit.ROBES or _design in ["brawler", "monk", "vampire", "zombie"] else 1.0))
	_step = float(meta.get("step", 1.0))
	_follow = float(meta.get("follow", 0.85))
	_torso_y = parts.Torso.pivot.y
	height = 0.0
	for key: String in parts:
		var joint := MeshInstance3D.new()
		joint.name = key
		joint.mesh = parts[key].mesh
		if key in ["Head", "Torso", "Crown"]:
			height = maxf(height, parts[key].pivot.y + joint.mesh.get_aabb().end.y)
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
		_grip = parts.Weapon.grip
		_joints.Sheath.rotation = Vector3(1.08, -0.32, -0.52)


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
	if _design in Outfit.CREATURES:
		CreatureMotion.pose(_design, _joints, _time, _stride, walking, strike, _torso_y)
		return
	var torso := _joints.Torso
	torso.position.y = _torso_y + 0.74 * breath + 0.95 * step * step
	torso.rotation = Vector3(0.12 * absf(step) + 0.27 * strike, 0.14 * step + 0.34 * strike, 0)
	var gaze := -0.14 + 0.022 * breath - 0.08 * strike
	_joints.Head.rotation = Vector3(gaze, 0, 0)
	if _design == "zombie":
		_joints.Head.rotation.z = 0.26 + 0.12 * breath
	if _design == "demon":
		_joints.WingL.rotation.y = 0.1 * breath
		_joints.WingR.rotation.y = -0.1 * breath
		_joints.Tail.rotation.y = 0.16 * breath - 0.25 * step
	if _joints.has("Mantle"):
		_joints.Mantle.rotation.x = -0.01 + 0.035 * sin(_time * 3.6) + absf(step) * 0.25
	var lead := 0.0  # the most forward thigh (negative) and the most trailing one
	var trail := 0.0
	for side: int in [-1, 1]:
		var suffix := "L" if side == 1 else "R"
		var swing := side * step
		var bend := maxf(0, -cos(_stride) * side) if walking else 0.0
		var thigh := (0.51 * swing - 0.26 * bend) * _step
		lead = minf(lead, thigh)
		trail = maxf(trail, thigh)
		_joints["Thigh" + suffix].rotation = Vector3(thigh, 0, 0)
		_joints["Shin" + suffix].rotation = Vector3(0.66 * bend * _step, 0, 0)
		if _joints.has("Skirt" + suffix):
			_joints["Skirt" + suffix].rotation = Vector3(thigh * _follow, 0, 0)
		var reach := strike * (0.94 if side == -1 else 0.36) * _reach
		_joints["Arm" + suffix].rotation = Vector3(-0.4 * swing - reach, 0, side * 0.022 * breath)
		_joints["Hand" + suffix].rotation.x = -0.16 * absf(step) + 0.19 * reach
	# Tabards, aprons and loincloths swing out of the way of the leading and trailing leg.
	if _joints.has("Front"):
		_joints.Front.rotation.x = lead
	if _joints.has("Back"):
		_joints.Back.rotation.x = trail
	if _joints.has("Sheath"):
		_draw_sword()
	elif _upright_weapon:
		_joints.Weapon.rotation.x = 0.82 * strike + 0.16 * absf(step) - 0.4 * step
	elif _joints.has("Weapon"):
		_joints.Weapon.rotation.x = -0.67 * strike


func _draw_sword() -> void:
	var weapon := _joints.Weapon
	if strike <= 0.0:
		weapon.position = _holstered
		weapon.rotation = _joints.Sheath.rotation
		return
	var wrist := _joints.ArmR.transform * _joints.HandR.transform
	weapon.position = wrist * _grip
	weapon.rotation = Vector3(-2.62 + 1.32 * strike, -0.45 + 0.48 * strike, -0.52)


## Each forepaw moves with the opposite hind paw. On a bite both paws
## plant ahead of the shoulders and the head drives forward with the spine.
func _prowl(step: float, breath: float) -> void:
	_joints.Torso.position.y = _torso_y + breath + 2.0 * step * step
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
	if _joints.has("Sheath"):
		_joints.Sheath.rotation = Vector3(1.08, -0.32, -0.52)
		_joints.Weapon.rotation = _joints.Sheath.rotation
	if _design in Outfit.CREATURES:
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
	if _design == "knight" and _joints.has("Weapon"):
		_joints.Weapon.rotation.x = PI * 0.5
	_joints.Head.rotation.y = -0.45
	_joints.ArmR.rotation.z = -0.8
	_joints.ArmL.rotation.z = 0.55
	_joints.ThighR.rotation.x = -0.45
	_joints.ShinR.rotation.x = 0.7
