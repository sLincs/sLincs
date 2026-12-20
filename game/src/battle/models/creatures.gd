extends "res://src/battle/models/outfit.gd"
## Figures with different skeletons from the party. All dimensions are in
## hundredths of a tile. The root stays on the ground even for hovering units.

const HEIGHT := {
	"wolf": 109, "big_parrot": 151, "bat": 121, "fire_bomb": 143, "water_bomb": 140,
	"ghost": 147, "rock_crab": 89, "water_creature": 137, "earthworm": 119,
}
const INK := Color("#20172f")
const BONE := Color("#fff0c4")
const MINT := Color("#5efcdb")
const COBALT := Color("#203a83")
const CORAL := Color("#ef5442")
const SKY := Color("#32cbeb")


func sculpt(kind: String) -> Dictionary:
	match kind:
		"wolf": _winter_wolf()
		"big_parrot": _parrot()
		"bat": _bat()
		"fire_bomb", "water_bomb": _bomb(kind == "fire_bomb")
		"ghost": _ghost()
		"rock_crab": _crab()
		"water_creature": _river_serpent()
		"earthworm": _worm()
	return parts


## A blue-black saddle and scimitar-shaped brush distinguish the wolf from Ashfang.
func _winter_wolf() -> void:
	var fur := Color("#aecce5")
	var guard := Color("#35446a")
	var frost := Color("#f5f8ed")
	oval(Vector3(0, 49, -3), Vector3(20, 19, 42), fur)
	oval(Vector3(0, 59, -4), Vector3(19, 13, 41), guard)
	oval(Vector3(0, 59, 20), Vector3(25, 29, 24), guard)
	for s: int in [-1, 1]:
		for i in 4:
			var p := Vector3(s*(13+i), 71-i*7, 28)
			sweep([p, p+Vector3(s*7, 3, -11), p+Vector3(s*14, 14-i*4, -30)],
				[8, 12, 0], guard.lerp(fur, 0.2*i))
		sweep([Vector3(8*s, 69, 34), Vector3(16*s, 54, 38), Vector3(12*s, 34, 39)],
			[8, 11, 0], frost)
	rod(Vector3(-19, 58, 32), Vector3(0, 47, 43), 3, TEAL)
	rod(Vector3(19, 58, 32), Vector3(0, 47, 43), 3, TEAL)
	oval(Vector3(0, 46, 44), Vector3(6, 9, 3), GOLD, Basis.IDENTITY, 4)
	oval(Vector3(0, 46, 46), Vector3(4, 7, 3), MINT, Basis.IDENTITY, 4)
	_part("Torso", "", Vector3(0, 49, 0))
	sweep([Vector3(0, 52, -31), Vector3(0, 53, -48), Vector3(3, 65, -62),
		Vector3(10, 79, -69), Vector3(15, 90, -69)], [6, 10, 14, 10, 0], guard)
	sweep([Vector3(3, 61, -62), Vector3(9, 74, -69), Vector3(14, 87, -66), Vector3(17, 96, -56)],
		[8, 12, 8, 0], frost)
	_part("Tail", "Torso", Vector3(0, 53, -31))
	oval(Vector3(0, 70, 39), Vector3(23, 21, 22), fur)
	oval(Vector3(0, 64, 57), Vector3(13, 11, 17), frost)
	oval(Vector3(0, 70, 70), Vector3(8, 6, 6), INK)
	oval(Vector3(-2, 73, 74), Vector3(3, 1, 1), STEEL)
	sweep([Vector3(0, 75, 60), Vector3(0, 86, 55), Vector3(0, 90, 36), Vector3(0, 85, 16)],
		[1, 10, 15, 5], guard, 0.51)
	for s: int in [-1, 1]:
		var ear := Vector3(s*14, 81, 36)
		sweep([ear, ear+Vector3(s*5, 11, 0), ear+Vector3(s*10, 27, -7)], [12, 9, 0], guard, 0.72)
		sweep([ear+Vector3(0, 1, 8), ear+Vector3(s*5, 10, 6), ear+Vector3(s*9, 23, -3)],
			[4, 6, 0], Color("#d97577"), 0.36)
		var turn := Basis(Vector3.UP, s*0.56) * Basis(Vector3.BACK, s*0.35)
		eye(Vector3(12*s, 74, 56), 6, MINT, turn, 0.55)
		for i in 3:
			var p := Vector3(10*s, 76-i*7, 51)
			sweep([p, p+Vector3(12*s, -2, -6), p+Vector3((26-i*3)*s, 4-i*5, -17)],
				[3, 8, 0], [guard, frost, fur][i])
		sweep([Vector3(10*s, 62, 65), Vector3(10*s, 58, 66), Vector3(9*s, 51, 64)], [1, 3, 0], BONE)
	_part("Head", "Torso", Vector3(0, 64, 34))
	for s: int in [-1, 1]:
		var suffix := "L" if s > 0 else "R"
		for front: bool in [true, false]:
			var hip := Vector3(13*s, 51, 21 if front else -25)
			var knee := Vector3(15*s, 28, 15 if front else -14)
			var hock := Vector3(16*s, 14, 21 if front else -32)
			var paw := Vector3(16*s, 6, 29 if front else -24)
			var leg := ("Arm" if front else "Thigh")+suffix
			sweep([hip+Vector3.UP*14, hip, knee, knee-Vector3.UP*5], [2, 14, 7, 0], guard)
			_part(leg, "", hip)
			sweep([knee+Vector3.UP*6, knee, hock, paw], [1, 8, 6, 6], fur)
			oval(paw, Vector3(8, 6, 12), frost)
			for i in range(-1, 2):
				oval(paw+Vector3(4*i, -2, 9), Vector3(2, 3, 4), guard)
			_part(("Hand" if front else "Shin")+suffix, leg, knee)


