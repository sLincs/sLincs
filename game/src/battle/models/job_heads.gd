extends "res://src/battle/models/heads.gd"
## Chapter one. Keep the eyes and scale of the party, with a different crown,
## profile and back view for each job. All the ornament is solid geometry.

const JADE := Color("#2fafa1")
const PEARL := Color("#fff9e2")
const IRON := Color("#343552")

var job: String
var gemstone: Color
var band: Color
var cloth: Color
var edge: Color


func _style(id: String, hat: String, trim: Color) -> void:
	match job:
		"knight": _helm(trim)
		"squire": _beret()
		"wizard":
			_spire()
			if not female and id in ["enemy_wizard", "hedge_mage"]:
				_beard()
		"priest": _mitre()
		"chemist": _goggles()
		"fletcher": _hood()
		"brawler": _topknot()
		"white_mage": _lily()
		"time_caster": _dial()
		"elf": _grove()
		"vampire": _widow()
		"zombie": _patches()
	if job == "knight" and not female:
		return
	if id in ["lincs", "imani", "pip", "lys", "odran"]:
		_portrait_locks(id)
	elif female:
		match job:
			"squire", "brawler", "time_caster": _ponytail()
			"fletcher", "knight": _braid(-1, cloth)
			"wizard", "priest": _waves()
	elif job in ["time_caster", "white_mage", "chemist", "elf", "fletcher"]:
		_crop()
	# Fit an equipped circlet over the job’s headdress.
	if hat != "" and hat != "leather_cap" and job != "knight":
		_circlet(trim, hat == "glory_helm")


## Keep personal details below the hat brim, clear of the facial features.
func _portrait_locks(id: String) -> void:
	match id:
		"lincs":
			lock([Vector3(16, 12, 16), Vector3(10, 10, 23), Vector3(4, 8, 27),
				Vector3(-4, 3, 28), Vector3(-15, 4, 25)], [1, 4, 4.7, 3, 0], IVORY, 0.55)
		"imani":
			var puff := Vector3(0, 11, -36)
			oval(puff, Vector3(23, 21, 20), hair)
			for i in 10:
				var a := i*TAU/10
				oval(puff + Vector3(19*cos(a), 18*sin(a), -2), Vector3.ONE*11, hair.lerp(highlight, 0.26))
			for s: int in [-1, 1]:
				var p := Vector3(26*s, 5, 14)
				lock([p, p+Vector3(3*s, -7, 1), p+Vector3(-2*s, -13, 2),
					p+Vector3(2*s, -20, 2), p+Vector3(-3*s, -27, 1)], [3, 5, 4, 3, 0], highlight)
				oval(p, Vector3(4, 3, 4), GOLD)
		"pip":
			for s: int in [-1, 1]:
				for i in 4:
					var p := Vector3((20+i*2)*s, 6-i*5, 16-i*5)
					oval(p, Vector3.ONE*7.5, hair.lerp(highlight, 0.2*i))
		"lys":
			for s: int in [-1, 1]:
				for i in 4:
					var p := Vector3(24*s, 6, 14-i*8)
					lock([p, p+Vector3(4*s, -12, 1), p+Vector3(4*s, -24, 2),
						p+Vector3(-1*s, -34, 4)], [4, 8, 7, 1], hair.lerp(highlight, 0.18*i))
			for y in [-3, 2]:
				rod(Vector3(-30, y+4, 19), Vector3(-18, y, 25), 1.7, GOLD)
		"odran": _beard()


func _ponytail() -> void:
	var tie := Vector3(22, 8, -20)
	oval(tie, Vector3(10, 11, 9), GOLD)
	for i in range(-2, 3):
		lock([tie, Vector3(36, 15+i*3, -24), Vector3(43+i*2, -2+i*4, -25),
			Vector3(39+i*3, -22+i*3, -24), Vector3(44+i*3, -36+i*4, -15)],
			[3, 7, 8, 6, 0], hair.lerp(highlight, (i+2)*0.2), 0.82)
	for s: int in [-1, 1]:
		lock([Vector3(21*s, 6, 11), Vector3(25*s, -3, 15), Vector3(23*s, -16, 16),
			Vector3(28*s, -26, 11)], [4, 5, 4, 0], hair)


