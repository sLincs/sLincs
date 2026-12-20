extends "res://src/battle/models/outfit.gd"
## Two-legged creatures. Keep the hips, shoulders and wrists of the walking
## rig, with a separate anatomy and silhouette for each species.

const HEIGHT := {"skeletal_remains": 146, "demon": 176, "swamp_monster": 154, "rock_monster": 158}
const INK := Color("#211830")
const BONE := Color("#ffe3aa")
const MARROW := Color("#b88759")
const CINDER := Color("#be3042")
const EMBER := Color("#ff782b")
const BRIMSTONE := Color("#47233c")
const BARK := Color("#684128")
const MOSS := Color("#578334")
const LIME := Color("#bad836")
const STONE := Color("#565075")
const SLATE := Color("#343151")
const MICA := Color("#89829c")
const OPAL := Color("#4ce6ce")


func sculpt(kind: String) -> Dictionary:
	match kind:
		"skeletal_remains": _bones()
		"demon": _demon()
		"swamp_monster": _swamp()
		"rock_monster": _golem()
	return parts


func _bone(a: Vector3, b: Vector3, r: float) -> void:
	sweep([a, a.lerp(b, 0.12), a.lerp(b, 0.5), a.lerp(b, 0.88), b],
		[r, r*1.33, r*0.83, r*1.33, r], BONE)
	for end: Vector3 in [a, b]:
		for s: int in [-1, 1]:
			oval(end+Vector3(s*r*0.56, 0, 0), Vector3.ONE*r*0.91, BONE, Basis.IDENTITY, 7)


func _bones() -> void:
	for i in 8:
		oval(Vector3(0, 53+i*6, -6), Vector3(5, 4, 6), MARROW.lerp(BONE, 0.62))
	rod(Vector3(0, 65, 12), Vector3(0, 85, 13), 3.3, BONE)
	for s: int in [-1, 1]:
		oval(Vector3(s*7, 50, -1), Vector3(10, 8, 7), BONE, Basis(Vector3.BACK, s*0.36))
		oval(Vector3(s*9, 51, 5), Vector3(5, 4, 2), MARROW)
		_bone(Vector3(0, 85, 5), Vector3(s*19, 82, 1), 3)
		for i in 4:
			var y := 64+i*6
			sweep([Vector3(0, y, -8), Vector3(s*12, y, -7), Vector3(s*(14+i), y-1, 2),
				Vector3(s*10, y-3, 11), Vector3(0, y-1, 13)], [2, 3, 2, 2.5, 1.5], BONE)
	oval(Vector3(0, 88, 0), Vector3(21, 7, 16), RED)
	_part("Torso", "", Vector3(0, 59, 0))
	for i in 3:
		sweep([Vector3(9, 87, -10), Vector3(15+i*3, 83, -16), Vector3(24+i*3, 70+i*4, -24),
			Vector3(17+i*9, 56+i*5, -39)], [5, 6, 6, 0], RED.darkened(i*0.14))
	_part("Mantle", "Torso", Vector3(9, 87, -10))
	var skull := Vector3(0, 116, 2)
	loft(skull, [[-20, 12, 14, 5], [-14, 20, 20, 3], [-6, 27, 23], [9, 28, 24],
		[21, 21, 19], [27, 11, 10], [28, 0, 0]], BONE, 20)
	oval(skull+Vector3(0, -19, 7), Vector3(17, 8, 16), MARROW)
	oval(skull+Vector3(0, -20, 13), Vector3(15, 5, 11), INK)
	oval(skull+Vector3(0, -25, 14), Vector3(14, 4, 10), BONE)
	loft(skull+Vector3(0, -13, 24), [[-2, 4, 2], [3, 1, 1]], INK, 6)
	for s: int in [-1, 1]:
		var p := skull+Vector3(12*s, -2, 20)
		var turn := Basis(Vector3.UP, 0.44*s) * Basis(Vector3.BACK, s*0.3)
		oval(p, Vector3(12, 11, 4), MARROW, turn)
		oval(p+turn.z, Vector3(11, 9, 4), INK, turn)
		oval(p+turn.z*4, Vector3(3.5, 5, 2), OPAL, turn)
		oval(p+turn.z*5, Vector3.ONE*1.7, Color.WHITE)
		oval(skull+Vector3(19*s, -11, 17), Vector3(8, 5, 5), BONE, turn)
		for i in 3:
			crag(skull+Vector3(s*(2.3+i*5), -17, 23-i*1.3), Vector3(2.3, 4+i%2, 3), BONE)
	# A fracture through the brow and a single brass staple.
	sweep([skull+Vector3(-9, 6, 23), skull+Vector3(-5, 13, 24), skull+Vector3(-11, 16, 21),
		skull+Vector3(-4, 24, 15)], [0, 1.6, 1.2, 0], INK)
	rod(skull+Vector3(-13, 17, 22), skull+Vector3(-6, 19, 22), 1.3, GOLD)
	_part("Head", "Torso", skull)
	for s: int in [-1, 1]:
		var suffix := "L" if s > 0 else "R"
		var hip := Vector3(10*s, 47, 0)
		var knee := Vector3(12*s, 26, 1)
		var heel := Vector3(13*s, 5, 0)
		_bone(hip, knee, 4)
		_part("Thigh"+suffix, "", hip)
		_bone(knee, heel, 3.5)
		rod(knee+Vector3(s*4, 0, 0), heel+Vector3(s*3, 0, 0), 1.6, MARROW)
		oval(knee+Vector3.BACK*4, Vector3.ONE*4.4, BONE)
		oval(heel, Vector3(7, 5, 9), MARROW)
		for i in range(-1, 2):
			_bone(heel+Vector3(i*4, -1, 1), heel+Vector3(i*5, -2, 14-abs(i)*3), 2.6)
		_part("Shin"+suffix, "Thigh"+suffix, knee)
		var shoulder := Vector3(19*s, 82, 1)
		var elbow := ELBOW*Vector3(-s, 1, 1)
		var hand := GRIP*Vector3(-s, 1, 1)
		_bone(shoulder, elbow, 3.6)
		_part("Arm"+suffix, "Torso", shoulder)
		for j: int in [-1, 1]:
			_bone(elbow+Vector3(3*j, 0, 0), hand+Vector3(2*j, 0, 0), 2.3)
		crag(hand, Vector3(6, 6, 5), MARROW)
		for i in range(-1, 2):
			var a := hand+Vector3(0, 1, i*4)
			sweep([a, a+Vector3(2*s, -5, 0), a+Vector3(-2*s, -10, 0), a+Vector3(-6*s, -9, -1)],
				[2, 2, 1.7, 0], BONE)
		_part("Hand"+suffix, "Arm"+suffix, elbow)