## A folded leading edge and staggered tiers of coverts, flight feathers and tips.
func _parrot() -> void:
	var jade := Color("#0d9c85")
	var yellow := Color("#ffb516")
	var plum := Color("#41205b")
	var red := Color("#e42b32")
	loft(Vector3(0, 72, 0), [[-39, 0, 0, -15], [-27, 19, 20, -10], [-3, 28, 30],
		[15, 28, 28], [30, 19, 20, 7], [37, 0, 0]], jade, 18)
	oval(Vector3(0, 73, 13), Vector3(24, 30, 21), yellow)
	for s: int in [-1, 1]:
		for i in 3:
			var p := Vector3(s*(13-i*5), 98, 23+i*2)
			sweep([p, p+Vector3(2*s, -11, 3), p+Vector3(4*s, -23-i*3, 8)],
				[6, 9, 0], red.lerp(CORAL, i*0.35), 0.53)
	_part("Torso", "", Vector3(0, 75, 0))
	for i in range(-2, 3):
		var a := Vector3(4*i, 58, -10)
		var end := Vector3(i*14, 8+abs(i)*6, -81+abs(i)*12)
		var mid := a.lerp(end, 0.62)
		sweep([a, a.lerp(end, 0.28), mid, end], [4, 10, 9, 0], COBALT if i%2 else red, 0.43)
		sweep([mid, mid.lerp(end, 0.53), end], [8, 7, 0], yellow if i%2 else SKY, 0.47)
	_part("Tail", "Torso", Vector3(0, 57, -14))
	oval(Vector3(0, 109, 10), Vector3(31, 29, 29), red, Basis.IDENTITY, 16)
	for s: int in [-1, 1]:
		var turn := Basis(Vector3.UP, s*0.72)
		oval(Vector3(s*19, 108, 26), Vector3(15, 16, 8), BONE, turn)
		for i in 3:
			var a := Vector3(s*19, 104-i*3, 34-i)
			sweep([a, a+Vector3(s*7, 0, -3), a+Vector3(s*12, 3, -8)], [0, 1.2, 0], plum)
		eye(Vector3(s*20, 112, 32), 7, yellow, turn)
		for i in 2:
			sweep([Vector3(s*8, 125, 10-i*11), Vector3(s*11, 138, -2-i*10),
				Vector3(s*14, 146+i*4, -22-i*11)], [5, 9, 0], [yellow, CORAL][i])
	oval(Vector3(0, 98, 38), Vector3(12, 11, 13), plum)
	var bill := Vector3(0, 110, 34)
	loft(bill, [[-22, 0, 0, 14], [-17, 5, 5, 19], [-12, 8, 8, 18], [-7, 10, 11, 15]], plum, 14)
	loft(bill, [[-8, 10, 11, 15], [-5, 14, 15, 11], [1, 16, 17, 8],
		[7, 15, 14, 6], [13, 9, 9, 3], [16, 0, 0]], yellow, 14)
	for s: int in [-1, 1]:
		oval(Vector3(7*s, 118, 50), Vector3(2, 1.3, 2), INK)
	_part("Head", "Torso", Vector3(0, 98, 11))
	for s: int in [-1, 1]:
		var suffix := "L" if s > 0 else "R"
		var root := Vector3(s*21, 85, 0)
		var wrist := Vector3(s*54, 91, 0)
		var wing := "Wing"+suffix
		sweep([root, root.lerp(wrist, 0.5), wrist], [13, 19, 12], jade, 0.66, Vector3.BACK)
		for i in 5:
			var p := root+Vector3(s*i*6, i*1.3, 7)
			sweep([p, p+Vector3(s*5, -3, -22), p+Vector3(s*9, -10, -46+i*2)], [3, 9, 0], COBALT, 0.62)
			sweep([p, p+Vector3(s*4, 4, -10), p+Vector3(s*9, 1, -26)], [5, 8, 0], jade.lightened(0.05*i), 0.65)
		_part(wing, "Torso", root)
		for i in 7:
			var tip := Vector3(s*(100-5*i), 100-i*4, 17-i*10)
			var p := wrist + Vector3(0, 0, 8-i*4)
			var mid := p.lerp(tip, 0.62)
			sweep([p, p.lerp(tip, 0.39), mid, tip], [4, 8, 8, 0], COBALT, 0.47, Vector3.BACK)
			sweep([mid, mid.lerp(tip, 0.44), tip], [7, 6, 0], SKY, 0.62, Vector3.BACK)
			sweep([p-Vector3(s*8, 0, 0), p+Vector3(s*6, 5, 0), mid+Vector3(0, 3, 0)],
				[3, 7, 0], yellow if i < 4 else jade, 0.72, Vector3.BACK)
		_part("Tip"+suffix, wing, wrist)
		var foot := Vector3(s*12, 42, 4)
		rod(foot+Vector3.UP*12, foot, 4, plum)
		for i in range(-1, 2):
			sweep([foot, foot+Vector3(i*4, -5, 7), foot+Vector3(i*6, -11, 8)],
				[3, 3, 0], yellow)
		_part("Foot"+suffix, "Torso", foot+Vector3.UP*10)