func _waves() -> void:
	for s: int in [-1, 1]:
		for i in 4:
			var p := Vector3(s*24, 6, 9-i*9)
			lock([p, p + Vector3(5*s, -18, 3), p + Vector3(2*s, -30, 6),
				p + Vector3(9*s, -40, 8), p + Vector3(14*s, -43+i*2, 7)],
				[4, 8, 8, 6, 0], hair.lerp(highlight, 0.22*i))


func _crop() -> void:
	for s: int in [-1, 1]:
		for i in 3:
			var p := Vector3(22*s, 5-i*5, 7)
			lock([p, p + Vector3(5*s, -1, -7), p + Vector3((16-i)*s, 5-i*2, -18)],
				[3, 7, 0], hair.lerp(highlight, 0.25*i))


func _jewel(p: Vector3, size: float, color: Color) -> void:
	oval(p, Vector3(0.78, 1, 0.48)*size, GOLD, Basis.IDENTITY, 4)
	oval(p + Vector3.BACK*size*0.28, Vector3(0.55, 0.77, 0.45)*size, color, Basis.IDENTITY, 5)
	oval(p + Vector3(-0.15, 0.29, 0.62)*size, Vector3.ONE*size*0.12, PEARL, Basis.IDENTITY, 6)


func _fringe() -> void:
	for s: int in [-1, 1]:
		lock([Vector3(9*s, 19, 5), Vector3(21*s, 11, 12), Vector3(24*s, 0, 12),
			Vector3(22*s, -14, 14)], [6, 8, 5, 0], hair)
	for i in range(-2, 3):
		var p := Vector3(i*8, 14, 21-i*i)
		lock([p + Vector3(-6, 6, -10), p, p + Vector3(3, -5, 3), p + Vector3(7, -11+i%2*3, 1)],
			[4, 6.5, 5, 0], hair.lerp(highlight, (i+2)*0.15), 0.75)


func _braid(s: int, tint: Color) -> void:
	for i in 6:
		var p := Vector3(s*(25 + i%2*3), -4 - i*6, 8 + i)
		oval(p, Vector3(5.5, 7, 5), hair.lerp(highlight, 0.18 + i%2*0.4), Basis(Vector3.BACK, s*0.53))
	oval(Vector3(s*27, -37, 14), Vector3(5, 3, 5), GOLD)
	sweep([Vector3(s*27, -37, 14), Vector3(s*28, -42, 14), Vector3(s*31, -50, 11)], [3, 6, 0], tint)