func _demon() -> void:
	loft(Vector3.ZERO, [[44, 0, 0], [48, 18, 12], [62, 17, 13], [78, 29, 18],
		[87, 22, 16], [94, 11, 10], [100, 0, 0]], CINDER, 14)
	for s: int in [-1, 1]:
		for i in 3:
			var p := Vector3(0, 61+i*7, 16+i)
			sweep([p, p+Vector3(12*s, 4, -1), p+Vector3((19+i*3)*s, 8, -8)],
				[1, 4, 0], BRIMSTONE, 0.55, Vector3.UP)
		# Hooked half-wings with charred spars.
		var root := Vector3(s*13, 80, -11)
		var peak := Vector3(s*43, 106, -30)
		sweep([root, Vector3(s*33, 75, -21), peak], [10, 18, 1], RED, 0.49)
		for i in 3:
			var tip := Vector3(s*(62-i*14), 66-8*i, -32-i*4)
			sweep([peak, peak.lerp(tip, 0.5), tip], [1, 12, 0], CINDER.darkened(i*0.15), 0.37)
			rod(peak, tip+Vector3.BACK*3, 2.3, BRIMSTONE)
		sweep([root, peak, peak+Vector3(s*7, 7, -1)], [6, 6, 0], BRIMSTONE)
		sweep([Vector3(8*s, 56, 10), Vector3(15*s, 42, 10), Vector3(22*s, 31, 3)],
			[7, 10, 0], BRIMSTONE)
	oval(Vector3(0, 80, 18), Vector3(6, 11, 4), EMBER, Basis.IDENTITY, 4)
	_part("Torso", "", Vector3(0, 59, 0))
	sweep([Vector3(0, 52, -10), Vector3(12, 35, -27), Vector3(30, 25, -35),
		Vector3(45, 29, -38), Vector3(53, 51, -36)], [6, 5, 4, 3, 2], CINDER)
	oval(Vector3(53, 49, -36), Vector3(9, 14, 5), BRIMSTONE, Basis(Vector3.BACK, -0.26), 4)
	_part("Tail", "Torso", Vector3(0, 52, -10))
	var head := Vector3(0, 114, 4)
	oval(head, Vector3(29, 27, 26), CINDER, Basis.IDENTITY, 18)
	for s: int in [-1, 1]:
		var p := head+Vector3(s*13, 0, 22)
		eye(p, 9, Color("#ffcf36"), Basis(Vector3.UP, s*0.4)*Basis(Vector3.BACK, s*0.39), 0.54)
		sweep([head+Vector3(0, 2, 26), p+Vector3(3*s, 8, 4), p+Vector3(s*15, 17, -5)],
			[1, 5, 0], BRIMSTONE, 0.7, Vector3.UP)
		sweep([head+Vector3(s*17, 2, -2), head+Vector3(s*31, 6, -3), head+Vector3(s*45, 10, -11)],
			[9, 8, 0], CINDER, 0.58, Vector3.UP)
		var horn := head+Vector3(s*18, 14, 0)
		sweep([horn, horn+Vector3(s*13, 5, -4), horn+Vector3(s*22, 16, -5),
			horn+Vector3(s*24, 29, -2), horn+Vector3(s*18, 41, 6), horn+Vector3(s*10, 45, 14)],
			[10, 13, 10, 8, 5, 0], BRIMSTONE)
		for i in 3:
			var center := horn+Vector3(s*[18, 23, 24][i], 11+i*8, -4+i)
			var axis := Vector3(s*[0.75, 0.21, -0.08][i], 1, i*0.2).normalized()
			hoop(center, 11-i*1.5, 1.7, GOLD if i == 0 else EMBER, Basis(Quaternion(Vector3.BACK, axis)), 14)
		sweep([head+Vector3(11*s, -19, 17), head+Vector3(15*s, -15, 21),
			head+Vector3(19*s, -7, 22)], [3, 4, 0], BONE)
	for i in range(-2, 3):
		var p := head+Vector3(i*7, 17, 11)
		sweep([p, p+Vector3(0, 12, 0), p+Vector3(i*2, 28-abs(i)*6, -14)], [6, 7, 0], EMBER if i%2 else BRIMSTONE)
	oval(head+Vector3(0, 15, 22), Vector3(5, 11, 4), GOLD, Basis.IDENTITY, 4)
	_part("Head", "Torso", head)
	for s: int in [-1, 1]:
		var suffix := "L" if s > 0 else "R"
		var hip := Vector3(s*11, 47, 0)
		var knee := Vector3(s*14, 27, 4)
		rod(hip+Vector3.UP*6, knee-Vector3.UP*6, 11, CINDER)
		_part("Thigh"+suffix, "", hip)
		sweep([knee+Vector3.UP*7, knee, Vector3(15*s, 15, -7), Vector3(15*s, 6, 2)],
			[2, 10, 8, 8], BRIMSTONE)
		for i: int in [-1, 1]:
			crag(Vector3(s*15+i*5, 6, 8), Vector3(6, 6, 12), INK)
		_part("Shin"+suffix, "Thigh"+suffix, knee)
		_claws(s, suffix, CINDER, BRIMSTONE, BONE)