func _bat() -> void:
	var fur := Color("#463065")
	var membrane := Color("#9b418a")
	var tuft := Color("#e9cdff")
	oval(Vector3(0, 54, -4), Vector3(18, 25, 16), fur)
	oval(Vector3(0, 55, 7), Vector3(12, 19, 8), membrane)
	for i in range(-2, 3):
		var p := Vector3(i*7, 67, 7)
		sweep([p, p+Vector3(i, -7, 5), p+Vector3(i*3, -22+abs(i)*4, 8)], [3, 8, 0], tuft)
	for s: int in [-1, 1]:
		sweep([Vector3(7*s, 43, -4), Vector3(11*s, 29, -10), Vector3(8*s, 22, -7)], [6, 5, 0], INK)
	_part("Torso", "", Vector3(0, 59, 0))
	oval(Vector3(0, 76, 9), Vector3(25, 22, 21), fur)
	for s: int in [-1, 1]:
		var a := Vector3(14*s, 83, 10)
		sweep([a, a+Vector3(s*11, 12, 0), a+Vector3(s*18, 25, -1), a+Vector3(s*18, 35, -4)],
			[10, 13, 8, 0], INK, 0.57)
		sweep([a+Vector3(0, 1, 7), a+Vector3(s*11, 12, 6), a+Vector3(s*17, 29, 1)],
			[6, 9, 0], CORAL, 0.34)
		eye(Vector3(s*11, 78, 27), 6.7, GOLD, Basis(Vector3.UP, s*0.49)*Basis(Vector3.BACK, s*0.36))
		sweep([Vector3(s*6, 71, 28), Vector3(s*7, 67, 29), Vector3(s*6, 60, 28)], [1, 3, 0], BONE)
		oval(Vector3(s*3, 72, 30), Vector3(3.7, 3.2, 2.6), CORAL)
	sweep([Vector3(0, 85, 20), Vector3(0, 93, 16), Vector3(6, 105, 7)], [3, 8, 0], tuft)
	_part("Head", "Torso", Vector3(0, 69, 6))
	for s: int in [-1, 1]:
		var suffix := "L" if s > 0 else "R"
		var root := Vector3(s*13, 62, -2)
		var wrist := Vector3(s*43, 86, -3)
		var heel := Vector3(s*22, 30, -11)
		var wing := "Wing"+suffix
		_web(wrist, root, Vector3(s*14, 41, -3), membrane)
		_web(wrist, Vector3(s*14, 41, -3), heel, membrane)
		sweep([root, Vector3(s*29, 72, 0), wrist, wrist+Vector3(s*3, 5, 0)], [5, 5, 4, 0], INK)
		_part(wing, "Torso", root)
		var tips := [heel, Vector3(s*44, 33, -14), Vector3(s*68, 40, -11),
			Vector3(s*86, 59, -5), Vector3(s*68, 80, -1)]
		for i in tips.size():
			if i:
				_web(wrist, tips[i-1], tips[i], membrane.lightened(0.05*i))
			rod(wrist, tips[i], 1.8, INK)
		sweep([wrist, tips[4], tips[3]], [4, 4, 0], INK)
		sweep([wrist, wrist+Vector3(0, 7, 3), wrist+Vector3(-s*3, 12, 4)], [3, 2, 0], BONE)
		_part("Tip"+suffix, wing, wrist)


