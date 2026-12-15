extends Node3D
## Playable battle prototype: height-grid map, rotating isometric camera,
## charge-time turns, movement, abilities, facing and height bonuses, simple enemy AI.
##
## Map choice: `-- --map=res://maps/x.json` on the command line, else the Map Editor's
## Playtest file, else DEFAULT_MAP. `-- --autoplay` lets the AI play both sides (smoke test).

const DEFAULT_MAP := "res://maps/training_grounds.json"
const PLAYTEST_FILE := "res://.godot/tactics_playtest.cfg"
const TEAM_COLORS := {"player": Color(0.3, 0.55, 1.0), "enemy": Color(0.95, 0.3, 0.25)}
const MOVE_COLOR := Color(0.35, 0.75, 1.0, 0.6)
const TARGET_COLOR := Color(1.0, 0.35, 0.3, 0.6)
const HOVER_COLOR := Color(1.0, 0.9, 0.3, 0.6)
const TURN_LIMIT := 400

enum Phase { BUSY, CHOOSE, TARGET, OVER }

static var last_map_path := ""

var db: GameData
var map: BattleMap
var units: Array[BattleUnit] = []
var unit_nodes := {}  # id -> Node3D
var actor: BattleUnit
var phase := Phase.BUSY
var moved := false
var acted := false
var reach := {}
var target_ability := ""
var autoplay := false
var turn_count := 0

var tiles_root := Node3D.new()
var units_root := Node3D.new()
var marks_root := Node3D.new()
var hover_mark: MeshInstance3D
var active_ring: MeshInstance3D
var cam_pivot := Node3D.new()
var camera := Camera3D.new()
var cam_turns := 0
var focus_height := 0.0  # average tile top; the camera looks at this height
var hud: BattleHud


func _ready() -> void:
	autoplay = "--autoplay" in OS.get_cmdline_user_args()
	if autoplay:
		Engine.time_scale = 12.0
	db = GameData.load_all()
	var path := _resolve_map_path()
	print("Battle map: ", path)
	map = BattleMap.load_file(path)
	if map == null:
		push_error("Could not load map %s" % path)
		return
	for p in [map.validate(db), db.validate()]:
		for e in p:
			push_warning("%s: %s" % [path, e])
	for n in [tiles_root, units_root, marks_root, cam_pivot]:
		add_child(n)
	MapBuilder.build(tiles_root, map, db.table("terrain"), true)
	MapBuilder.add_lighting(self)
	_setup_camera()
	hover_mark = _make_mark(HOVER_COLOR)
	add_child(hover_mark)
	hover_mark.visible = false
	active_ring = _make_ring()
	hud = BattleHud.new()
	add_child(hud)
	hud.ability_pressed.connect(_on_ability_pressed)
	hud.end_turn_pressed.connect(_end_turn)
	_spawn_units()
	hud.set_map_name(map.name)
	_next_turn()


func _resolve_map_path() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			last_map_path = arg.trim_prefix("--map=")
	if FileAccess.file_exists(PLAYTEST_FILE):
		var cfg := ConfigFile.new()
		if cfg.load(PLAYTEST_FILE) == OK:
			last_map_path = str(cfg.get_value("playtest", "map", DEFAULT_MAP))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PLAYTEST_FILE))
	return last_map_path if last_map_path != "" else DEFAULT_MAP


# --- setup -----------------------------------------------------------------

