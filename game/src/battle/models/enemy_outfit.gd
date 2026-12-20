extends "res://src/battle/models/outfit.gd"
## Human-scale opponents share the party's joints and equipment slots.
## The red lozenge and brass settings repeat across the rival uniforms.

const EnemyHead := preload("res://src/battle/models/enemy_heads.gd")
const RUBY := Color("#ee3545")
const INK := Color("#241d39")
const ROBES := ["wizard", "priest", "time_caster", "white_mage"]
# Complexion, hair, iris, uniform, facing, crown height in model coordinates.
const LOOKS := {
	"enemy_knight": ["b7653f", "412238", "ff9d39", "882042", "282844", 172],
	"enemy_squire": ["ed925b", "513028", "578085", "b7313e", "ffe1a2", 153],
	"enemy_chemist": ["af5638", "38234c", "f69427", "e8992e", "3d2958", 150],
	"enemy_fletcher": ["bb7351", "eb7735", "739c48", "21544a", "9cbd53", 165],
	"enemy_brawler": ["854332", "9c251b", "ff9c2c", "d7352b", "27253c", 161],
	"enemy_wizard": ["9a5545", "e5bb99", "ff9546", "462681", "e6a440", 174],
	"enemy_priest": ["edab77", "39304e", "89adc4", "f6d398", "891c42", 170],
	"enemy_time_caster": ["7f4135", "eae0ed", "7febc6", "13646c", "392551", 168],
	"enemy_white_mage": ["ffd099", "ec8c96", "277d95", "fff8df", "39a2a1", 158],
	"elf": ["cc7948", "b9ebae", "2e976e", "1e725f", "c1d946", 156],
	"vampire": ["c2afda", "211735", "f31645", "301a49", "b0153d", 157],
	"zombie": ["95ab63", "35534b", "e8c02f", "595069", "b87535", 148],
}


func _fit(db: GameData, u: BattleUnit) -> void:
	super._fit(db, u)
	if job in LOOKS:
		id = job
	palette = LOOKS[id]
	skin = Color(palette[0])
	cloth = Color(palette[3])
	edge = Color(palette[4])


func _sculpt_head() -> ArrayMesh:
	var head := EnemyHead.new()
	head.cloth = cloth
	head.edge = edge
	head.stern = id not in ["enemy_squire", "enemy_chemist", "enemy_white_mage", "elf"]
	return head.sculpt(id, skin, Color(palette[1]), Color(palette[2]), gear.get("head", ""), trim.get("head", GOLD))


func _waist(body: Color, binding: Color) -> void:
	if job in ROBES:
		# Split skirts leave space for the forward boot.
		for i in range(1, 12):
			var a := TAU * i/12
			var v := Vector3(sin(a), 0, cos(a))
			var end := v*25 + Vector3(0, 14+6*cos(a), -3)
			sweep([Vector3.UP*57 + v*12, Vector3.UP*39 + v*17, end + Vector3.UP*4, end],
				[4, 8, 9, 6], cloth.darkened(0.11*(i%2)), 0.44, v.cross(Vector3.UP))
			rod(end + v*3 + v.cross(Vector3.UP)*7, end + v*3 - v.cross(Vector3.UP)*7, 1.8, edge)
	if job in ["knight", "priest", "time_caster", "vampire", "squire"]:
		sweep([Vector3(0, 57, 13), Vector3(0, 44, 19), Vector3(0, 28, 23), Vector3(0, 23, 24)],
			[8, 9, 8, 0], edge if job in ROBES else cloth, 0.27)
		oval(Vector3(0, 34, 24), Vector3(3, 6, 1), GOLD, Basis.IDENTITY, 4)
	if job in ["elf", "zombie", "fletcher"]:
		for i in 11:
			var a := TAU * i/11
			var v := Vector3(sin(a), 0, cos(a))
			sweep([Vector3.UP*55 + v*16, Vector3.UP*45 + v*21, Vector3.UP*(29+i%3*4) + v*26],
				[4, 8, 0], cloth.lerp(edge, 0.36*(i%2)), 0.36, v.cross(Vector3.UP))
	super._waist(body, binding)