## Fan a thin, two-sided membrane between fingers with a scalloped trailing edge.
func _web(wrist: Vector3, a: Vector3, b: Vector3, tint: Color) -> void:
	var normal := (a-wrist).cross(b-wrist).normalized()
	var prev := a
	for i in range(1, 7):
		var t := i/6.0
		var point := a.lerp(b, t).lerp(wrist, sin(t*PI)*0.17)
		for side: int in [-1, 1]:
			var start := _vertices.size()
			_vertices.append_array([wrist, point if side > 0 else prev, prev if side > 0 else point])
			_indices.append_array([start, start+1, start+2])
			for j in 3:
				_normals.append(normal*side)
				_colors.append(tint.darkened(0.5) if j == 0 else tint)
		prev = point


## Two pressure vessels. The fire pot vents through a split iron casing.
## Its tide counterpart wears a shell of overlapping waves and pearl valves.
func _bomb(fire: bool) -> void:
	var shell := Color("#45233b") if fire else COBALT
	var ring := Color("#cd652e") if fire else Color("#50faea")
	var light := Color("#ffde51") if fire else SKY
	var center := Vector3(0, 57, 0)
	oval(center, Vector3(31, 31, 31), CORAL if fire else Color("#458efa"), Basis.IDENTITY, 20)
	loft(center, [[-33, 0, 0], [-29, 18, 18], [-21, 27, 27], [-13, 31, 31],
		[-9, 30, 30]], shell if fire else BONE, 18)
	for i in 10:
		var a := i*TAU/10
		var v := Vector3(sin(a), 0, cos(a))
		var across := v.cross(Vector3.UP)
		var p := center+v*29
		sweep([center+v*14+Vector3.DOWN*28, p+Vector3.DOWN*15, p+v*2+Vector3.DOWN*4,
			p + Vector3.UP*(6+i%2*8) + across*(0 if fire else 12)], [4, 9, 9, 0], shell, 0.48, across)
		oval(p+v*4+Vector3.DOWN*12, Vector3.ONE*2.4, ring)
		if i in [0, 1, 9]:
			continue
		sweep([center+v*8+Vector3.UP*27, p+Vector3.UP*14, p+v*3+Vector3.UP*(0 if fire else 9)],
			[3, 10, 0], shell.lightened(0.11), 0.56, across)
	loft(center, [[20, 19, 19], [25, 23, 23], [28, 22, 22], [29, 16, 16]], ring, 16)
	loft(center, [[27, 15, 15], [36, 12, 12], [38, 16, 16], [42, 16, 16], [42, 0, 0]], shell, 16)
	hoop(center+Vector3.UP*41, 15, 2, GOLD, Basis(Vector3.RIGHT, PI*0.5))
	_part("Torso", "", center)
	oval(center+Vector3(0, 5, 17), Vector3(29, 18, 17), shell, Basis.IDENTITY, 16)
	for s: int in [-1, 1]:
		var turn := Basis(Vector3.UP, s*0.44) * Basis(Vector3.BACK, s*(0.45 if fire else 0.18))
		eye(center+Vector3(s*12, 6, 32), 8, light if fire else MINT, turn, 0.53 if fire else 1.0)
		sweep([center+Vector3(s*3, 12, 34), center+Vector3(s*15, 17, 30),
			center+Vector3(s*26, 24, 16)], [1, 4, 0], ring)
	oval(center+Vector3(0, -9, 34), Vector3(4, 7, 2), light, Basis.IDENTITY, 4)
	_part("Head", "Torso", center+Vector3.BACK*22)
	var cap := center+Vector3.UP*41
	if fire:
		sweep([cap, cap+Vector3(0, 7, 0), cap+Vector3(8, 15, 0), cap+Vector3(12, 20, 0)],
			[6, 5, 4, 2], BOOT)
		for i in range(-2, 3):
			var p := cap+Vector3(9+i*4, 15, i%2*2)
			sweep([p, p+Vector3(i*2, 8, 0), p+Vector3(4, 14, 0),
				p+Vector3(i*4-4, 29-abs(i)*4, -4)], [1, 7, 5, 0], CORAL if i%2 else GOLD)
		oval(cap+Vector3(11, 22, 7), Vector3(6, 9, 4), BONE)
	else:
		for i in 6:
			var v := Vector3(sin(TAU*i/6), 0, cos(TAU*i/6))
			sweep([cap, cap+v*5+Vector3.UP*9, cap+v*13+Vector3.UP*18,
				cap+v*24+Vector3.UP*12], [4, 7, 5, 0], MINT if i%2 else SKY)
			oval(cap+v*24+Vector3.UP*13, Vector3.ONE*3.5, BONE)
		loft(cap, [[17, 0, 0], [21, 6, 6], [28, 7, 7], [39, 0, 0]], SKY)
		oval(cap+Vector3(-2, 26, 5), Vector3(2, 3, 2), BONE)
	_part("Crown", "Torso", cap)
	for s: int in [-1, 1]:
		var p := center+Vector3(27*s, 3, -2)
		if fire:
			rod(p, p+Vector3(14*s, 0, 0), 9, GOLD)
			oval(p+Vector3(12*s, 0, 0), Vector3(7, 12, 12), shell)
			for i in 3:
				var a := p+Vector3(15*s, i*5-6, 0)
				sweep([a, a+Vector3(6*s, 6, -4), a+Vector3(8*s, 17+i*4, -13)], [4, 6, 0], CORAL if i%2 else GOLD)
		else:
			for i in 3:
				sweep([p, p+Vector3(12*s, 3+i*4, -4), p+Vector3((24-i*4)*s, 4+i*10, -15)],
					[4, 7, 0], [SKY, MINT, BONE][i], 0.62, Vector3.UP)
			oval(p+Vector3(5*s, 3, 6), Vector3.ONE*6, BONE)
		_part("FinL" if s > 0 else "FinR", "Torso", p)