func _claws(s: int, suffix: String, flesh: Color, scales: Color, nails: Color) -> void:
	var shoulder := Vector3(s*25, 81, 0)
	var elbow := Vector3(s*33, 61, 2)
	var hand := Vector3(s*34, 38, 12)
	rod(shoulder, elbow, 10, flesh)
	oval(shoulder, Vector3(14, 13, 14), scales)
	for i in 3:
		var a := shoulder+Vector3(s*i*4, 5, i*7-7)
		sweep([a, a+Vector3(s*5, 5, 0), a+Vector3(s*11, 14-i*2, -3)], [5, 6, 0], scales.lightened(i*0.1))
	_part("Arm"+suffix, "Torso", shoulder)
	sweep([elbow+Vector3.UP*6, elbow, elbow.lerp(hand, 0.5), hand], [2, 11, 13, 7], flesh)
	rod(elbow.lerp(hand, 0.36), elbow.lerp(hand, 0.62), 14, scales)
	oval(hand, Vector3(11, 10, 10), flesh)
	for i in range(-1, 2):
		var p := hand+Vector3(i*6, 1, 3)
		sweep([p, p+Vector3(0, -8, 5), p+Vector3(-s*3, -15, 9)], [4, 5, 2], scales)
		sweep([p+Vector3(-s*2, -11, 6), p+Vector3(-s*3, -14, 9), p+Vector3(-s*5, -17, 15)], [2, 3.5, 0], nails)
	_part("Hand"+suffix, "Arm"+suffix, elbow)


