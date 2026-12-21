extends "res://src/battle/models/figure_mesh.gd"
## Portrait cues are modeled in the round, including the eyes and asymmetric hair.
## All offsets are relative to the head joint.

const INK := Color("#21152d")
const IVORY := Color("#fff1c4")
const GOLD := Color("#ffbe53")
const BAND := Color("#834530")
const CAP := Color("#674037")

var hair: Color
var skin: Color
var eyes: Color
var highlight: Color
var female := false
var goblin := false
var stern := false
var _features := PackedVector2Array()


func sculpt(id: String, complexion: Color, locks: Color, iris: Color, hat: String, trim: Color) -> ArrayMesh:
	skin = complexion
	hair = locks
	eyes = iris
	highlight = hair.lerp(Color("#ffe1b2"), 0.24)
	goblin = id == "goblin"
	loft(Vector3.ZERO, [[-25, 0, 0, 5], [-23, 11, 12, 5], [-19, 19, 18, 3],
		[-12, 24.3, 22.5, 1], [-5, 26, 24], [6, 26.7, 24.5], [16, 23, 21],
		[24, 14, 12], [26, 0, 0]], skin, 24)
	for side: int in [-1, 1]:
		_eye(side, id)
		if goblin:
			_ear(side)
		else:
			oval(Vector3(26 * side, -11, 5), Vector3(5.0, 6.6, 4.6), skin)
			oval(Vector3(28 * side, -11, 7), Vector3(2.5, 3.8, 2.4), skin.darkened(0.23))
	# Hairline rises toward the forehead and falls to the nape.
	loft(Vector3(0, 3, -4), [[-22, 0, 0], [-18, 19, 14], [-12, 26, 19],
		[-2, 29, 23], [10, 29, 25], [20, 23, 19], [26, 0, 0]], hair.darkened(0.18), 18, Basis(Vector3.RIGHT, -0.42))
	_style(id, hat, trim)
	return finish(Vector3.ZERO, _features)


func _style(id: String, hat: String, trim: Color) -> void:
	match id:
		"imani", "ilsa": _puff()
		"pip", "wren": _curls()
		"brigand_archer":
			if female:
				_bob()
			else:
				_curls()
		"lys", "kestrel", "practice_chemist": _bob()
		"goblin": _crest()
		"odran", "brigand", "hedge_mage":
			_swept(false)
			_beard()
		_: _swept(id == "lincs")
	if hat == "leather_cap":
		_cap(CAP, BAND)
	elif hat != "":
		_cap(Color("#8997aa"), trim)
		_circlet(trim, id == "odran" or hat == "glory_helm")


func _eye(side: int, id: String) -> void:
	var first := _vertices.size()
	var angled := goblin or stern or id == "odran"
	var center := Vector3(10.8 * side, -6.8, 21.4)
	var turn := Basis(Vector3.UP, side * 0.42)
	var tilt := 0.39 if goblin else (0.19 if angled else 0.13)
	var shape := turn * Basis(Vector3.BACK, side * tilt)
	var height := 5.0 if angled else 6.0
	oval(center, Vector3(6.9, height, 1.9), INK, shape, 14)
	var iris := _vertices.size()
	oval(center + turn.z * 0.7 - Vector3.UP * 0.42, Vector3(6.35, height - 0.75, 1.7), eyes if goblin else IVORY, shape, 14)
	var pupil := center + turn.z * 1.93 - turn.x * 0.8 * side
	if not goblin:
		oval(pupil, Vector3(4.5, height * 0.89, 1.2), INK, shape)
		oval(pupil + turn.z * 0.56, Vector3(3.9, height * 0.78, 1.1), eyes, shape)
		oval(pupil + turn.z * 1.39 + Vector3.UP * 0.9, Vector3(2.95, height * 0.61, 0.72), INK, shape)
		oval(pupil + turn.z * 1.43 - Vector3.UP * height * 0.54, Vector3(1.95, 0.94, 0.43), eyes.lightened(0.33), shape)
	else:
		oval(pupil + turn.z * 0.13, Vector3(1.7, 4.1, 0.9), Color("#5d281c"), turn)
	oval(pupil + turn.z * 2.1 - turn.x * 1.35 + Vector3.UP * 2.52, Vector3.ONE * 1.23, Color.WHITE, turn, 8)
	var line := center + turn.z * 1.86
	sweep([line + shape * Vector3(-6 * side, 2.4, -0.8), line + shape * Vector3(-3 * side, height - 0.5, 0.2),
		line + shape * Vector3(3 * side, height - 0.1, 0.3), line + shape * Vector3(9 * side, height - 1.6, -1.5)],
		[0, 1.32, 1.65, 0], INK, 0.65, Vector3.UP)
	if female:
		for i in 2:
			var root := line + shape * Vector3((5.3+i)*side, 4.2-i*1.2, -0.25)
			sweep([root, root + shape * Vector3(2*side, 0.6, 0), root + shape * Vector3(4*side, 2-i, -0.5)],
				[0.9, 1.0, 0], INK, 0.6, Vector3.UP)
	var eyebrow := _vertices.size()
	var brow := center + Vector3.UP * (7.7 if angled else 9.0) + turn.z * 1.7
	var arch := 0.2 if id == "pip" else (1.3 if id == "lys" else 2.5)
	sweep([brow + turn.x * -8 * side - Vector3.UP * (4.0 if angled else arch * 0.68),
		brow - turn.x * 4 * side, brow + turn.x * 3 * side + Vector3.UP * arch,
		brow + turn.x * 9 * side + Vector3.UP * (arch - 1.1)], [0.25, 2.9 if angled else 1.5, 2 if angled else 1.2, 0], INK, 0.66, Vector3.UP)
	# UV2 identifies the lid, iris and brow for the dialogue shader. Keep freckles,
	# skin, hair and overlapping headgear still, even when the eyes close.
	_features.resize(_vertices.size())
	for i in range(first, _vertices.size()):
		var part := 1 if i < iris else (2 if i < eyebrow else 3)
		_features[i] = Vector2(part, (_vertices[i].x - center.x) * side / 7.0)
	if id == "pip":
		for shift: Vector3 in [Vector3(-2, 0, 0), Vector3(1, -1.6, -0.4), Vector3(3, 1, -0.8)]:
			oval(center + turn * Vector3((2 + shift.x) * side, -7.1 + shift.y, shift.z), Vector3.ONE * 0.74, Color("#a85732"))