func _ghost() -> void:
	var veil := Color("#9be9ea")
	var shadow := Color("#5859a3")
	sweep([Vector3(36, 14, -53), Vector3(19, 9, -41), Vector3(-4, 18, -20),
		Vector3(-7, 37, -1), Vector3(0, 65, 0), Vector3(0, 91, 0)], [0, 8, 12, 16, 21, 13], shadow)
	for i in 9:
		var v := Vector3(sin(i*TAU/9), 0, cos(i*TAU/9))
		sweep([Vector3.UP*92+v*9, Vector3.UP*76+v*16, Vector3.UP*53+v*21,
			Vector3(-6, 38, -4)+v*24, Vector3(-4, 14+i%3*9, -17)+v*28],
			[6, 9, 11, 9, 0], veil.lerp(shadow, 0.22*(i%3)), 0.5, v.cross(Vector3.UP))
	hoop(Vector3(0, 75, 22), 7, 1.8, GOLD)
	oval(Vector3(0, 75, 23), Vector3(4, 6, 3), Color("#d646c8"), Basis.IDENTITY, 4)
	_part("Torso", "", Vector3(0, 65, 0))
	loft(Vector3(0, 99, 0), [[-18, 14, 19], [-11, 26, 23], [1, 31, 27], [16, 28, 25],
		[28, 18, 18, -5], [36, 11, 10, -17], [39, 6, 5, -30], [47, 0, 0, -39]], veil, 20)
	oval(Vector3(0, 99, 13), Vector3(26, 23, 18), shadow, Basis.IDENTITY, 16)
	oval(Vector3(0, 98, 17), Vector3(23, 21, 17), INK, Basis.IDENTITY, 16)
	for s: int in [-1, 1]:
		oval(Vector3(10*s, 100, 33), Vector3(4, 8, 2), MINT, Basis(Vector3.BACK, -s*0.24))
		sweep([Vector3(20*s, 119, 16), Vector3(27*s, 104, 19), Vector3(24*s, 85, 17),
			Vector3(36*s, 68, 19)], [4, 7, 6, 0], veil)
	oval(Vector3(0, 121, 24), Vector3(5, 10, 3), BONE, Basis.IDENTITY, 4)
	_part("Head", "Torso", Vector3(0, 93, 0))
	for s: int in [-1, 1]:
		var p := Vector3(16*s, 79, 1)
		sweep([p, p+Vector3(12*s, -3, 5), p+Vector3(19*s, -11, 18), p+Vector3(22*s, -36, 14)],
			[8, 11, 12, 0], veil)
		var palm := p+Vector3(23*s, -6, 27)
		oval(palm, Vector3(8, 7, 9), shadow)
		for i in range(-1, 2):
			sweep([palm, palm+Vector3(i*6, 3, 9), palm+Vector3(i*7, 11, 11)], [4, 3, 0], MINT)
		_part("ArmL" if s > 0 else "ArmR", "Torso", p)