func _setup_camera() -> void:
	var total := 0.0
	for h in map.heights:
		total += MapBuilder.top_y(h)
	focus_height = total / maxf(1.0, map.heights.size())
	cam_pivot.position = MapBuilder.center(map) + Vector3.UP * focus_height
	# Start behind the player party: pick the 90° view closest to their spawn side.
	var side := Vector2.ZERO
	for c in map.player_spawns:
		side += Vector2(c) - Vector2(MapBuilder.center(map).x, MapBuilder.center(map).z)
	var best_dot := -INF
	for k in 4:
		var yaw := deg_to_rad(45.0 + 90.0 * k)
		var d := Vector2(sin(yaw), cos(yaw)).dot(side)
		if d > best_dot:
			best_dot = d
			cam_turns = k
	cam_pivot.rotation_degrees = Vector3(-30, 45.0 + 90.0 * cam_turns, 0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(map.width, map.depth) * 1.25
	camera.position = Vector3(0, 0, 40)
	camera.far = 200.0
	cam_pivot.add_child(camera)
	camera.current = true


func _spawn_units() -> void:
	var party: Array = []
	for id in db.table("units"):
		if db.table("units")[id].get("team") == "player":
			party.append(id)
	var enemy_cells: Array[Vector2i] = []
	for e in map.enemies:
		enemy_cells.append(e.cell)
	var player_facing := _facing_toward(map.player_spawns, enemy_cells)
	var order := 0
	for i in mini(party.size(), map.player_spawns.size()):
		_add_unit(BattleUnit.from_data(db, party[i]), map.player_spawns[i], player_facing, order)
		order += 1
	var counts := {}
	for e in map.enemies:
		counts[e.unit] = counts.get(e.unit, 0) + 1
		var u := BattleUnit.from_data(db, e.unit, "%s_%d" % [e.unit, counts[e.unit]])
		u.team = "enemy"
		_add_unit(u, e.cell, -player_facing, order)
		order += 1


## Axis direction from the middle of one group of cells toward the middle of another.
func _facing_toward(from: Array[Vector2i], to: Array[Vector2i]) -> Vector2i:
	var d := _middle(to) - _middle(from)
	if d == Vector2.ZERO:
		return Vector2i(0, 1)
	return Vector2i(1 if d.x >= 0.0 else -1, 0) if absf(d.x) > absf(d.y) else Vector2i(0, 1 if d.y >= 0.0 else -1)


func _middle(cells: Array[Vector2i]) -> Vector2:
	var sum := Vector2.ZERO
	for c in cells:
		sum += Vector2(c)
	return sum / maxf(1.0, cells.size())


func _add_unit(u: BattleUnit, c: Vector2i, facing: Vector2i, order: int) -> void:
	u.cell = c
	u.facing = facing
	u.order = order
	units.append(u)
	var root := Node3D.new()
	root.name = u.id
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.28
	capsule.height = 1.1
	body.mesh = capsule
	body.position.y = 0.55
	var mat := StandardMaterial3D.new()
	mat.albedo_color = TEAM_COLORS.get(u.team, Color.WHITE)
	body.material_override = mat
	root.add_child(body)
	var nose := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.18, 0.12, 0.2)
	nose.mesh = box
	nose.position = Vector3(0, 0.8, 0.3)
	nose.material_override = mat
	root.add_child(nose)
	var label := Label3D.new()
	label.name = "Label"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.55
	label.pixel_size = 0.006
	label.outline_size = 8
	label.no_depth_test = true
	root.add_child(label)
	units_root.add_child(root)
	root.position = MapBuilder.cell_to_world(map, c)
	unit_nodes[u.id] = root
	_refresh_unit(u)


func _refresh_unit(u: BattleUnit) -> void:
	var node: Node3D = unit_nodes[u.id]
	node.rotation.y = atan2(float(u.facing.x), float(u.facing.y))
	var label: Label3D = node.get_node("Label")
	label.text = "%s\n%d/%d" % [u.display_name, u.hp, u.max_hp] if u == actor else "%d/%d" % [u.hp, u.max_hp]
	label.modulate = Color(1, 0.95, 0.6) if u == actor else Color.WHITE
	node.visible = u.is_alive()


# --- turn flow -------------------------------------------------------------

func _next_turn() -> void:
	if _check_over():
		return
	turn_count += 1
	if turn_count > TURN_LIMIT:
		_finish("Draw (turn limit)")
		return
	var previous := actor
	actor = TurnQueue.next_actor(units)
	moved = false
	acted = false
	if previous != null:
		_refresh_unit(previous)
	_refresh_unit(actor)
	active_ring.reparent(unit_nodes[actor.id], false)
	hud.set_actor(actor, db)
	hud.set_timeline(TurnQueue.preview(units, 8))
	_focus_camera(actor.cell)
	if actor.team == "player" and not autoplay:
		hud.show_message("%s's turn" % actor.display_name)
		_enter_choose()
	else:
		hud.show_message("%s's turn" % actor.display_name if autoplay else "Enemy: %s" % actor.display_name)
		_run_ai_turn()


func _enter_choose() -> void:
	phase = Phase.CHOOSE
	target_ability = ""
	_clear_marks()
	if not moved:
		reach = _stop_cells(actor)
		for c in reach:
			if c != actor.cell:
				_add_mark(c, MOVE_COLOR)
	hud.set_actions(actor, db, not acted)


func _end_turn() -> void:
	if phase == Phase.OVER or actor == null:
		return
	TurnQueue.end_turn(actor, moved, acted)
	_clear_marks()
	phase = Phase.BUSY
	hud.set_actions(null, db, false)
	_next_turn()


func _check_over() -> bool:
	var alive_teams := {}
	for u in units:
		if u.is_alive():
			alive_teams[u.team] = true
	if not alive_teams.has("enemy"):
		_finish("Victory")
		return true
	if not alive_teams.has("player"):
		_finish("Defeat")
		return true
	return false