func _helm(trim: Color) -> void:
	var bronze := Color("#b95e35")
	if female:
		_fringe()
		for s: int in [-1, 1]:
			lock([Vector3(0, 4, 31), Vector3(17*s, 8, 29), Vector3(30*s, 12, 14),
				Vector3(39*s, 25, -3)], [2, 4, 5, 0], trim, 0.6, Vector3.UP)
			lock([Vector3(s*22, 13, 14), Vector3(s*27, 2, 12), Vector3(s*27, -13, 10),
				Vector3(s*20, -25, 14)], [5, 7, 7, 0], bronze)
	else:
		loft(Vector3.ZERO, [[-24, 0, 0], [-20, 26, 24], [-8, 32, 28], [8, 33, 29],
			[20, 29, 26], [29, 18, 17], [34, 0, 0]], IRON, 16)
	loft(Vector3.ZERO, [[4, 33, 30], [10, 35, 32], [23, 29, 27], [32, 16, 16], [35, 0, 0]], bronze, 16)
	loft(Vector3.ZERO, [[4, 32, 29], [6, 35, 32], [9, 35, 32], [11, 33, 30]], trim, 16)
	if not female:
		oval(Vector3(0, -5, 22), Vector3(27, 14, 10), INK)
	for s: int in [-1, 1]:
		if not female:
			var tilt := Basis(Vector3.UP, s*0.26) * Basis(Vector3.BACK, s*0.23)
			oval(Vector3(s*12, -3, 31), Vector3(9, 1.9, 1.2), eyes, tilt)
			oval(Vector3(s*9, -4, 32), Vector3(4, 1.2, 1.1), PEARL, tilt)
		oval(Vector3(s*31, -2, 2), Vector3(4, 11, 11), trim)
		oval(Vector3(s*33, -2, 2), Vector3(4, 8, 8), band)
		for i in 3:
			lock([Vector3(s*24, -16+i*5, 12), Vector3(s*32, -13+i*6, -3),
				Vector3(s*(40-i), -10+i*8, -16)], [6, 7, 0], bronze.lightened(i*0.12), 0.48, Vector3.UP)
	if not female:
		loft(Vector3(0, -13, 16), [[-16, 0, 0, 10], [-11, 17, 11, 8], [0, 27, 17, 2], [6, 26, 17], [7, 23, 12]], bronze, 10)
		for i in range(-2, 3):
			var p := Vector3(i*6, -11, 35-abs(i)*1.2)
			sweep([p, p + Vector3.DOWN*4, p + Vector3.DOWN*(12-abs(i)*2)], [1, 1.65, 0], INK)
	lock([Vector3(0, 4 if female else -22, 35), Vector3(0, 5, 34), Vector3(0, 23, 27), Vector3(0, 34, 6), Vector3(0, 25, -23)],
		[0, 4, 4, 5, 1], trim)
	_jewel(Vector3(0, 10, 34), 6, gemstone)
	loft(Vector3(0, 32, -1), [[0, 9, 8], [8, 7, 7], [10, 8, 8]], trim)
	for i in 4:
		lock([Vector3(0, 38, 0), Vector3(0, 45+i*2, -12), Vector3(0, 42+i*4, -27),
			Vector3(0, 26+i*6, -43), Vector3(2, 6+i*9, -51-i*2)], [5, 9, 9, 7, 0], band.lerp(gemstone, i*0.32))


func _beret() -> void:
	_fringe()
	var tilt := Basis(Vector3.BACK, -0.19)
	loft(Vector3(0, 5, -2), [[1, 26, 25], [5, 32, 28], [11, 37, 31], [20, 33, 28],
		[25, 20, 18], [27, 0, 0]], cloth, 20, tilt)
	loft(Vector3(0, 5, -2), [[0, 29, 26], [1, 31, 27], [6, 32, 28]], edge, 18, tilt)
	oval(Vector3(4, 32, -4), Vector3(5, 3, 5), edge)
	for i in 2:
		lock([Vector3(-18, 14, 24), Vector3(-24-i*5, 23, 22), Vector3(-26-i*10, 35-i*4, 17)],
			[1, 5, 0], [IVORY, GOLD][i], 0.43)
	_jewel(Vector3(-19, 14, 24), 6, gemstone)


func _spire() -> void:
	_fringe()
	var tilt := Basis(Vector3.RIGHT, -0.13)
	loft(Vector3(0, 11, -2), [[-3, 8, 7], [-2, 47, 41], [0, 50, 43], [3, 46, 40],
		[6, 30, 27], [12, 27, 25], [24, 20, 18], [37, 12, 11, -5],
		[45, 8, 8, -17], [43, 5, 5, -29], [36, 0, 0, -41]], cloth, 24, tilt)
	loft(Vector3(0, 11, -2), [[-1, 49, 42], [0, 51, 44], [1.5, 50, 43]], GOLD, 24, tilt)
	loft(Vector3(0, 11, -2), [[5, 32, 28], [11, 29, 26], [14, 28, 25]], band, 22, tilt)
	for i in 7:
		var a := 0.55*i - 1.65
		var p := Vector3(sin(a)*23, 33+4*sin(4*a), cos(a)*20 - 5)
		oval(p, Vector3(1.7, 3.4, 1.7), GOLD, Basis.IDENTITY, 4)
	_jewel(Vector3(0, 23, 25), 8, gemstone)
	rod(Vector3(0, 41, -45), Vector3(0, 32, -45), 1, GOLD)
	oval(Vector3(0, 30, -45), Vector3(4, 5, 4), GOLD)