func _crab() -> void:
	var rock := Color("#635c73")
	var slate := Color("#37334b")
	var shell := Color("#b94030")
	oval(Vector3(0, 34, -4), Vector3(35, 18, 30), shell)
	oval(Vector3(0, 28, 1), Vector3(28, 11, 26), Color("#ffac56"))
	crag(Vector3(0, 49, -6), Vector3(43, 17, 36), slate)
	for i in 7:
		var turn := Basis(Vector3.UP, i*TAU/7)
		var p := Vector3(1, 56+i%3*3, -6) + turn.z*22
		crag(p, Vector3(15, 10, 13), rock.lightened(i%3*0.07), turn)
	crag(Vector3(0, 61, -7), Vector3(22, 13, 21), Color("#9792a1"), Basis(Vector3.UP, 0.6))
	for i in 3:
		var p := Vector3(9+i*5, 70-i*3, -2-i*7)
		loft(p, [[-5, 5, 5], [5, 4, 4], [6, 3, 3], [5, 2, 2]], BONE, 7)
		oval(p+Vector3.UP*5, Vector3(2, 1, 2), slate)
	var stem := Vector3(-13, 63, -7)
	for i in range(-1, 2):
		sweep([stem, stem+Vector3(4*i, 10, 2), stem+Vector3(i*9, 14, 2), stem+Vector3(i*9, 24-abs(i)*5, 3)],
			[3, 3, 2.5, 2], CORAL)
	_part("Torso", "", Vector3(0, 34, 0))
	for s: int in [-1, 1]:
		var tip := Vector3(s*15, 55, 27)
		rod(Vector3(s*9, 35, 20), tip, 4.5, CORAL)
		oval(tip, Vector3.ONE*9, INK)
		eye(tip+Vector3(0, 0, 5), 7, GOLD, Basis(Vector3.UP, s*0.18))
		sweep([Vector3(s*4, 34, 26), Vector3(s*7, 37, 32), Vector3(s*6, 44, 36)], [4, 3, 0], BONE)
	_part("Head", "Torso", Vector3(0, 37, 23))
	for s: int in [-1, 1]:
		var suffix := "L" if s > 0 else "R"
		for i in 3:
			var start := Vector3(s*20, 30, -i*10)
			var joint := Vector3(s*(45-i*3), 33, 11-i*20)
			var foot := Vector3(s*(55-i*4), 0, 15-i*27)
			sweep([start, start.lerp(joint, 0.64), joint, joint.lerp(foot, 0.43), foot],
				[4, 6, 6, 5, 0], shell.lerp(CORAL, i*0.35))
			crag(joint, Vector3(7, 7, 8), rock)
			sweep([joint.lerp(foot, 0.4), joint.lerp(foot, 0.65), foot], [4, 4, 0], INK)
			_part("Leg"+suffix+str(i), "", start)
		var base := Vector3(s*24, 34, 11)
		var palm := Vector3(s*42, 35, 30)
		rod(base, palm, 7, shell)
		oval(palm, Vector3(12, 14, 14), CORAL)
		crag(palm+Vector3(s*5, 3, 0), Vector3(12, 15, 12), rock)
		sweep([palm, palm+Vector3(0, -6, 12), palm+Vector3(-s*5, -7, 21), palm+Vector3(-s*16, 1, 24)],
			[9, 9, 6, 0], CORAL)
		var claw := "Claw"+suffix
		_part(claw, "Torso", base)
		sweep([palm, palm+Vector3(0, 9, 9), palm+Vector3(-s*7, 15, 17), palm+Vector3(-s*17, 9, 22)],
			[9, 11, 7, 0], Color("#ff7b3e"))
		sweep([palm+Vector3(-s*7, 15, 17), palm+Vector3(-s*12, 14, 20), palm+Vector3(-s*17, 9, 22)],
			[6, 5, 0], BONE)
		_part("Pincer"+suffix, claw, palm)


