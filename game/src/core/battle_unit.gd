@tool
class_name BattleUnit
extends RefCounted
## One unit's live state during a battle. Built from data/units.json + its job + equipment.

const GROWTH_PER_LEVEL := 0.08  # base stats grow 8% per level above 1
const SPD_GROWTH_PER_LEVEL := 0.02  # speed grows slower, so high levels don't take every turn
const KO_TURNS := 5  # countdown shown when knocked out; it ticks after each of the unit's turns
const STATS: PackedStringArray = ["atk", "def", "mag", "res", "spd", "acc", "eva"]
const FLAT_STATS: PackedStringArray = ["acc", "eva"]  # percentage points: no growth with level

enum State { ACTIVE, KO, PERISHED, FLED }

var id := ""  # unique in this battle, e.g. "brigand_2"
var data_id := ""  # key in data/units.json
var display_name := ""
var team := "enemy"
var gender := "none"  # Monsters have none. Enemy characters roll once on entry.
var job := ""
var level := 1
var job_level := 1  # unlocks abilities independently of character stats and item level
var max_hp := 1
var hp := 1
var max_mp := 0
var mp := 0
var atk := 0
var def := 0
var mag := 0
var res := 0
var spd := 1
var acc := 0  # accuracy: cancels a target's evade, point for point (Combat.dodge_chance)
var eva := 0  # evade: adds to the dodge chance of attacks that can be dodged
var move := 3
var jump := 1
var move_pattern := "free"  # free, line (one cardinal direction), or fly (direct to landing)
var attack := "strike"  # ability behind the Attack command: the held weapon's, else the job's
var job_attack := "strike"  # the job's own Attack, used without a weapon that has one
var skills := PackedStringArray()  # learned job abilities, including passives
var abilities := PackedStringArray()  # attack + active skills the unit can use in combat
var equipment := PackedStringArray()
var special := false  # can't be swapped out; perishing ends the game
var ai_controlled := false  # a player-side unit the AI plays
var undead := false  # from the job; the "undead" battle effect does the same (is_undead)
var state := State.ACTIVE
var ko_turns := 0  # turns left before a knocked-out unit perishes
var status_effects: Dictionary[String, bool] = {}  # temporary battle effects, keyed by id
var guarding: bool:  # shield raised until this unit's next turn
	get:
		return status_effects.get("guard", false)
	set(value):
		if value:
			status_effects["guard"] = true
		else:
			status_effects.erase("guard")
var statuses: Dictionary[String, int] = {}  # status id -> own turns left (see STATUSES)
var taunted_by := ""  # battle instance ID, never the shared unit template
var cell := Vector2i.ZERO
var facing := Vector2i(0, 1)
var ct := 0  # charge time; acts at TurnQueue.READY
var order := 0  # tie-breaker for equal charge time
var base := {}  # stats before equipment, for refresh_stats()


## Timed battle statuses from abilities (`status`, `status_chance`, `status_turns`). Each lasts that
## many of the unit's own turns. Taunt ticks at turn end, the others at turn start.
##   haste   SPD × 1.5             slow    SPD × 0.5 (each cancels the other)
##   protect physical damage × 2/3  shell   magical damage × 2/3
##   ward    no new harmful status
##   sleep   skips its turns; damage wakes it
##   stop    skips its turns; nothing wakes it early
##   charm   fights for the other side, played by the AI; damage breaks it
##   taunt   can attack only the caster until the end of the last affected turn
const STATUSES := ["haste", "slow", "protect", "shell", "ward", "sleep", "stop", "charm", "taunt"]
const HARMFUL_STATUSES := ["slow", "sleep", "stop", "charm", "taunt"]
const STATUS_SPD := {"haste": 1.5, "slow": 0.5}


static func from_data(db: GameData, unit_id: String, instance_id: String = "") -> BattleUnit:
	return from_record(db, db.get_record("units", unit_id), unit_id, instance_id)


## A unit from a record shaped like data/units.json, such as a party member's current job, level
## and gear (Party.unit_record). Stats grow with level, then gear adds flat bonuses.
static func from_record(db: GameData, rec: Dictionary, unit_id: String, instance_id: String = "") -> BattleUnit:
	var u := BattleUnit.new()
	var job_rec := db.get_record("jobs", str(rec.get("job", "")))
	u.data_id = unit_id
	u.id = instance_id if instance_id != "" else unit_id
	u.display_name = str(rec.get("name", unit_id))
	u.team = str(rec.get("team", "enemy"))
	u.gender = str(rec.get("gender", "none"))
	u.job = str(rec.get("job", ""))
	u.level = maxi(1, int(rec.get("level", 1)))
	u.job_level = maxi(1, int(rec.get("job_level", u.level)))
	u.special = bool(rec.get("special", false))
	u.ai_controlled = bool(rec.get("ai_controlled", false))
	var mult := 1.0 + GROWTH_PER_LEVEL * (u.level - 1)
	u.max_hp = maxi(1, roundi(float(job_rec.get("hp", 10)) * mult))
	u.max_mp = maxi(0, roundi(float(job_rec.get("mp", 0)) * mult))
	for s in STATS:
		var m := 1.0 + SPD_GROWTH_PER_LEVEL * (u.level - 1) if s == "spd" else mult
		if s in FLAT_STATS:
			u.base[s] = int(job_rec.get(s, 0))
		else:
			u.base[s] = roundi(float(job_rec.get(s, 1)) * m)
	u.move = int(job_rec.get("move", 3))
	u.jump = int(job_rec.get("jump", 1))
	u.move_pattern = str(job_rec.get("move_pattern", "free"))
	u.undead = bool(job_rec.get("undead", false))
	u.job_attack = str(job_rec.get("attack", "strike"))
	u.skills = learned_skills(db, u.job, u.job_level)
	u.equipment = PackedStringArray(rec.get("equipment", []))
	u.refresh_stats(db)
	u.hp = u.max_hp
	u.mp = u.max_mp
	return u