func _mitre() -> void:
	_fringe()
	loft(Vector3.ZERO, [[5, 29, 26], [15, 32, 27], [33, 28, 22], [42, 15, 16], [55, 0, 0]], cloth, 12)
	for s: int in [-1, 1]:
		lock([Vector3(s*24, 21, -6), Vector3(s*29, 3, -6), Vector3(s*32, -20, -12),
			Vector3(s*25, -51, -21)], [8, 7, 8, 2], edge, 0.38)
		sweep([Vector3(0, 7, 28), Vector3(s*14, 14, 25), Vector3(s*23, 26, 17),
			Vector3(s*29, 48, 3)], [4, 5, 5, 0], GOLD, 0.62)
	hoop(Vector3(0, 27, 23), 10, 2, GOLD)
	_jewel(Vector3(0, 27, 24), 7, edge)
	rod(Vector3(0, 37, 20), Vector3(0, 53, 4), 2, GOLD)


func _goggles() -> void:
	_fringe()
	for s: int in [-1, 1]:
		if female:
			_braid(s, hair)
			oval(Vector3(s*22, 14, -15), Vector3(14, 15, 13), hair)
		else:
			for i in 3:
				lock([Vector3(7*s, 15, 0), Vector3(12*s, 24, i*8-8), Vector3((16-i*8)*s, 34+i*2, i*7-9)],
					[4, 8, 0], hair.lerp(highlight, i*0.33))
	loft(Vector3.ZERO, [[7, 29, 27], [10, 31, 28], [17, 30, 28], [22, 26, 24]], edge, 18)
	rod(Vector3(-15, 12, 27), Vector3(15, 12, 27), 3, GOLD)
	for s: int in [-1, 1]:
		var p := Vector3(s*13, 13, 25)
		var turn := Basis(Vector3.UP, s*0.36)
		oval(p, Vector3(13, 13, 6), INK, turn)
		hoop(p + turn.z*4, 10, 2.4, GOLD, turn)
		oval(p + turn.z*4, Vector3(9, 9, 4), Color("#177586"), turn)
		oval(p + turn*Vector3(-3, 3, 7), Vector3(4, 2, 1.4), Color("#a4fff3"), turn * Basis(Vector3.BACK, 0.8))


func _hood() -> void:
	_fringe()
	loft(Vector3(0, 3, -9), [[-30, 15, 14], [-18, 30, 21], [3, 34, 27],
		[19, 30, 29], [30, 19, 24, -5], [33, 0, 0, -40]], cloth, 18)
	for s: int in [-1, 1]:
		lock([Vector3(0, 10, 28), Vector3(20*s, 13, 22), Vector3(29*s, 2, 11),
			Vector3(30*s, -18, 4), Vector3(21*s, -31, 2)], [4, 6, 6, 7, 3], edge)
	for i in 2:
		var a := Vector3(24, 6, 13)
		var b := Vector3(46-i*12, 37+i*11, -17)
		lock([a, a.lerp(b, 0.52) + Vector3.UP*5, b], [1, 7, 0], [gemstone, IVORY][i], 0.42)
		rod(a, b, 0.9, GOLD)
	_jewel(Vector3(25, 8, 17), 6, gemstone)