func _river_serpent() -> void:
	var teal := Color("#167b98")
	var fin := Color("#44edbd")
	var yellow := Color("#ffa139")
	var coil := []
	var sizes := []
	for i in 18:
		var a := i * 0.39
		var r := 17+i*1.47
		coil.append(Vector3(sin(a)*r, 18-i*0.56, cos(a)*r))
		sizes.append(17-i*0.76)
	sweep(coil, sizes, teal, 1, Vector3.UP, 12)
	for i in range(3, 17, 2):
		oval(coil[i], Vector3(16-i*0.7, 19-i*0.76, 15-i*0.7), COBALT)
	for s: int in [-1, 1]:
		sweep([coil.back(), coil.back()+Vector3(s*7, 5, 5), coil.back()+Vector3(s*10, 15, 12)],
			[3, 7, 0], fin, 0.5)
	_part("Coil", "", Vector3(0, 14, 0))
	var spine := [Vector3(0, 12, 13), Vector3(-11, 31, 9), Vector3(-14, 55, -7),
		Vector3(-4, 76, -9), Vector3(5, 91, 4), Vector3(5, 98, 14)]
	sweep(spine, [13, 22, 20, 17, 15, 10], teal, 1.0, Vector3.RIGHT, 14)
	var belly := []
	for i in spine.size():
		var p: Vector3 = spine[i]
		belly.append(p + Vector3(0, 0, [10, 16, 17, 16, 11, 8][i]))
		if i == spine.size()-1:
			break
		sweep([p, p+Vector3(0, 8, -18), p+Vector3(0, 17, -31)], [4, 10, 0], fin, 0.36, Vector3.UP)
	sweep(belly, [7, 14, 13, 12, 9, 7], BONE, 0.73, Vector3.RIGHT, 12)
	for i in range(1, 4):
		var p: Vector3 = belly[i]
		sweep([p+Vector3(-12, 2, 3), p+Vector3(0, -3, 10), p+Vector3(12, 2, 3)], [0, 2, 0], yellow)
	_part("Torso", "", Vector3(0, 23, 8))
	oval(Vector3(4, 98, 13), Vector3(26, 24, 24), teal, Basis.IDENTITY, 16)
	oval(Vector3(4, 89, 32), Vector3(18, 11, 18), BONE)
	oval(Vector3(4, 94, 34), Vector3(18, 9, 17), Color("#38bcb5"))
	for s: int in [-1, 1]:
		var turn := Basis(Vector3.UP, s*0.52)*Basis(Vector3.BACK, s*0.27)
		eye(Vector3(4+13*s, 103, 32), 7, GOLD, turn)
		oval(Vector3(4+7*s, 98, 48), Vector3(2, 1.5, 2), INK)
		sweep([Vector3(4+13*s, 93, 44), Vector3(4+25*s, 90, 48), Vector3(4+31*s, 80, 43),
			Vector3(4+35*s, 76, 29)], [2, 2, 1.6, 0], yellow)
		sweep([Vector3(4+s*10, 110, 6), Vector3(4+s*15, 121, 1), Vector3(4+s*15, 135, -15)],
			[7, 6, 0], yellow)
		for i in 4:
			var a := Vector3(4+s*19, 110-i*6, 16)
			sweep([a, a+Vector3(s*12, 4-i*3, -6), a+Vector3(s*(22-i), 12-i*6, -21)],
				[4, 7, 0], fin.lerp(COBALT, 0.17*i), 0.54, Vector3.UP)
	oval(Vector3(4, 117, 27), Vector3(6, 9, 5), SKY, Basis.IDENTITY, 5)
	_part("Head", "Torso", Vector3(4, 87, 3))