func _swamp() -> void:
	oval(Vector3(0, 62, -3), Vector3(32, 37, 25), BARK)
	for i in 13:
		var a := TAU*i/13
		var v := Vector3(sin(a), 0, cos(a))
		var p := Vector3.UP*82+v*16
		sweep([p, Vector3.UP*67+v*26, Vector3.UP*44+v*24, Vector3.UP*(27+i%3*5)+v*29],
			[5, 10, 7, 0], BARK.lightened(0.08*(i%3)), 0.7, v.cross(Vector3.UP))
		sweep([p, p+v*13, p+v*17+Vector3.DOWN*(20+i%4*6)], [4, 11, 0], MOSS.lightened(i%4*0.06), 0.57, v.cross(Vector3.UP))
	for i in 3:
		var p := Vector3(-18+i*4, 78+i*3, -20)
		rod(p, p+Vector3(-18, 33+i*3, -4), 1.7, LIME)
		rod(p+Vector3(-17, 32+i*3, -4), p+Vector3(-23, 47+i*3, -6), 4, Color("#b05c27"))
	_part("Torso", "", Vector3(0, 59, 0))
	var head := Vector3(0, 106, 10)
	oval(head, Vector3(32, 24, 27), MOSS, Basis.IDENTITY, 16)
	oval(head+Vector3(0, -9, 15), Vector3(29, 15, 17), Color("#98b443"))
	for i in range(-3, 4):
		var p := head+Vector3(i*7, -10, 26-abs(i)*2)
		sweep([p, p+Vector3(0, -8, 4), p+Vector3(i, -15, 2), p+Vector3(4, -33+abs(i)*5, -1)],
			[3, 6, 5, 0], MOSS.darkened(abs(i)*0.09))
	for s: int in [-1, 1]:
		var p := head+Vector3(s*16, 10, 18)
		oval(p, Vector3(15, 15, 13), Color("#3e7035"))
		eye(p+Vector3(0, 1, 9), 10, GOLD, Basis(Vector3.UP, s*0.32)*Basis(Vector3.BACK, s*0.29), 0.74)
		for i in 3:
			oval(head+Vector3(s*(8+i*5), -2+i%2*2, 32-i*2), Vector3.ONE*(2.6-i*0.4), LIME)
			var a := head+Vector3(s*25, i*4, 2)
			sweep([a, a+Vector3(s*10, 5, -2), a+Vector3(s*(19-i*5), 16+i*4, -8)],
				[3, 7, 0], MOSS.lerp(LIME, 0.21*i), 0.56, Vector3.UP)
	# A lily pad worn at a slant, with two rings of petals.
	var flower := head+Vector3(10, 26, -6)
	oval(flower, Vector3(26, 4, 23), Color("#308255"), Basis(Vector3.BACK, -0.26), 14)
	for i in 12:
		var v := Vector3(sin(TAU*i/12), 0, cos(TAU*i/12))
		sweep([flower, flower+v*8+Vector3.UP*6, flower+v*(15-i%2*5)+Vector3.UP*(10+i%2*9)],
			[3, 6, 0], Color("#ff739a") if i%2 else Color("#ffd4ba"), 0.62, v.cross(Vector3.UP))
	oval(flower+Vector3.UP*10, Vector3.ONE*6, GOLD)
	_part("Head", "Torso", head)
	for s: int in [-1, 1]:
		var suffix := "L" if s > 0 else "R"
		var hip := Vector3(s*12, 47, 0)
		var knee := Vector3(s*15, 24, 0)
		rod(hip, knee, 12, BARK)
		_part("Thigh"+suffix, "", hip)
		rod(knee+Vector3.UP*8, knee-Vector3.UP*20, 12, MOSS)
		for i in 6:
			var v := Vector3(sin(TAU*i/6), 0, cos(TAU*i/6))
			sweep([knee+v*7, knee+v*9-Vector3.UP*16, knee+v*14-Vector3.UP*20, knee+v*21-Vector3.UP*23],
				[5, 7, 5, 0], BARK.lightened(0.06*(i%3)))
		_part("Shin"+suffix, "Thigh"+suffix, knee)
		_claws(s, suffix, BARK, MOSS, LIME)