func _swept(hero: bool) -> void:
	for side: int in [-1, 1]:
		for i in 4:
			var y := 16.0 - i * 6.2
			lock([Vector3(12 * side, y + 2, 9), Vector3(18 * side, y, 2),
				Vector3((25-i) * side, y - 1, -8), Vector3((30-i) * side, y - 4, -17),
				Vector3((38 - i) * side, y + 3 - i * 1.85, -26)], [2, 8.1, 8, 6.4, 0],
				hair.lerp(highlight, 0.54 - i * 0.14), 0.8, Vector3.UP)
		lock([Vector3(13 * side, 19, 8), Vector3(21 * side, 13, 13), Vector3(24 * side, 2, 11),
			Vector3(22 * side, -13, 12)], [4, 7, 5.5, 0], hair)
	for i in range(-2, 3):
		lock([Vector3(i * 6, 16, -10), Vector3(i * 8, 9, -20), Vector3(i * 9, -2, -23),
			Vector3(i * 8 + 5, -17 + abs(i), -29)], [4, 9, 8, 0], hair.lerp(highlight, 0.15))
	lock([Vector3(1, 21, 3), Vector3(8, 20, 16), Vector3(17, 16, 23), Vector3(24, 11, 20), Vector3(29, 4, 18)],
		[5, 10, 8, 5, 0], hair, 0.78, Vector3.UP)
	for i in 3:
		var y := i * 5.3
		lock([Vector3(12, 19, 15), Vector3(4, 17 + y * 0.3, 23), Vector3(-9, 9 + y, 24),
			Vector3(-23, 6 + y, 17), Vector3(-36, 12 + y, 11)],
			[3, 8, 7.4, 5.4, 0], hair.lerp(highlight, i * 0.3), 0.85, Vector3.UP)
	lock([Vector3(14, 18, -8), Vector3(7, 24, 8), Vector3(-8, 24, 17), Vector3(-24, 21, 14),
		Vector3(-33, 25, 8)], [3, 10, 8, 5, 0], hair.lerp(highlight, 0.52), 0.77, Vector3.UP)
	lock([Vector3(17, 18, 17), Vector3(11, 21, 24), Vector3(5, 15, 31), Vector3(-3, 8, 31),
		Vector3(-16, 5, 27)], [0, 3.8, 4.75, 3.6, 0], IVORY if hero else highlight, 0.61)
	lock([Vector3(20, 15, 19), Vector3(16, 20, 24), Vector3(11, 17, 28), Vector3(7, 8, 28)],
		[0, 3.4, 2.4, 0], hair, 0.75)