func _worm() -> void:
	var plum := Color("#802f50")
	var rose := Color("#df625f")
	var peach := Color("#ffab73")
	for i in 11:
		var a := i*TAU/11
		var p := Vector3(sin(a)*26, 5, cos(a)*24)
		crag(p, Vector3(12, 7+i%3*3, 11), BOOT.lightened(i%4*0.07), Basis(Vector3.UP, a))
	_part("Coil", "", Vector3(0, 5, 0))
	for i in 8:
		var a := 0.57*i
		var p := Vector3(0, 11+10*i, cos(a)*16-6)
		var tilt := Basis(Vector3.RIGHT, -0.64*sin(a))
		oval(p, Vector3(22, 15, 22), plum, tilt, 14)
		oval(p, Vector3(24-i*0.6, 10, 24-i*0.6), rose.lerp(peach, i*0.1), tilt, 14)
		for s: int in [-1, 1]:
			var q := p+Vector3(s*19, 2, 7)
			sweep([q, q+Vector3(s*6, -2, 0), q+Vector3(s*11, -9, -2)], [3, 3, 0], BONE)
	_part("Torso", "", Vector3(0, 16, 0))
	var head := Vector3(0, 88, -1)
	oval(head, Vector3(27, 24, 27), plum, Basis.IDENTITY, 16)
	oval(head+Vector3(0, -4, 19), Vector3(24, 19, 15), INK, Basis.IDENTITY, 16)
	for i in 10:
		var a := i*TAU/10
		var dir := Vector3(cos(a), sin(a), 0)
		var p := head+dir*20+Vector3(0, -5, 22)
		sweep([p, p+Vector3.BACK*9, p+Vector3.BACK*16-dir*10], [4, 5, 0], BONE)
		oval(p, Vector3.ONE*6, rose)
	for s: int in [-1, 1]:
		var p := head+Vector3(s*13, 14, 15)
		oval(p, Vector3.ONE*11, plum)
		eye(p+Vector3(0, 2, 8), 7, Color("#e3ed53"), Basis(Vector3.UP, s*0.27)*Basis(Vector3.BACK, 0.22*s))
		sweep([head+Vector3(s*20, -9, 13), head+Vector3(s*31, -5, 26), head+Vector3(s*33, 4, 30),
			head+Vector3(s*28, 12, 38)], [6, 7, 5, 0], GOLD)
	_part("Head", "Torso", Vector3(0, 80, -13))
