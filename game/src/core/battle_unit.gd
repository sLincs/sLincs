@tool
class_name BattleUnit
extends RefCounted
## One unit's live state during a battle. Built from data/units.json + its job + equipment.

const GROWTH_PER_LEVEL := 0.08  # base stats grow 8% per level above 1
const STATS: PackedStringArray = ["atk", "def", "mag", "res", "spd"]

var id := ""  # unique in this battle, e.g. "brigand_2"
var data_id := ""  # key in data/units.json
var display_name := ""
var team := "enemy"
var job := ""
var level := 1
var max_hp := 1
var hp := 1
var max_mp := 0
var mp := 0
var atk := 0
var def := 0
var mag := 0
var res := 0
var spd := 1
var move := 3
var jump := 1
var abilities := PackedStringArray()
var cell := Vector2i.ZERO
var facing := Vector2i(0, 1)
var ct := 0  # charge time; acts at TurnQueue.READY
var order := 0  # tie-breaker for equal charge time


static func from_data(db: GameData, unit_id: String, instance_id: String = "") -> BattleUnit:
	var u := BattleUnit.new()
	var rec := db.get_record("units", unit_id)
	var job_rec := db.get_record("jobs", str(rec.get("job", "")))
	u.data_id = unit_id
	u.id = instance_id if instance_id != "" else unit_id
	u.display_name = str(rec.get("name", unit_id))
	u.team = str(rec.get("team", "enemy"))
	u.job = str(rec.get("job", ""))
	u.level = maxi(1, int(rec.get("level", 1)))
	var mult := 1.0 + GROWTH_PER_LEVEL * (u.level - 1)
	u.max_hp = maxi(1, roundi(float(job_rec.get("hp", 10)) * mult))
	u.max_mp = maxi(0, roundi(float(job_rec.get("mp", 0)) * mult))
	for s in STATS:
		u.set(s, roundi(float(job_rec.get(s, 1)) * mult))
	u.move = int(job_rec.get("move", 3))
	u.jump = int(job_rec.get("jump", 1))
	for item_id in rec.get("equipment", []):
		var item := db.get_record("items", str(item_id))
		for s in STATS:
			u.set(s, int(u.get(s)) + int(item.get(s, 0)))
	u.spd = maxi(1, u.spd)
	u.abilities = PackedStringArray(job_rec.get("abilities", []))
	u.hp = u.max_hp
	u.mp = u.max_mp
	return u


func is_alive() -> bool:
	return hp > 0


func is_enemy_of(other: BattleUnit) -> bool:
	return team != other.team