func _torso() -> void:
	super._torso()
	match job:
		"chemist":
			rod(Vector3(-14, 62, 12), Vector3(12, 86, 14), 4, BOOT)
			rod(Vector3(-12, 68, -18), Vector3(12, 68, -18), 11, LEATHER)
			for i in 3:
				_vial(Vector3(12-i*10, 55+i%2*3, 18), [RUBY, Color("#42ffd1"), Color("#995af9")][i])
				_vial(Vector3(-11+i*11, 80, -25), [GOLD, RUBY, TEAL][i])
		"fletcher":
			rod(Vector3(-15, 87, 11), Vector3(12, 60, 13), 3.5, LEATHER)
			rod(Vector3(-12, 51, -18), Vector3(24, 90, -21), 10, BOOT)
			rod(Vector3(17, 83, -21), Vector3(24, 90, -21), 11, GOLD)
			for i in 4:
				var p := Vector3(37+i*2, 99+i*4, -27+i*4)
				rod(Vector3(17, 85, -21), p, 1, LINEN)
				sweep([p-Vector3(7, 8, 0), p, p+Vector3(5, 7, 0)], [1, 4, 0], RUBY if i%2 else LINEN, 0.4, Vector3.UP)
		"vampire", "knight":
			var vampire := job == "vampire"
			var tint := edge if vampire else cloth
			for s: int in [-1, 1]:
				sweep([Vector3(s*8, 87, -5), Vector3(s*16, 65, -17), Vector3(s*18, 28, -28), Vector3(s*29, 7, -38)],
					[9, 18, 20, 1], tint.darkened(0.26), 0.35)
				if vampire:
					sweep([Vector3(s*6, 82, 1), Vector3(s*24, 91, -5), Vector3(s*39, 110, -11)],
						[9, 16, 0], edge, 0.44)
					rod(Vector3(s*9, 81, 14), Vector3(s*39, 110, -9), 2, GOLD)
					for i in 3:
						rod(Vector3(-5, 66+4*i, 15), Vector3(5, 66+4*i, 15), 0.95, GOLD)
		"elf":
			for i in 9:
				var v := Vector3(sin(TAU*i/9), 0, cos(TAU*i/9))
				sweep([Vector3.UP*90+v*9, Vector3.UP*85+v*20, Vector3.UP*72+v*32],
					[6, 9, 0], edge.lerp(cloth, 0.5*(i%2)), 0.36, v.cross(Vector3.UP))
		"zombie":
			for i in 4:
				var a := Vector3(-8+i*4, 80, 15)
				rod(a, a + Vector3(3, -9, 0), 1.2, INK)
			oval(Vector3(11, 68, 11), Vector3(6, 7, 3), edge, Basis.IDENTITY, 5)
			rod(Vector3(9, 65, 14), Vector3(13, 70, 14), 0.9, LINEN)
		"brawler":
			for i in 5:
				rod(Vector3(-16, 66+i*4, 9), Vector3(13, 62+i*4, 13), 2.4, LINEN.darkened(0.08*(i%2)))
		_:
			for s: int in [-1, 1]:
				var p := Vector3(14*s, 88, 11)
				sweep([p, Vector3(s*10, 79, 15), Vector3(s*7, 65, 14)],
					[4, 4, 2], edge, 0.48)
				rod(p + Vector3.RIGHT*s*2, Vector3(s*9, 65, 15), 1, GOLD)
	oval(Vector3(0, 82, 19), Vector3(5.4, 7, 2), GOLD, Basis.IDENTITY, 4)
	oval(Vector3(0, 82, 20), Vector3(3.7, 5, 2.4), RUBY, Basis.IDENTITY, 4)
	_part("Insignia", "Torso", parts.Torso.pivot)


func _vial(p: Vector3, dye: Color) -> void:
	loft(p, [[-7, 0, 0], [-6, 4, 4], [-1, 5, 5], [3, 4, 4], [5, 2.4, 2.4], [7, 2.4, 2.4]], dye)
	rod(p+Vector3.UP*5, p+Vector3.UP*7, 3.3, GOLD)
	rod(p+Vector3.UP*7, p+Vector3.UP*10, 2.5, LEATHER)
	oval(p+Vector3(-2, 1, 4), Vector3(1, 2, 0.8), SILVER)


func _arm(s: int, suffix: String) -> void:
	if job not in ["brawler", "zombie"]:
		super._arm(s, suffix)
		return
	var elbow := ELBOW * Vector3(-s, 1, 1)
	var hand := GRIP * Vector3(-s, 1, 1)
	var shoulder := Vector3(18*s, 81, 0)
	oval(shoulder, Vector3(11, 11, 11), cloth)
	rod(shoulder, elbow, 8, skin)
	rod(shoulder.lerp(elbow, 0.2), shoulder.lerp(elbow, 0.55), 11, edge)
	_part("Arm"+suffix, "Torso", shoulder)
	rod(elbow + Vector3.UP*4, hand, 7, skin)
	var wrapped := job == "brawler"
	for i in (5 if wrapped else 2):
		rod(elbow.lerp(hand, 0.19*i), elbow.lerp(hand, 0.19*i+0.23), 8+i*0.54, LINEN.darkened((i%2)*0.14))
	oval(hand, Vector3(10, 11, 11) if wrapped else Vector3(7, 8, 8), edge if wrapped else skin)
	for i in range(-1, 3):
		var p := hand + Vector3(0, i*4-2, 7)
		if wrapped:
			oval(p, Vector3(8, 3, 4), cloth)
		else:
			sweep([p, p+Vector3(0, -5, 2), p+Vector3(-s*4, -9, -2)], [2, 2.4, 0], skin)
	oval(hand+Vector3(-s*6, 4, 3), Vector3(5, 5, 5), cloth if wrapped else skin)
	_part("Hand"+suffix, "Arm"+suffix, elbow)