func _topknot() -> void:
	if female:
		for i in 6:
			var a := i*TAU/6
			oval(Vector3(7*cos(a), 32, -10+7*sin(a)), Vector3(9, 12, 9), hair.lerp(highlight, 0.15*i))
		oval(Vector3(0, 26, -11), Vector3(17, 4, 16), GOLD)
		rod(Vector3(-26, 28, -7), Vector3(24, 35, -12), 1.7, GOLD)
		_jewel(Vector3(-26, 28, -7), 5, gemstone)
	else:
		for i in range(-3, 4):
			var p := Vector3(i*4, 24, -11)
			lock([p, p + Vector3(0, 14, -3), p + Vector3(i*3, 16, -19),
				p + Vector3(i*5, -5, -30), p + Vector3(i*5, -26+i, -28)],
				[4, 8, 9, 8, 0], hair.lerp(highlight, abs(i)*0.22))
		oval(Vector3(0, 29, -10), Vector3(19, 6, 15), GOLD)
	for i in range(-2, 3):
		lock([Vector3(i*9, 7, 19-abs(i)*4), Vector3(i*9, 18, 14),
			Vector3(i*7, 25, 0), Vector3(i*5, 26, -10)], [4, 7, 7, 2], hair.lerp(highlight, 0.28))
	loft(Vector3.ZERO, [[2, 27, 25], [4, 29, 27], [11, 30, 27], [13, 26, 24]], cloth, 20)
	for s: int in [-1, 1]:
		hoop(Vector3(28*s, -17, 7), 5, 1.4, GOLD)
		for i in 2:
			rod(Vector3(13*s, -15-i*3, 20), Vector3(22*s, -10-i*3, 13), 1.2, IVORY)
	_jewel(Vector3(0, 7, 27), 5, INK)


func _lily() -> void:
	_fringe()
	loft(Vector3(0, 0, -11), [[-46, 14, 7, -17], [-29, 28, 10, -10],
		[0, 32, 23], [21, 26, 24], [31, 0, 0]], cloth, 18)
	for s: int in [-1, 1]:
		if female:
			_braid(s, PEARL)
		lock([Vector3(0, 10, 27), Vector3(18*s, 14, 23), Vector3(29*s, 7, 12),
			Vector3(31*s, -8, -5)], [3, 5, 6, 4], edge)
		for i in 3:
			lock([Vector3(19*s, 7, 15-i*10), Vector3(28*s, 15+i*3, 11-i*10),
				Vector3((41-i*6)*s, 31+i*4, 5-i*11)], [4, 10, 0], PEARL.lerp(edge, i*0.13), 0.58)
	for i in range(-1, 2):
		lock([Vector3(0, 11, 22), Vector3(i*11, 24, 22), Vector3(i*21, 42-abs(i)*9, 9)],
			[4, 10, 0], PEARL, 0.62)
	_jewel(Vector3(0, 12, 28), 8, gemstone)


func _dial() -> void:
	_fringe()
	for i in 3:
		oval(Vector3(0, 13 + 5*i, -2), Vector3(32-i, 12, 29), cloth.lightened(0.09*i),
			Basis(Vector3.BACK, -0.3 if i%2 else 0.3), 18)
	var turn := Basis(Vector3.BACK, -0.26)
	loft(Vector3(0, 19, -2), [[-7, 26, 24], [-5, 34, 31], [3, 34, 31], [5, 26, 24]], edge, 24, turn)
	loft(Vector3(0, 19, -2), [[2, 34.5, 31.5], [3, 34.5, 31.5]], GOLD, 24, turn)
	var p := Vector3(-6, 19, 29)
	oval(p, Vector3(17, 17, 4), edge)
	hoop(p + Vector3.BACK*4, 15, 2.4, GOLD)
	for i in 12:
		var v := Vector3(sin(i*PI/6), cos(i*PI/6), 0)
		rod(p + v*10 + Vector3.BACK*5, p + v*14 + Vector3.BACK*5, 1.0, IVORY, 5)
	rod(p + Vector3(-6, 6, 6), p + Vector3(0, 0, 6), 1.4, GOLD)
	rod(p + Vector3(9, 6, 6), p + Vector3(0, 0, 6), 1.1, GOLD)
	_jewel(p + Vector3.BACK*6, 4, gemstone)
	hoop(Vector3(0, 22, -7), 34, 1.8, GOLD, Basis(Vector3.BACK, 0.61) * Basis(Vector3.RIGHT, 0.9), 32)
	for s: int in [-1, 1]:
		rod(Vector3(29*s, 7, 11), Vector3(30*s, -15, 12), 1.4, GOLD)
		_jewel(Vector3(30*s, -19, 12), 6, JADE)