static func learned_skills(db: GameData, job_id: String, at_job_level: int) -> PackedStringArray:
	var learned := PackedStringArray()
	for id in db.get_record("jobs", job_id).get("abilities", []):
		var ability := db.get_record("abilities", str(id))
		if not ability.is_empty() and int(ability.get("unlock_level", 1)) <= at_job_level and not id in learned:
			learned.append(str(id))
	return learned


## Base stats plus every equipped item, and the Attack the held weapon gives. Call after
## equipment changes.
func refresh_stats(db: GameData) -> void:
	for s in STATS:
		var total := int(base.get(s, get(s)))
		for item_id in equipment:
			total += int(db.get_record("items", item_id).get(s, 0))
		set(s, total)
	for id: String in STATUS_SPD:
		if statuses.has(id):
			spd = roundi(spd * float(STATUS_SPD[id]))
	spd = maxi(1, spd)
	attack = job_attack
	for item_id in equipment:
		var item := db.get_record("items", item_id)
		if item.get("slot") == "weapon" and str(item.get("attack", "")) != "":
			attack = str(item.attack)
	abilities = PackedStringArray([attack])
	for s in skills:
		if not abilities.has(s) and db.get_record("abilities", s).get("kind") != "passive":
			abilities.append(s)


## Both hands busy: a two-handed weapon, a shield, or a weapon in each hand.
func hands_full(db: GameData) -> bool:
	var weapons := 0
	for item_id in equipment:
		var item := db.get_record("items", item_id)
		if item.get("slot") == "shield" or str(item.get("weapon_class", "")) in GameData.TWO_HANDED:
			return true
		if item.get("slot") == "weapon":
			weapons += 1
	return weapons >= 2


## Abilities learned for a command menu or the roster's passive list.
func menu_abilities(db: GameData, menu: String) -> PackedStringArray:
	var out := PackedStringArray()
	for ability_id in skills:
		if str(db.get_record("abilities", ability_id).get("menu", "skill")) == menu:
			out.append(ability_id)
	return out


## The learned passive that unlocks a battle command ("item" or "throw"), or "" if none is learned.
func command_ability(db: GameData, command: String) -> String:
	for ability_id in skills:
		if str(db.get_record("abilities", ability_id).get("command", "")) == command:
			return ability_id
	return ""


## Undead by nature (the job) or under the "undead" battle effect.
func is_undead() -> bool:
	return undead or status_effects.get("undead", false)


## Standing and able to act.
func is_alive() -> bool:
	return state == State.ACTIVE and hp > 0


## Knocked out: lying on the field, counting down until revived or perished.
func is_down() -> bool:
	return state == State.KO


## Still on the battlefield (standing or knocked out).
func on_field() -> bool:
	return state == State.ACTIVE or state == State.KO


func is_enemy_of(other: BattleUnit) -> bool:
	return side() != other.side()


## The team u fights for right now: its own, or the other one while charmed.
func side() -> String:
	if statuses.has("charm"):
		return "enemy" if team == "player" else "player"
	return team


## Asleep or stopped: its turns pass without acting.
func skips_turns() -> bool:
	return statuses.has("sleep") or statuses.has("stop")


## Puts status on for turns of the unit's own turns. Haste and Slow cancel each other. Returns false
## when Ward keeps a harmful status off.
func add_status(db: GameData, status: String, turns: int, source_id: String = "") -> bool:
	if status in HARMFUL_STATUSES and statuses.has("ward"):
		return false
	if status == "taunt":
		if source_id == "":
			return false
		taunted_by = source_id
	var opposite := {"haste": "slow", "slow": "haste"}
	statuses.erase(opposite.get(status, ""))
	statuses[status] = maxi(1, turns)
	refresh_stats(db)
	return true


## Start of turn. Taunt needs to stay active during the last action.
func tick_statuses(db: GameData) -> void:
	for id: String in statuses.keys():
		if id == "taunt":
			continue
		statuses[id] -= 1
		if statuses[id] <= 0:
			statuses.erase(id)
	refresh_stats(db)


func clear_taunt() -> void:
	statuses.erase("taunt")
	taunted_by = ""


## Damage wakes a sleeper and breaks a charm.
func shake_off(db: GameData) -> void:
	if statuses.has("sleep") or statuses.has("charm"):
		statuses.erase("sleep")
		statuses.erase("charm")
		refresh_stats(db)


func knock_out() -> void:
	hp = 0
	state = State.KO
	ko_turns = KO_TURNS
	guarding = false
	for id: String in STATUS_SPD:
		if statuses.has(id):  # undo the speed change without the tables refresh_stats needs
			spd = maxi(1, roundi(spd / float(STATUS_SPD[id])))
	statuses.clear()
	taunted_by = ""


## One of a knocked-out unit's turns ends: the countdown ticks 5, 4, 3, 2, 1, 0. The tick after
## 0 is the end: returns true when the unit perished (gone for good, along with its equipment).
func tick_knockout() -> bool:
	if ko_turns <= 0:
		state = State.PERISHED
		return true
	ko_turns -= 1
	return false


func revive(amount: int) -> void:
	state = State.ACTIVE
	hp = clampi(amount, 1, max_hp)
	ko_turns = 0


## Automatic victory recovery keeps the gear the unit actually finished with.
func restore_after_victory(db: GameData) -> void:
	if not on_field():
		return
	status_effects.clear()
	statuses.clear()
	taunted_by = ""
	refresh_stats(db)
	if is_down():
		revive(max_hp)
	else:
		hp = max_hp
	mp = max_mp
	ct = 0
