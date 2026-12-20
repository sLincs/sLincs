@tool
class_name Jobs
extends RefCounted
## The job tree: which jobs a party member sees in Job Assignment and which they can take, from
## the job levels they have earned. Plain rules with no nodes. Party keeps each member's job levels
## and JP; JobScreen shows the result.
##
## Only `assignable` jobs are in the tree. A job's `requirements` ({"job_id": job_level}) name the
## levels it takes; an assignable job without requirements is a starting job. Each member sees a
## job as:
##   UNLOCKED  every requirement met (and always the member's current job): it can be assigned
##   LOCKED    one requirement left and at least one met: listed, greyed out
##   HIDDEN    anything else: players don't see it
## A job with a single requirement therefore stays hidden until it unlocks. Developers can list
## every job anyway (JobScreen.dev_view); these rules decide what players see.
##
## Members earn JP in the job they fought as, once per victory. Every job starts at Job Lv 1 and
## levels run to MAX_LEVEL (character levels run higher, to Party.MAX_LEVEL). The JP numbers
## are placeholders.

enum State { HIDDEN, LOCKED, UNLOCKED }

const MAX_LEVEL := 10  # top Job Lv for now
const JP_PER_VICTORY := 100  # each surviving party member, in the job they fought as
const JP_PER_LEVEL := 100  # Job Lv n to n + 1 takes n × this JP: 100, 200, 300...


## JP that takes a job from `level` to the next. 0 at the top level.
static func jp_to_next(level: int) -> int:
	return 0 if level >= MAX_LEVEL else JP_PER_LEVEL * maxi(1, level)


static func is_assignable(db: GameData, job_id: String) -> bool:
	return bool(db.get_record("jobs", job_id).get("assignable", false))


static func job_name(db: GameData, job_id: String) -> String:
	return str(db.get_record("jobs", job_id).get("name", job_id))


## A job's requirements, in data order, checked against job levels ({job_id: level}; a job
## missing from them is Lv 1): [{"job", "level", "have", "met"}].
static func requirements(db: GameData, job_id: String, levels: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var reqs: Variant = db.get_record("jobs", job_id).get("requirements", {})
	if not reqs is Dictionary:
		return out
	for req: Variant in reqs:
		var need := int(reqs[req])
		var have := int(levels.get(str(req), 1))
		out.append({"job": str(req), "level": need, "have": have, "met": have >= need})
	return out


## The requirements still unmet, as text: "Chemist Job Lv 5, Priest Job Lv 6". Empty when none.
static func missing_text(db: GameData, job_id: String, levels: Dictionary) -> String:
	var parts := PackedStringArray()
	for r in requirements(db, job_id, levels):
		if not r.met:
			parts.append("%s Job Lv %d" % [job_name(db, r.job), r.level])
	return ", ".join(parts)


## How a member with these job levels sees job_id (see the header).
static func state(db: GameData, job_id: String, levels: Dictionary, current: String = "") -> State:
	if job_id == current:
		return State.UNLOCKED
	if not is_assignable(db, job_id):
		return State.HIDDEN
	var rows := requirements(db, job_id, levels)
	var unmet := rows.filter(func(r: Dictionary) -> bool: return not r.met).size()
	if unmet == 0:
		return State.UNLOCKED
	if unmet == 1 and rows.size() > 1:
		return State.LOCKED
	return State.HIDDEN


## Assignable jobs in tree order: starting jobs first, then each job after every job it requires.
## Jobs at the same depth keep their order in data/jobs.json.
static func tree_order(db: GameData) -> PackedStringArray:
	var depth := {}
	var ids: Array[String] = []
	for id: String in db.table("jobs"):
		if is_assignable(db, id):
			ids.append(id)
			depth[id] = _depth(db, id, {})
	var position := {}
	for i in ids.size():
		position[ids[i]] = i
	ids.sort_custom(func(a: String, b: String) -> bool:
		return depth[a] < depth[b] if depth[a] != depth[b] else position[a] < position[b])
	return PackedStringArray(ids)


## 0 for a starting job, else one more than the deepest job it requires. A loop (reported by
## problems()) counts as 0.
static func _depth(db: GameData, job_id: String, visiting: Dictionary) -> int:
	if visiting.has(job_id):
		return 0
	visiting[job_id] = true
	var deepest := 0
	var reqs: Variant = db.get_record("jobs", job_id).get("requirements", {})
	if reqs is Dictionary:
		for req: Variant in reqs:
			deepest = maxi(deepest, _depth(db, str(req), visiting) + 1)
	visiting.erase(job_id)
	return deepest


## Jobs for one member's Job Assignment list, in tree order: [{"id", "state"}]. Players see the
## UNLOCKED and LOCKED ones; `everything` (developers) lists the HIDDEN ones too. The current job is
## always listed, first if it isn't in the tree.
static func listed(db: GameData, levels: Dictionary, current: String, everything: bool = false) -> Array[Dictionary]:
	var ids := tree_order(db)
	if current != "" and not current in ids:
		ids.insert(0, current)
	var out: Array[Dictionary] = []
	for id in ids:
		var s := state(db, id, levels, current)
		if everything or s != State.HIDDEN:
			out.append({"id": id, "state": s})
	return out


## Problems with the job tree in data/jobs.json: requirements must name other assignable jobs at
## whole Job Lv 2 to MAX_LEVEL (Lv 1 is always met), only assignable jobs have them, and they never
## loop back to the job itself.
static func problems(db: GameData) -> PackedStringArray:
	var errors := PackedStringArray()
	var has_start := false
	for id: String in db.table("jobs"):
		var rec: Variant = db.table("jobs")[id]
		if not rec is Dictionary or not rec.get("requirements") is Dictionary:
			continue  # type errors are reported with the schema
		var where := "jobs.%s.requirements" % id
		var reqs: Dictionary = rec.requirements
		if not bool(rec.get("assignable", false)):
			if not reqs.is_empty():
				errors.append("%s: only assignable jobs have requirements" % where)
			continue
		has_start = has_start or reqs.is_empty()
		for req: Variant in reqs:
			var level: Variant = reqs[req]
			if str(req) == id:
				errors.append("%s: a job can't require itself" % where)
			elif db.get_record("jobs", str(req)).is_empty():
				errors.append("%s: unknown jobs id '%s'" % [where, req])
			elif not is_assignable(db, str(req)):
				errors.append("%s: %s isn't assignable, so nobody can level it" % [where, req])
			elif _requires(db, str(req), id, {}):
				errors.append("%s: %s leads back to %s" % [where, req, id])
			if not (level is int or level is float) or level != floorf(level) or level < 2 or level > MAX_LEVEL:
				errors.append("%s.%s: expected a whole Job Lv from 2 to %d" % [where, req, MAX_LEVEL])
	if not db.table("jobs").is_empty() and not has_start:
		errors.append("jobs: no starting job (assignable, without requirements)")
	return errors


## Whether job_id needs target somewhere down its requirements.
static func _requires(db: GameData, job_id: String, target: String, seen: Dictionary) -> bool:
	if seen.has(job_id):
		return false
	seen[job_id] = true
	var reqs: Variant = db.get_record("jobs", job_id).get("requirements", {})
	if not reqs is Dictionary:
		return false
	for req: Variant in reqs:
		if str(req) == target or _requires(db, str(req), target, seen):
			return true
	return false