func _cap(color: Color, edge: Color) -> void:
	var tilt := Basis(Vector3.RIGHT, -0.23)
	var center := Vector3(0, 4, -3)
	loft(center, [[8, 23, 21], [10, 29, 26.6], [16, 28, 25.8], [23, 23.5, 21],
		[28, 16, 15], [31, 7, 7], [31.6, 0, 0]], color, 20, tilt)
	loft(center, [[8, 28, 26], [9, 29.8, 27.6], [12, 29.7, 27.3], [13, 28, 26]], edge, 20, tilt)
	for i in 9:
		var a := i * PI / 10.0 + 0.25
		var loc := center + tilt * Vector3(0, 10 + 21.45 * sin(a), 26.65 * cos(a))
		rod(loc - Vector3.RIGHT, loc + Vector3.RIGHT, 0.53, Color("#e69f53"), 6)


func _puff() -> void:
	oval(Vector3(0, 19, -24), Vector3(25, 23, 20), hair)
	for i in 13:
		var a := i * TAU / 13
		var p := Vector3(sin(a) * 21, 20 + cos(a) * 19, -25)
		oval(p, Vector3(11, 11, 12), hair.lerp(highlight, 0.18 + 0.15 * sin(i * 3.0)))
	for i in 7:
		var a := i * TAU / 7
		oval(Vector3(sin(a) * 12, 19 + cos(a) * 12, -36), Vector3.ONE * 11, hair.lerp(highlight, 0.24))
	oval(Vector3(0, 22, -13), Vector3(24, 18.5, 12), Color("#e28920"))
	for s: int in [-1, 1]:
		lock([Vector3(0, 16, 12), Vector3(6*s, 19, 21), Vector3(16*s, 16, 20), Vector3(24*s, 10, 12),
			Vector3(26*s, 3, 9)], [7, 8, 8, 6, 1], hair.lerp(highlight, 0.26))
		lock([Vector3(18*s, 15, 15), Vector3(27*s, 9, 16), Vector3(23*s, 1, 16),
			Vector3(26*s, -6, 15), Vector3(23*s, -13, 17), Vector3(26*s, -19, 17),
			Vector3(21*s, -22, 15)], [3, 5, 4.4, 3.9, 3.6, 2.8, 0], hair)


func _curls() -> void:
	for i in 15:
		var a := (i + 2.5) * TAU / 19.0
		var p := Vector3(24 * sin(a), 3, 22 * cos(a))
		oval(p + Vector3.UP * sin(i * 4.1) * 3, Vector3(8.6, 10.2, 8.3), hair.lerp(highlight, 0.5))
		if absf(a - PI) < 2.0:
			oval(p * 0.91 - Vector3.UP * 9, Vector3.ONE * 9, hair.darkened(0.17))
	for i in range(-2, 3):
		var p := Vector3(10.7 * i, 13 - abs(i) * 0.5, 23 - i * i * 2.05)
		oval(p, Vector3.ONE * 9.3, hair.lerp(highlight, 0.35))
		lock([p + Vector3(5, 0, -5), p + Vector3(4, 6, 1), p + Vector3(-3, 7, 5),
			p + Vector3(-6, 2, 5), p + Vector3(-4, -2, 6), p + Vector3(0, 2, 8)],
			[2, 5.5, 5.2, 4.5, 3.6, 0], highlight)
	lock([Vector3(4, 18, 23), Vector3(10, 16, 25), Vector3(8, 9, 32), Vector3(2, 3, 32),
		Vector3(1, 0, 30)], [5, 7, 6, 3, 0], hair)


func _bob() -> void:
	for i in range(2, 15):
		var a := TAU * i / 16.0 + (0.095 if i == 2 else (-0.095 if i == 14 else 0.0))
		var radial := Vector3(sin(a), 0, cos(a))
		var tangent := Vector3(cos(a), 0, -sin(a))
		lock([Vector3.UP * 23 + radial * 9, Vector3.UP * 17 + radial * 19, Vector3.UP * 5 + radial * 25,
			Vector3.DOWN * 14 + radial * 27, Vector3.DOWN * 23 + radial * 26, Vector3.DOWN * 26 + radial * 21],
			[7, 10, 8.8, 8.4, 5.8, 0], hair.lerp(highlight, (i % 3) * 0.28), 0.7, tangent)
	for i in range(-2, 3):
		var a := 0.29 * i
		var radial := Vector3(sin(a), 0, cos(a))
		var tangent := Vector3(cos(a), 0, -sin(a))
		lock([Vector3.UP * 24 + radial * 8, Vector3.UP * 19 + radial * 19,
			Vector3.UP * 12 + radial * 25, Vector3.UP * (5.2 + i % 2) + radial * 26, Vector3.UP * 4 + radial * 24],
			[6, 7, 5.8, 5.2, 0], hair.lerp(highlight, 0.32 * abs(i)), 0.72, tangent)
	for y in [3, 8]:
		rod(Vector3(-30, y + 3, 13), Vector3(-18, y - 1, 24), 2.0, Color("#9e5620"))
		rod(Vector3(-30, y + 3.6, 14), Vector3(-18, y - 0.4, 25), 1.48, GOLD)