func _finish(result: String) -> void:
	phase = Phase.OVER
	_clear_marks()
	hud.show_message("%s — press R to restart" % result, true)
	print("BATTLE OVER: %s after %d turns" % [result, turn_count])
	if autoplay:
		get_tree().quit(0)


# --- player input ----------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q:
				_rotate_camera(-1)
			KEY_E:
				_rotate_camera(1)
			KEY_SPACE:
				if phase == Phase.CHOOSE or phase == Phase.TARGET:
					_end_turn()
			KEY_ESCAPE:
				if phase == Phase.TARGET:
					_enter_choose()
			KEY_R:
				if phase == Phase.OVER:
					get_tree().reload_current_scene()
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				camera.size = maxf(4.0, camera.size * 0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				camera.size = minf(60.0, camera.size * 1.1)
			MOUSE_BUTTON_RIGHT:
				if phase == Phase.TARGET:
					_enter_choose()
			MOUSE_BUTTON_LEFT:
				var c: Variant = _cell_at(event.position)
				if c != null:
					_on_cell_clicked(c)
	elif event is InputEventMouseMotion:
		var c: Variant = _cell_at(event.position)
		hover_mark.visible = c != null
		if c != null:
			hover_mark.position = MapBuilder.cell_to_world(map, c) + Vector3.UP * 0.03
			hud.set_hover(c, map, db, _unit_at(c))


func _on_cell_clicked(c: Vector2i) -> void:
	if phase == Phase.CHOOSE and not moved and reach.has(c) and c != actor.cell:
		phase = Phase.BUSY
		_clear_marks()
		await _move_unit(actor, Pathfinder.path_to(_full_reach(actor), c))
		moved = true
		if acted:
			_end_turn()
		else:
			_enter_choose()
	elif phase == Phase.TARGET:
		var target := _unit_at(c)
		var ability := db.get_record("abilities", target_ability)
		if target != null and _valid_target(actor, target, ability):
			phase = Phase.BUSY
			_clear_marks()
			await _use_ability(actor, target, target_ability)
			acted = true
			if _check_over():
				return
			if moved:
				_end_turn()
			else:
				_enter_choose()


func _on_ability_pressed(ability_id: String) -> void:
	if phase != Phase.CHOOSE and phase != Phase.TARGET:
		return
	phase = Phase.TARGET
	target_ability = ability_id
	_clear_marks()
	var ability := db.get_record("abilities", ability_id)
	for c in map.cells():
		if Combat.in_range(map, actor.cell, c, ability):
			_add_mark(c, TARGET_COLOR)
	hud.show_message("%s: pick a target (right-click to cancel)" % ability.get("name", ability_id))


# --- AI --------------------------------------------------------------------

func _run_ai_turn() -> void:
	phase = Phase.BUSY
	await get_tree().create_timer(0.35).timeout
	var u := actor
	var foes := units.filter(func(o: BattleUnit) -> bool: return o.is_alive() and o.is_enemy_of(u))
	var stops := _stop_cells(u)
	var best_score := -INF
	var best_cell := u.cell
	var best_target: BattleUnit = null
	var best_ability := ""
	for ability_id in u.abilities:
		var ability := db.get_record("abilities", ability_id)
		if str(ability.get("kind")) == "heal" or u.mp < int(ability.get("mp_cost", 0)):
			continue
		for c in stops:
			for f in foes:
				if not Combat.in_range(map, c, f.cell, ability):
					continue
				var probe := u.cell
				u.cell = c
				var dmg := Combat.compute_on_map(map, u, f, ability)
				u.cell = probe
				var score: float = float(mini(dmg, f.hp)) + (50.0 if dmg >= f.hp else 0.0) - float(stops[c]["cost"]) * 0.1
				if score > best_score:
					best_score = score
					best_cell = c
					best_target = f
					best_ability = ability_id
	if best_target == null and not foes.is_empty():
		var best_dist := INF
		for c in stops:
			for f in foes:
				var dist: float = float(Pathfinder.distance(c, f.cell)) + float(stops[c]["cost"]) * 0.01
				if dist < best_dist:
					best_dist = dist
					best_cell = c
	if best_cell != u.cell:
		await _move_unit(u, Pathfinder.path_to(_full_reach(u), best_cell))
		moved = true
	if best_target != null:
		await _use_ability(u, best_target, best_ability)
		acted = true
	if phase != Phase.OVER:
		_end_turn()


# --- actions ---------------------------------------------------------------

## Cells the unit can stop on (enemies block, allies can be crossed but not stopped on).
func _stop_cells(u: BattleUnit) -> Dictionary:
	var stops := _full_reach(u)
	for o in units:
		if o != u and o.is_alive():
			stops.erase(o.cell)
	return stops


func _full_reach(u: BattleUnit) -> Dictionary:
	var blocked := {}
	for o in units:
		if o.is_alive() and o.is_enemy_of(u):
			blocked[o.cell] = true
	return Pathfinder.reachable(map, db.table("terrain"), u.cell, u.move, u.jump, blocked)


func _valid_target(u: BattleUnit, target: BattleUnit, ability: Dictionary) -> bool:
	if not target.is_alive() or not Combat.in_range(map, u.cell, target.cell, ability):
		return false
	if u.mp < int(ability.get("mp_cost", 0)):
		return false
	var wants_ally := str(ability.get("target", "enemy")) == "ally"
	return wants_ally != u.is_enemy_of(target)


func _move_unit(u: BattleUnit, path: Array[Vector2i]) -> void:
	var node: Node3D = unit_nodes[u.id]
	for i in range(1, path.size()):
		var a := MapBuilder.cell_to_world(map, path[i - 1])
		var b := MapBuilder.cell_to_world(map, path[i])
		u.facing = path[i] - path[i - 1]
		_refresh_unit(u)
		var peak := (a + b) * 0.5 + Vector3.UP * (0.25 + absf(b.y - a.y) * 0.6)
		var tw := create_tween()
		tw.tween_method(func(t: float) -> void: node.position = a.lerp(peak, t).lerp(peak.lerp(b, t), t), 0.0, 1.0, 0.16)
		await tw.finished
	if path.size() > 0:
		u.cell = path[path.size() - 1]
		_focus_camera(u.cell)


func _use_ability(u: BattleUnit, target: BattleUnit, ability_id: String) -> void:
	var ability := db.get_record("abilities", ability_id)
	if target.cell != u.cell:
		var d := target.cell - u.cell
		u.facing = Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
		_refresh_unit(u)
	var amount := Combat.compute_on_map(map, u, target, ability)
	var side := Combat.facing_side(u.cell, target.cell, target.facing)
	var change := Combat.apply(u, target, ability, amount)
	hud.show_message("%s uses %s on %s" % [u.display_name, ability.get("name", ability_id), target.display_name])
	var text := ("+%d" % change) if change > 0 else str(-change)
	if change < 0 and side != "front" and str(ability.get("kind")) == "physical":
		text += " (%s)" % side
	_float_text(target, text, Color(0.4, 1.0, 0.5) if change > 0 else Color(1, 0.95, 0.8))
	_refresh_unit(target)
	hud.set_actor(actor, db)
	await get_tree().create_timer(0.6).timeout


# --- visuals ---------------------------------------------------------------

func _float_text(u: BattleUnit, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.01
	label.outline_size = 10
	label.position = MapBuilder.cell_to_world(map, u.cell) + Vector3.UP * 1.3
	add_child(label)
	var tw := create_tween().set_parallel()
	tw.tween_property(label, "position:y", label.position.y + 0.8, 0.8)
	tw.tween_property(label, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(label.queue_free)


func _make_ring() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.34
	torus.outer_radius = 0.42
	mi.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.25)
	mi.material_override = mat
	mi.position.y = 0.04
	add_child(mi)
	return mi


func _make_mark(color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.9, 0.9)
	mi.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mi.material_override = mat
	return mi


func _add_mark(c: Vector2i, color: Color) -> void:
	var mark := _make_mark(color)
	mark.position = MapBuilder.cell_to_world(map, c) + Vector3.UP * 0.02
	marks_root.add_child(mark)


func _clear_marks() -> void:
	MapBuilder.clear(marks_root)


func _rotate_camera(dir: int) -> void:
	cam_turns += dir
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(cam_pivot, "rotation_degrees:y", 45.0 + 90.0 * cam_turns, 0.35)


## Centers the view between the cell and the middle of the map, so the active unit
## and most of the battlefield stay on screen.
func _focus_camera(c: Vector2i) -> void:
	var goal := MapBuilder.cell_to_world(map, c).lerp(MapBuilder.center(map), 0.8)
	goal.y = focus_height
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(cam_pivot, "position", goal, 0.4)


func _cell_at(screen_pos: Vector2) -> Variant:
	var from := camera.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen_pos) * 300.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hit.collider.has_meta("cell"):
		return null
	return hit.collider.get_meta("cell")


func _unit_at(c: Vector2i) -> BattleUnit:
	for u in units:
		if u.is_alive() and u.cell == c:
			return u
	return null