func _grove() -> void:
	_fringe()
	if female:
		_braid(-1, edge)
	for s: int in [-1, 1]:
		lock([Vector3(21*s, -6, 3), Vector3(32*s, -2, 4), Vector3(44*s, 7, 1),
			Vector3(55*s, 16, -7)], [6, 10, 6, 0], skin, 0.43, Vector3.UP)
		lock([Vector3(26*s, -5, 8), Vector3(36*s, 1, 7), Vector3(50*s, 12, -2)],
			[1, 5, 0], Color("#b65145"), 0.45, Vector3.UP)
		hoop(Vector3(35*s, -8, 6), 4, 1.3, GOLD)
		for i in 4:
			var a := Vector3(i*s*7, 9+i*2, 24-i*4)
			lock([a, a + Vector3(s*6, 10, -3), a + Vector3(s*10, 22, -14)],
				[2, 8, 0], edge.lerp(cloth, i*0.29), 0.48)
			rod(a, a + Vector3(s*7, 14, -3), 0.95, GOLD)
	if female:
		_grove_hair()
	_jewel(Vector3(0, 11, 26), 7, gemstone)


func _grove_hair() -> void:
	for i in range(-2, 3):
		lock([Vector3(i*6, 17, -8), Vector3(i*11, 4, -22), Vector3(i*10, -25, -29),
			Vector3(i*12, -53+i*i*4, -19)], [5, 9, 9, 0], hair.lerp(highlight, 0.18*abs(i)))


func _widow() -> void:
	lock([Vector3(0, 3, 23), Vector3(0, 17, 18), Vector3(0, 23, 2),
		Vector3(0, 23, -13), Vector3(0, 13, -33)], [1, 10, 16, 16, 0], hair)
	for s: int in [-1, 1]:
		for i in 4:
			lock([Vector3(0, 2+i*3, 23), Vector3(s*12, 13+i*3, 21),
				Vector3(s*22, 16+i*3, 7), Vector3(s*26, 9+i*6, -16),
				Vector3(s*(30+i*2), 13+i*7, -32)], [1, 7, 10, 8, 0], hair.lerp(highlight, i*0.15))
		lock([Vector3(20*s, 16, 10), Vector3(24*s, 2, 13), Vector3(19*s, -17, 15)], [5, 6, 0], hair)
		lock([Vector3(2*s, 7, 26), Vector3(12*s, 18, 24), Vector3(28*s, 25, -8)], [0, 3, 0], band)
		sweep([Vector3(s*6, -18, 20), Vector3(s*6, -20, 21), Vector3(s*5, -26, 20)], [1, 2, 0], PEARL)
		_jewel(Vector3(s*28, -16, 9), 4, gemstone)


func _patches() -> void:
	for i in range(-3, 3):
		var a := Vector3(i*7, 17-abs(i)*2, 5)
		lock([a, a + Vector3(1, 8, 6), a + Vector3(6, 9, -4), a + Vector3(10, 14+i*3, -17)],
			[5, 8, 6, 0], hair.lerp(highlight, (i+3)*0.13))
	oval(Vector3(-11, -7, 23), Vector3(8, 7.5, 3), Color("#494252"), Basis(Vector3.UP, -0.37))
	oval(Vector3(-11, -6, 25), Vector3(5.7, 5.7, 2.7), Color("#d7ff8b"), Basis(Vector3.UP, -0.37))
	rod(Vector3(0, 6, 25), Vector3(19, 13, 15), 1.1, band)
	for i in 4:
		var p := Vector3(2+i*5, 7+i*2, 25-i*2.5)
		rod(p + Vector3(1, -3, 0), p + Vector3(-1, 3, 0), 0.85, INK)
	for i in 3:
		rod(Vector3(9+i*2, -13, 22-i), Vector3(13+i*2, -17, 18-i), 1, Color("#426448"))