func _beard() -> void:
	for i in range(-3, 4):
		var a := i * 0.39
		var dir := Vector3(sin(a), 0, cos(a))
		var rise := i * i * 1.4
		lock([dir * 19 + Vector3.UP * (-15 + rise), dir * 21 + Vector3.UP * (-20 + rise),
			dir * 21 + Vector3.UP * (-25 + rise), dir * 18 + Vector3.UP * (-32 + rise)],
			[4, 7, 6, 0], hair, 0.8, dir.cross(Vector3.UP))
	for s: int in [-1, 1]:
		lock([Vector3(22*s, 10, 4), Vector3(26*s, 0, 10), Vector3(24*s, -6, 9),
			Vector3(23*s, -14, 12)], [2, 6, 5, 1], Color("#bab3bc"))


func _circlet(trim: Color, wings: bool) -> void:
	var silver := Color("#ebedf9")
	for s: int in [-1, 1]:
		rod(Vector3(0, 12, 32), Vector3(24*s, 11, 23), 2.9, trim)
		rod(Vector3(24*s, 11, 23), Vector3(30*s, 12, 0), 3.1, trim)
		if wings:
			for i in 3:
				lock([Vector3(23*s, 6, 14), Vector3(31*s, 7 + i*5, 11),
					Vector3((41-i)*s, 9 + i*7, 8), Vector3((45-i)*s, 13 + i*10, 1)],
					[3, 5, 3.8, 0], silver.darkened(0.13 * (2 - i)), 0.8, Vector3.UP)
	oval(Vector3(0, 15, 32), Vector3(10, 10, 3), trim, Basis(Vector3.BACK, PI / 4), 4)
	oval(Vector3(0, 15, 34), Vector3(5.2, 8, 3.2), Color("#3f82da"), Basis.IDENTITY, 6)


func _ear(s: int) -> void:
	lock([Vector3(17*s, -4, 0), Vector3(28*s, -2, 1), Vector3(36*s, 4, 0),
		Vector3(45*s, 13, -3), Vector3(58*s, 20, -9)], [7, 13, 10, 5, 0], skin, 0.45, Vector3.UP)
	lock([Vector3(23*s, -7, 5), Vector3(29*s, -1, 6), Vector3(37*s, 6, 4),
		Vector3(50*s, 16, -2)], [0, 7, 5, 0], skin.darkened(0.39), 0.23, Vector3.UP)
	if s < 0:
		var prev := Vector3(-28, -13, 5)
		for i in range(1, 13):
			var a := i * TAU / 12
			var p := Vector3(-34 + 6*cos(a), -13 + 6*sin(a), 5)
			rod(prev, p, 1.65, GOLD)
			prev = p


func _crest() -> void:
	for side: int in [-1, 1]:
		for j in 3:
			var x := side * (18 - j * 5)
			lock([Vector3(x, 11, 9), Vector3(x*1.25, 15, 5), Vector3(x*1.57, 18 + 4*j, -5),
				Vector3(x*1.6, 15 + j*7, -21), Vector3(x*1.7, 10 + j*7, -35)],
				[4, 8, 8, 6, 0], hair.lerp(highlight, 0.2*j))
	for i in 4:
		var p := Vector3(0, 13 + i*4, 18 - i*8)
		lock([p - Vector3.UP * 8, p + Vector3.UP*9, p + Vector3(-3, 20, -9),
			p + Vector3(-8, 24, -22), p + Vector3(-11, 21, -32)],
			[0, 11, 9, 6.3, 0], hair.lerp(Color("#49ceaa"), 0.52 - 0.09*i))


func lock(path: Array, widths: Array, color: Color, depth := 1.0, axis := Vector3.RIGHT) -> void:
	var curve := []
	var radii := []
	for i in path.size() - 1:
		var p: Vector3 = path[i]
		var q: Vector3 = path[i + 1]
		curve.append(p)
		radii.append(widths[i])
		curve.append(p.cubic_interpolate(q, path[maxi(i - 1, 0)], path[mini(i + 2, path.size() - 1)], 0.5))
		radii.append(lerpf(widths[i], widths[i+1], 0.5))
	curve.append(path.back())
	radii.append(widths.back())
	sweep(curve, radii, color, depth, axis)