func _crystal(p: Vector3, r: float, tilt: float) -> void:
	var turn := Basis(Vector3.BACK, tilt)
	loft(p, [[0, r, r], [r*1.9, r, r], [r*2.9, 0, 0]], OPAL, 5, turn)
	sweep([p+turn.z*r, p+turn*Vector3(0, r, r), p+turn*Vector3(0, r*2.9, 0)],
		[0, r*0.26, 0], Color("#d8fff0"), 0.49)


func _golem() -> void:
	crag(Vector3(0, 65, 0), Vector3(31, 32, 22), SLATE)
	for i in 3:
		crag(Vector3(0, 50+i*13, 7), Vector3(23+i*4, 9, 21), STONE.lightened(i*0.1))
	oval(Vector3(0, 71, 27), Vector3(10, 15, 4), INK, Basis.IDENTITY, 4)
	oval(Vector3(0, 71, 30), Vector3(6, 10, 4), OPAL, Basis.IDENTITY, 4)
	for i in 5:
		var p := Vector3((i-2)*13, 86, -15)
		crag(p, Vector3(14, 26, 13), STONE, Basis(Vector3.BACK, (2-i)*0.19))
		_crystal(p+Vector3(0, 13, -4), 8+i%2*4, (2-i)*0.32)
	_part("Torso", "", Vector3(0, 59, 0))
	var head := Vector3(0, 110, 7)
	crag(head, Vector3(30, 24, 26), SLATE)
	crag(head+Vector3(0, 12, 2), Vector3(34, 16, 28), MICA)
	crag(head+Vector3(0, -16, 6), Vector3(25, 13, 23), STONE)
	for s: int in [-1, 1]:
		var p := head+Vector3(12*s, -2, 21)
		var turn := Basis(Vector3.UP, 0.41*s)*Basis(Vector3.BACK, s*0.26)
		crag(p, Vector3(15, 7, 6), INK, turn)
		oval(p+turn.z*5, Vector3(11, 3, 3), OPAL, turn, 6)
		crag(p+Vector3(3*s, 10, 2), Vector3(17, 8, 8), MICA, turn)
		_crystal(head+Vector3(12*s, 20, 1), 7, -s*0.54)
	_crystal(head+Vector3(0, 23, 3), 9, -0.13)
	oval(head+Vector3(0, 18, 28), Vector3(6, 10, 3), SLATE, Basis.IDENTITY, 4)
	oval(head+Vector3(0, 18, 30), Vector3(3, 6, 2), OPAL, Basis.IDENTITY, 4)
	_part("Head", "Torso", head)
	for s: int in [-1, 1]:
		var suffix := "L" if s > 0 else "R"
		var hip := Vector3(s*13, 46, 0)
		var knee := Vector3(s*15, 26, 0)
		crag(hip-Vector3.UP*8, Vector3(13, 17, 16), SLATE)
		crag(knee, Vector3(12, 7, 14), OPAL)
		_part("Thigh"+suffix, "", hip)
		crag(knee-Vector3.UP*6, Vector3(15, 12, 16), STONE)
		crag(Vector3(s*16, 10, 5), Vector3(17, 11, 21), MICA)
		for i in range(-1, 2):
			crag(Vector3(s*16+i*9, 7, 19), Vector3(6, 7, 8), SLATE)
		_part("Shin"+suffix, "Thigh"+suffix, knee)
		var shoulder := Vector3(s*31, 82, 0)
		var elbow := Vector3(s*38, 58, 0)
		crag(shoulder, Vector3(20, 17, 20), MICA)
		crag(shoulder-Vector3.UP*16, Vector3(16, 13, 16), STONE)
		_crystal(shoulder+Vector3(4*s, 9, 1), 9, -s*0.58)
		_part("Arm"+suffix, "Torso", shoulder)
		crag(elbow, Vector3(13, 9, 12), OPAL)
		crag(elbow+Vector3(s*3, -16, 7), Vector3(19, 19, 22), STONE)
		crag(elbow+Vector3(s*4, -10, 4), Vector3(20, 8, 21), MICA)
		for i in range(-1, 2):
			crag(elbow+Vector3(4*s+i*10, -27, 20), Vector3(6, 11, 8), SLATE)
		_part("Hand"+suffix, "Arm"+suffix, elbow)