func _weapon() -> void:
	if weapon == "staff":
		var tip := Vector3(-45, 113, 8)
		rod(Vector3(-15, 5, 7), GRIP, 2.4, BOOT)
		rod(GRIP, tip, 2.7, BOOT)
		rod(tip+Vector3(5, -21, 0), tip+Vector3(2, -10, 0), 3.7, GOLD)
		match job:
			"time_caster":
				for s: int in [-1, 1]:
					rod(tip+Vector3(-10, 13*s, 0), tip+Vector3(10, 13*s, 0), 2.7, GOLD)
					rod(tip+Vector3(s*9, -13, 0), tip+Vector3(s*9, 13, 0), 1.1, GOLD)
				loft(tip, [[-12, 6, 5], [-9, 7, 6], [0, 1, 1], [8, 7, 6], [12, 6, 5]], Color("#66ddce"), 8)
			"priest":
				hoop(tip, 11, 2.5, GOLD)
				for i in 8:
					var v := Vector3(cos(i*TAU/8), sin(i*TAU/8), 0)
					sweep([tip+v*10, tip+v*13, tip+v*18], [1, 3, 0], GOLD, 1.0, Vector3.BACK)
				oval(tip, Vector3(5, 9, 5), RUBY, Basis.IDENTITY, 4)
			"white_mage":
				for i in 6:
					var v := Vector3(cos(i*TAU/6), 0, sin(i*TAU/6))
					sweep([tip-Vector3.UP*12, tip+v*9, tip+v*14+Vector3.UP*11], [3, 7, 0], cloth, 0.56, v.cross(Vector3.UP))
				oval(tip+Vector3.UP*6, Vector3(6, 11, 6), edge, Basis.IDENTITY, 6)
			_:
				oval(tip, Vector3(9, 17, 9), Color("#df67ff"), Basis.IDENTITY, 5)
				hoop(tip, 14, 1.7, GOLD, Basis(Vector3.BACK, 0.4)*Basis(Vector3.RIGHT, 0.59))
				hoop(tip, 13, 1.6, GOLD, Basis(Vector3.BACK, -0.4)*Basis(Vector3.RIGHT, -0.59))
	elif weapon == "gun":
		rod(GRIP-Vector3.UP*8, GRIP+Vector3.UP*10, 3.9, BOOT)
		var p := GRIP+Vector3.UP*9
		rod(p-Vector3.BACK*7, p+Vector3.BACK*26, 4.4, INK)
		rod(p+Vector3.BACK*19, p+Vector3.BACK*27, 5.5, GOLD)
		oval(p+Vector3.BACK*27, Vector3(3.4, 3.4, 1), INK)
		oval(p+Vector3.BACK*6, Vector3(6, 6, 7), LEATHER)
		_vial(p+Vector3.UP*7, Color("#54dbd6"))
	elif job == "knight" and weapon == "long_sword":
		var hilt := GRIP + Vector3(-2, 1, 9)
		rod(GRIP-Vector3.BACK*11, hilt, 3, BOOT)
		rod(hilt-Vector3.UP*12, hilt+Vector3.UP*12, 3.1, GOLD)
		var tip := hilt + Vector3(-9, 4, 57)
		sweep([hilt, hilt.lerp(tip, 0.1), hilt.lerp(tip, 0.78), tip], [4, 8, 6, 0], Color("#f5ab62"), 0.32, Vector3.UP, 4)
		rod(hilt, hilt.lerp(tip, 0.8), 1.7, SILVER)
	else:
		super._weapon()
		return
	_part("Weapon", "HandR", GRIP)
	parts.Weapon.upright = weapon == "staff"


func _shield() -> void:
	var tilt := Basis(Vector3.UP, 0.65)
	var grip := Vector3(28, 54, 9)
	for i in 3:
		var p := grip + tilt.z * (6 + i*2)
		var r := 24-i*3
		loft(p, [[-31+i*3, 0, 0], [-14, r-2, 6], [20-i*2, r, 6], [26-i*2, r-4, 6], [30-i*2, 0, 0]],
			[BOOT, GOLD, cloth][i], 8, tilt)
	var center := grip + tilt.z*17
	for s: int in [-1, 1]:
		for i in 2:
			rod(center + Vector3.UP*(i*8-6), center + tilt*Vector3(s*14, i*8+3, -2), 2, GOLD)
	oval(center, Vector3(6, 15, 3), GOLD, tilt, 4)
	oval(center + tilt.z*2, Vector3(4, 10, 3), INK, tilt, 4)
	_part("Shield", "HandL", grip)
