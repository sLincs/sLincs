extends Node3D
## Battle scene: builds the 3D field, runs the turn loop and animates what BattleState decides.
## Rules live in src/core (BattleState, BattleAI, Combat). This script owns input and visuals.
##
## What to play: `-- --battle=res://battles/x.json` (a scripted battle), `-- --map=res://maps/x.json`
## (a plain skirmish), else the Map Editor's Playtest file, else DEFAULT_BATTLE.
## `-- --autoplay` lets the AI play every side (smoke test, 12x speed). `-- --speed=N` sets the
## game speed (for example `--autoplay --speed=1` to watch). `-- --seed=N` overrides the seed.
## `-- --watch=1,3` plays seeds in order at normal speed and keeps the final result open.

signal _advance

const BattleModel := preload("res://src/battle/models/battle_model.gd")
const BattleScenery := preload("res://src/battle/battle_scenery.gd")
const DEFAULT_BATTLE := "res://battles/opening_ambush.json"
const PLAYTEST_FILE := "res://.godot/tactics_playtest.cfg"
const TEAM_COLORS := {"player": Color(0.3, 0.55, 1.0), "enemy": Color(0.95, 0.3, 0.25)}
const MOVE_COLOR := Color(0.18, 0.60, 1.0, 0.7)
const TARGET_COLOR := Color(1.0, 0.21, 0.18, 0.7)
const HOVER_COLOR := Color(1.0, 0.9, 0.3, 0.6)
const AREA_COLOR := Color(1.0, 0.6, 0.2, 0.75)  # the tiles an item would splash
const GOLD := Color(1.0, 0.85, 0.35)
const GEM_COLORS := {"player": Color(0.45, 0.8, 1.0), "enemy": Color(0.95, 0.4, 0.75)}
const TURN_LIMIT := 400
const AI_STEP := 0.5  # seconds per step while an AI ally shows its menu
const CAMERA_PITCH := 42.0  # look over the pines beside the road
const RESULT_TITLES := {"victory": "VICTORY", "defeat": "GAME OVER", "draw": "DRAW"}

enum Phase { BUSY, MENU, MOVE, TARGET, FACING, DIALOG, OVER }

static var last_map_path := ""
static var last_battle_path := ""
static var watch_index := 0  # persists as the scene reloads between seeds

var journey: WorldTravel  # supplied by the world screen for campaign battles
var _opening := false
var db: GameData
var state: BattleState
var map: BattleMap
var _model_meshes := {}  # one set of articulated meshes per outfit
var _label_bounds: Dictionary[Label3D, Rect2] = {}
var unit_nodes := {}  # BattleUnit.id -> Node3D
var actor: BattleUnit
var phase := Phase.BUSY
var moved := false
var acted := false
var reach := {}
var target_ability := ""
var target_item := ""
var target_command := ""  # "item" or "throw" while aiming an item
var autoplay := false
var watch_seeds := PackedInt64Array()
var skip_dialog := false
var turn_count := 0

var _scenery: BattleScenery
var _ground: TriangleMesh  # the terrain's faces, for mouse picking
var tiles_root := Node3D.new()
var units_root := Node3D.new()
var marks_root := Node3D.new()
var area_root := Node3D.new()  # an item's splash while aiming, over the range marks
var pickups_root := Node3D.new()
var pickup_nodes := {}  # pickup id -> Node3D for gems and chests in sight
var hover_mark: MeshInstance3D
var _mark_mesh: PlaneMesh
var _mark_materials := {}  # Color -> ShaderMaterial
var active_ring: MeshInstance3D
var cam_pivot := Node3D.new()
var camera := Camera3D.new()
var cam_turns := 0
var _overview_size := 0.0
var _overview_center := Vector3.ZERO
var focus_height := 0.0  # average tile top; the camera looks at this height
var hud: BattleHud
var art: CharacterArt
var settings := GameSettings.new()
var _base_speed := 1.0
var _cursor := BattleState.NOWHERE
var _mouse_aim := false


func _ready() -> void:
	for n in [tiles_root, units_root, marks_root, area_root, pickups_root, cam_pivot]:
		add_child(n)
	cam_pivot.add_child(camera)
	var args := OS.get_cmdline_user_args()
	autoplay = "--autoplay" in args
	Engine.time_scale = 12.0 if autoplay else 1.0
	var rng_seed := -1
	for arg in args:
		if arg.begins_with("--seed="):
			rng_seed = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--speed="):
			Engine.time_scale = maxf(0.1, float(arg.trim_prefix("--speed=")))
		elif arg.begins_with("--watch="):
			for value in arg.trim_prefix("--watch=").split(","):
				if not value.is_valid_int() or int(value) < 0:
					push_error("Expected nonnegative seeds, e.g. --watch=1,3")
					get_tree().quit(2)
					return
				watch_seeds.append(int(value))
	if not watch_seeds.is_empty():
		autoplay = true
		rng_seed = watch_seeds[watch_index]
		print("Watching seed %d (%d/%d)" % [rng_seed, watch_index + 1, watch_seeds.size()])
	db = journey.db if journey != null else GameData.load_all()
	for e in db.validate():
		push_warning("data: %s" % e)
	state = journey.make_battle() if journey != null else _load_state(rng_seed)
	if state == null:
		return
	map = state.map
	_ground = MapBuilder.build(tiles_root, map, db.table("terrain")).mesh.generate_triangle_mesh()
	_setup_camera()
	_scenery = BattleScenery.new(self, tiles_root, camera)
	hover_mark = _make_mark(HOVER_COLOR)
	add_child(hover_mark)
	hover_mark.visible = false
	active_ring = _make_ring()
	active_ring.visible = false
	hud = BattleHud.new()
	add_child(hud)
	hud.command_chosen.connect(_on_command)
	hud.option_chosen.connect(_on_option)
	hud.dialog_advanced.connect(func() -> void: _advance.emit())
	art = CharacterArt.load_manifest()
	for u in state.units:
		_add_unit_node(u)
		art.dressed_face(art.dressed(db, u.data_id, u.job, u.equipment, false))  # load the chat faces now
	# Build anyone the story brings in later now, so they drop in without a stall.
	for ev: Dictionary in state.events:
		for cmd: Dictionary in ev.get("do", []):
			if cmd.has("arrive"):
				var arrival := BattleUnit.from_data(db, str(cmd.arrive))
				BattleModel.outfit(db, art, arrival, _model_meshes)
				if arrival.team == "enemy" and arrival.gender != "none":
					arrival.gender = "female" if arrival.gender == "male" else "male"
					BattleModel.outfit(db, art, arrival, _model_meshes)
	_sync_pickups()
	hud.set_map_name(state.name)
	hud.set_objective(state.objective)
	hud.set_north(_screen_direction(Vector2i.UP))
	if not autoplay:
		_base_speed = Engine.time_scale
		if settings.read() or settings.read(GameSettings.PATH + ".bak"):
			settings.apply_display(get_window())
			Engine.time_scale = _base_speed * settings.options.speed / 100.0
		hud.pause_requested.connect(_open_pause)
		Input.joy_connection_changed.connect(_configure_input.unbind(2))
	_configure_input()
	if not watch_seeds.is_empty():
		get_window().title = "%s · Seed %d (%d/%d)" % [state.name, rng_seed, watch_index + 1, watch_seeds.size()]
		hud.show_playback(rng_seed, watch_index + 1, watch_seeds.size())
		hud.pause_toggled.connect(func(paused: bool) -> void: get_tree().paused = paused)
	hud.set_timeline(state.timeline())
	_start.call_deferred()


func _apply_settings(saved: GameSettings) -> void:
	saved.apply_display(get_window(), settings)
	settings = saved
	Engine.time_scale = _base_speed * settings.options.speed / 100.0


func _configure_input() -> void:
	if get_tree().paused:
		return  # The pause menu accepts both devices. Recheck on resume.
	settings.install_battle_inputs()
	if not autoplay:
		hud.configure(settings)


func _exit_tree() -> void:
	# Don't leave the battle's remapped UI actions on other screens.
	InputMap.load_from_project_settings()
	Engine.time_scale = 1.0


func _open_pause() -> void:
	if autoplay or get_tree().paused:
		return
	var menu := PauseMenu.new()
	add_child(menu)
	menu.settings_applied.connect(_apply_settings)
	menu.resumed.connect(_configure_input)
	menu.restart_requested.connect(_restart)
	menu.open(hud, settings, state, art, turn_count)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and settings.options.focus:
		_open_pause()


func _load_state(rng_seed: int) -> BattleState:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--battle="):
			last_battle_path = arg.trim_prefix("--battle=")
			last_map_path = ""
		elif arg.begins_with("--map="):
			last_map_path = arg.trim_prefix("--map=")
			last_battle_path = ""
	if FileAccess.file_exists(PLAYTEST_FILE):
		var cfg := ConfigFile.new()
		if cfg.load(PLAYTEST_FILE) == OK:
			last_map_path = str(cfg.get_value("playtest", "map", ""))
			last_battle_path = ""
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PLAYTEST_FILE))
	if last_map_path != "":
		print("Battle map: ", last_map_path)
		var m := BattleMap.load_file(last_map_path)
		if m == null:
			push_error("Could not load map %s" % last_map_path)
			return null
		for e in m.validate(db):
			push_warning("%s: %s" % [last_map_path, e])
		return BattleState.from_map(db, m, maxi(rng_seed, 0))
	var path := last_battle_path if last_battle_path != "" else DEFAULT_BATTLE
	_opening = path == DEFAULT_BATTLE
	print("Battle: ", path)
	var def := BattleState.load_battle(path)
	for e in BattleState.validate_battle(db, def):
		push_warning("%s: %s" % [path, e])
	var st := BattleState.from_battle(db, def, rng_seed)
	if st == null:
		push_error("Could not load battle %s" % path)
	return st


func _start() -> void:
	# Give spectators a look at the whole stage before moving in on the party.
	if not watch_seeds.is_empty():
		var close_size := camera.size
		camera.size = maxf(map.width, map.depth) * 1.25
		await _pause(1.5)
		var zoom := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		zoom.tween_property(camera, "size", close_size, 1.8)
		await zoom.finished
	await _run_events("start")
	_next_turn()


# --- setup -----------------------------------------------------------------

func _setup_camera() -> void:
	var total := 0.0
	var highest := 0.0
	var cells := map.cells()
	for c in cells:
		var y := MapBuilder.top_y(map.height_at(c))
		total += y
		highest = maxf(highest, y)
	focus_height = total / maxf(1.0, cells.size())
	# At overview zoom, fit the whole diagonal plus the tallest ledge and its units.
	var pitch := deg_to_rad(CAMERA_PITCH)
	_overview_size = (map.width + map.depth) * sin(pitch) / sqrt(2.0) + highest * cos(pitch) + 2.0
	_overview_center = MapBuilder.center(map) + Vector3.UP * (highest * 0.5 + 0.85)
	# Start behind the player party: pick the 90° view closest to their side of the map.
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
	cam_pivot.rotation_degrees = Vector3(-CAMERA_PITCH, 45.0 + 90.0 * cam_turns, 0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	# Godot's LOD test is twice as strict for an orthographic camera. At 2, a head's simpler
	# versions stay within the one-pixel error the default allows in perspective.
	get_viewport().mesh_lod_threshold = 2.0
	# Frame the starting units with room to move, even on a much larger map.
	var lo := Vector2i(map.width, map.depth)
	var hi := Vector2i(-1, -1)
	for u in state.units:
		lo = lo.min(u.cell)
		hi = hi.max(u.cell)
	var span := maxi(hi.x - lo.x, hi.y - lo.y)
	camera.size = minf(maxf(span + 6.25, 11.0), maxf(map.width, map.depth) * 1.25)
	cam_pivot.position = _overview_center if camera.size >= _overview_size else _fight_center()
	camera.position = Vector3(0, 0, 40)
	camera.far = 200.0
	camera.current = true


func _add_unit_node(u: BattleUnit) -> void:
	var root := Node3D.new()
	root.name = u.id
	var body := BattleModel.new()
	body.name = "Body"
	root.add_child(body)
	var ring := PlaneMesh.new()
	ring.size = Vector2.ONE
	var ring_mat := ShaderMaterial.new()
	ring_mat.shader = preload("res://src/battle/footing.gdshader")
	ring_mat.set_shader_parameter("team", TEAM_COLORS.get(u.team, Color.WHITE))
	ring_mat.render_priority = -1
	var feet := _mesh(root, ring, Vector3(0, 0.025, 0), ring_mat)
	feet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label := Label3D.new()
	label.name = "Label"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.006
	label.outline_size = 8
	label.no_depth_test = true
	label.render_priority = 2  # above transparent effects and team markers
	label.outline_render_priority = 1
	root.add_child(label)
	units_root.add_child(root)
	root.position = MapBuilder.cell_to_world(map, u.cell)
	unit_nodes[u.id] = root
	_refresh_unit(u)


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _refresh_unit(u: BattleUnit) -> void:
	if not unit_nodes.has(u.id):
		return
	var node: Node3D = unit_nodes[u.id]
	node.visible = u.on_field()
	node.rotation.y = atan2(float(u.facing.x), float(u.facing.y))
	var model := node.get_node("Body") as BattleModel
	model.dress(db, art, u, _model_meshes)
	_set_immersion(u, float(state.is_submerged(u.cell)))
	var label: Label3D = node.get_node("Label")
	var star := "★ " if u.special else ""
	if u.is_down():
		label.text = "%s%s\nKO %d" % [star, u.display_name, u.ko_turns]
		label.modulate = Color(1, 0.55, 0.5)
	elif u == actor:
		label.text = "%s%s\n%d/%d" % [star, u.display_name, u.hp, u.max_hp]
		label.modulate = Color(1, 0.95, 0.6)
	else:
		label.text = "%d/%d" % [u.hp, u.max_hp]
		label.modulate = Color.WHITE


## The water surface hides the body. Leave the crown, team ring and HP visible.
func _set_immersion(u: BattleUnit, depth: float) -> void:
	var node: Node3D = unit_nodes[u.id]
	var body := node.get_node("Body") as BattleModel
	var label: Label3D = node.get_node("Label")
	var height := 0.64 if u.is_down() else body.height
	body.position.y = -depth * (height - 0.32)
	label.position.y = lerpf(height + (0.4 if u == actor or u.is_down() else 0.23), 0.7, depth)


func _refresh_all() -> void:
	for u in state.units:
		_refresh_unit(u)


## Camera-relative compass direction for the HUD. Models stay in grid space.
func _screen_direction(facing: Vector2i) -> int:
	var view := camera.global_transform.basis
	var right := Vector2(view.x.x, view.x.z).normalized()
	var toward := Vector2(view.z.x, view.z.z).normalized()  # from the field toward the viewer
	var f := Vector2(facing)
	return posmod(roundi(atan2(f.dot(right), f.dot(toward)) / (PI * 0.25)), 8)


func _walk(u: BattleUnit, on: bool) -> void:
	var model := unit_nodes[u.id].get_node("Body") as BattleModel
	model.walking = on


func _process(_delta: float) -> void:
	if state == null:
		return
	hud.set_north(_screen_direction(Vector2i.UP))
	_scenery.update(unit_nodes, hover_mark, marks_root)
	_place_labels()


## If HP would cover a unit behind this one, tuck it beneath the team ring
## when there's room. Work in camera space so zoom doesn't change placement.
func _place_labels() -> void:
	var view := camera.global_basis.transposed()
	var bounds: Dictionary[Label3D, Rect2] = {}
	for node: Node3D in unit_nodes.values():
		if node.visible:
			var label: Label3D = node.get_node("Label")
			var feet := view * node.global_position
			bounds[label] = Rect2(feet.x - 0.56, feet.y, 1.12, label.position.y * view.y.y)
	if bounds == _label_bounds:
		return
	_label_bounds = bounds
	for label: Label3D in bounds:
		var area := bounds[label]
		var above := Vector2(area.get_center().x, area.end.y)
		var below := Vector2(above.x, area.position.y - (0.54 if label.text.contains("\n") else 0.42))
		var move := false
		for other: Label3D in bounds:
			if other == label:
				continue
			var space := bounds[other].grow_individual(0, 0.17, 0, 0.17)
			if space.has_point(below):
				move = false
				break
			move = move or space.has_point(above)
		label.offset.y = (below.y - above.y) / label.pixel_size if move else 0.0


# --- turn flow -------------------------------------------------------------

func _next_turn() -> void:
	while true:
		for trigger in state.round_triggers():
			await _run_events(trigger)
		if await _check_over():
			return
		turn_count += 1
		if turn_count > TURN_LIMIT:
			_finish("draw")
			return
		var previous := actor
		actor = state.next_actor()
		if previous != null:
			_refresh_unit(previous)
		if actor == null:
			_finish("draw")
			return
		if not actor.is_down():
			break
		await _countdown(actor)
	var why := "Asleep" if actor.statuses.has("sleep") else "Stopped"
	var awake := state.begin_turn(actor)
	moved = false
	acted = false
	_refresh_unit(actor)
	active_ring.reparent(unit_nodes[actor.id], false)
	active_ring.visible = true
	hud.set_actor(actor, db, state.is_submerged(actor.cell))
	hud.set_timeline(state.timeline())
	_focus_camera(actor.cell)
	if not awake:
		_float_text(actor, why, Color(0.75, 0.85, 1.0))
		hud.show_message("%s can't act this turn." % actor.display_name)
		await _pause(0.6)
		_end_turn(actor.facing)
		return
	if _player_controls(actor):
		_enter_menu()
	else:
		_run_ai_turn()


func _player_controls(u: BattleUnit) -> bool:
	return u.team == "player" and not u.ai_controlled and not autoplay and not u.statuses.has("charm")


## A knocked-out unit's turn: the countdown ticks, or it perishes. A body that perishes vanishes in
## a puff of smoke and leaves a floating gem.
func _countdown(u: BattleUnit) -> void:
	var gone := state.tick_knockout(u)
	_focus_camera(u.cell)
	if gone:
		_float_text(u, "Perished", Color(1, 0.4, 0.3))
		hud.show_message("%s has perished. Their equipment is lost with them." % u.display_name)
		await _pause(0.6)
		_puff(MapBuilder.cell_to_world(map, u.cell))
		_refresh_unit(u)
		_sync_pickups()
		hud.show_message("A gem floats where %s fell. Step on it to claim what it holds." % u.display_name)
		await _pause(1.0)
	else:
		_float_text(u, "KO %d" % u.ko_turns, Color(1, 0.6, 0.5))
		await _pause(0.4)
	_refresh_unit(u)
	hud.set_timeline(state.timeline())


func _end_turn(facing: Vector2i) -> void:
	if phase == Phase.OVER or actor == null:
		return
	if not state.end_turn(actor, moved, acted, facing):
		return
	_refresh_unit(actor)
	_clear_marks()
	hud.hide_menus()
	hud.hide_forecast()
	phase = Phase.BUSY
	_next_turn()


func _check_over() -> bool:
	if phase == Phase.OVER:
		return true
	var result := state.outcome()
	if result == "":
		return false
	await _finish(result)
	return true


func _finish(result: String) -> void:
	phase = Phase.BUSY
	_clear_marks()
	active_ring.visible = false
	actor = null
	hud.end_combat()
	var summary := state.end_battle(result)
	_refresh_all()
	for u in state.units:
		if u.is_down():
			# Fallen enemies remain on the field, but their countdowns have ended.
			unit_nodes[u.id].get_node("Label").visible = false
	await _run_events(result)
	phase = Phase.OVER
	var lines := PackedStringArray()
	if not watch_seeds.is_empty():
		lines.append("Seed %d  ·  %d turns" % [watch_seeds[watch_index], turn_count])
	if result == "victory":
		lines.append("Full HP and MP restored · Battle effects cleared")
	if not summary.recovered.is_empty():
		lines.append("Back on their feet: %s" % ", ".join(summary.recovered))
	if not summary.jp.is_empty():
		lines.append(jp_line(db, summary.jp))
		if journey != null and journey.level_up_on_win():
			lines.append("Road victories · Surviving party members gain a level (max 99)")
	if not summary.perished.is_empty():
		lines.append("Lost for good: %s" % ", ".join(summary.perished))
	if result == "defeat":
		for flag in state.missing_objectives():
			lines.append("Objective missed · %s" % flag.capitalize())
	for item_id in summary.stolen:
		lines.append("Stolen: %s" % db.get_record("items", item_id).get("name", item_id))
	if not summary.spoils.is_empty():
		lines.append("Spoils: %s" % _item_list(summary.spoils))
	if not summary.found.is_empty():
		lines.append("Found in battle: %s" % _item_list(summary.found))
	var has_next := watch_index + 1 < watch_seeds.size()
	if has_next:
		lines.append("\nNext up · Seed %d" % watch_seeds[watch_index + 1])
	elif not watch_seeds.is_empty():
		lines.append("\nPress R to replay from the first seed")
	hud.show_message("")
	hud.show_result(RESULT_TITLES.get(result, result), lines, GOLD if result == "victory" else Color(1, 0.45, 0.4))
	if not autoplay and (journey != null or (_opening and result == "victory")):
		var caption := "World map" if result == "victory" else "Return to settlement"
		if journey != null and result == "victory" and not journey.steps.is_empty():
			caption = "Continue journey"
		hud.offer_return(caption, _return_to_map.bind(summary))
	print("BATTLE OVER: %s after %d turns" % ["Draw (turn limit)" if result == "draw" else result.capitalize(), turn_count])
	if has_next:
		await _pause(4.0)
		watch_index += 1
		get_tree().reload_current_scene()
	elif autoplay and watch_seeds.is_empty():
		get_tree().quit(0)


func _return_to_map(summary: Dictionary) -> void:
	if journey == null:
		journey = WorldTravel.new(db, state.rng.seed)
	var screen := load("res://scenes/world.tscn").instantiate() as WorldScreen
	screen.journey = journey
	screen.reveal_from = journey.completed
	journey.accept_result(state, summary)
	get_tree().change_scene_to_node(screen)


func _restart() -> void:
	if journey == null:
		get_tree().reload_current_scene()
	else:
		var battle: Node = load("res://scenes/battle.tscn").instantiate()
		battle.journey = journey
		get_tree().change_scene_to_node(battle)


# --- player turn -----------------------------------------------------------

## "JP +100 · Squire: Lincs, Imani · Chemist: Pip" from BattleState.end_battle's "jp" entries.
static func jp_line(data: GameData, entries: Array) -> String:
	var by_job := {}
	for e: Dictionary in entries:
		var job := Jobs.job_name(data, str(e.job))
		var names: Array = by_job.get_or_add(job, [])
		names.append(str(e.name))
	var parts := PackedStringArray(["JP +%d" % int(entries[0].jp)])
	for job: String in by_job:
		parts.append("%s: %s" % [job, ", ".join(PackedStringArray(by_job[job]))])
	return " · ".join(parts)


## "Healing Potion ×2, Javelin" in the order first found.
func _item_list(ids: PackedStringArray) -> String:
	var counts := {}
	for id in ids:
		counts[id] = int(counts.get(id, 0)) + 1
	var parts := PackedStringArray()
	for id: String in counts:
		var item_name := str(db.get_record("items", id).get("name", id))
		parts.append(item_name if counts[id] == 1 else "%s ×%d" % [item_name, counts[id]])
	return ", ".join(parts)


func _enter_menu() -> void:
	phase = Phase.MENU
	target_ability = ""
	target_item = ""
	target_command = ""
	_clear_marks()
	hud.hide_forecast()
	var caster := state.taunt_target(actor)
	hud.show_message("Taunted! Attack only %s." % caster.display_name if caster != null else "%s's turn" % actor.display_name)
	hud.show_commands(actor.display_name, state.commands_for(actor, moved, acted))
	_refresh_hover()


func _choose_facing() -> void:
	phase = Phase.FACING
	_clear_marks()
	hud.hide_forecast()
	hud.show_message("Which way should %s face?" % actor.display_name)
	hud.show_facing()
	_refresh_hover()


func _on_command(id: String) -> void:
	if phase == Phase.FACING and BattleMap.FACINGS.has(id):
		_end_turn(BattleMap.FACINGS[id])
		return
	if phase != Phase.MENU:
		return
	match id:
		"move":
			_enter_move()
		"attack":
			_enter_target(actor.attack)
		"skill", "shield", "item", "throw":
			hud.show_options(id, state.options_for(actor, id))
		"skip":
			_choose_facing()


func _on_option(menu: String, option_id: String) -> void:
	if phase != Phase.MENU or option_id == "":
		return
	if menu in BattleState.ITEM_COMMANDS:
		_enter_item_target(option_id, menu)
	else:
		_enter_target(option_id)


func _enter_move() -> void:
	phase = Phase.MOVE
	hud.hide_menus()
	reach = state.stop_cells(actor)
	_clear_marks()
	var wet := state.is_submerged(actor.cell)
	for c in reach:
		if c != actor.cell or wet:
			_add_mark(c, MOVE_COLOR)
	hud.show_message("Move or pick your own tile to tread water" if wet else "Move: pick a blue tile")
	_point_at(actor.cell)


func _enter_target(ability_id: String) -> void:
	phase = Phase.TARGET
	target_ability = ability_id
	target_item = ""
	hud.hide_menus()
	_clear_marks()
	var ab := state.ability(ability_id)
	_aim(state.cells_in_range(actor.cell, ab), str(ab.get("name", ability_id)))


## Aiming a potion (command "item") or anything thrown ("throw"): the tiles in reach, then the
## splash and forecast for the unit under the cursor.
func _enter_item_target(item_id: String, command: String) -> void:
	phase = Phase.TARGET
	target_ability = ""
	target_item = item_id
	target_command = command
	hud.hide_menus()
	_clear_marks()
	var item_name := str(db.get_record("items", item_id).get("name", item_id))
	_aim(state.item_cells(actor, command), "%s %s" % ["Throw" if command == "throw" else "Use", item_name])


func _aim(cells: Array[Vector2i], label: String) -> void:
	var caster := state.taunt_target(actor)
	if caster != null:
		if caster.cell in cells:
			_add_mark(caster.cell, TARGET_COLOR)
			hud.show_message("%s · Taunted by %s" % [label, caster.display_name])
			_point_at(caster.cell)
		else:
			hud.show_message("Taunted by %s, out of reach." % caster.display_name)
			_point_at(actor.cell)
		return
	for c in cells:
		_add_mark(c, TARGET_COLOR)
	hud.show_message("%s: pick a target" % label)
	_point_at(actor.cell)


func _cancel() -> bool:
	if phase == Phase.MENU and hud.options_open():
		hud.hide_options()
		return true
	if not phase in [Phase.MOVE, Phase.TARGET, Phase.FACING]:
		return false
	if phase == Phase.FACING and moved and (acted or state.is_submerged(actor.cell)):
		return false
	_enter_menu()
	return true


func _on_cell_clicked(c: Vector2i) -> void:
	if phase == Phase.MOVE and c == actor.cell and state.is_submerged(c):
		_choose_facing()
	elif phase == Phase.MOVE and reach.has(c) and c != actor.cell:
		phase = Phase.BUSY
		_clear_marks()
		hud.hide_menus()
		await _move_unit(actor, Pathfinder.path_to(state.full_reach(actor), c))
		moved = true
		_after_action()
	elif phase == Phase.TARGET and target_item != "":
		if state.can_use_item(actor, c, target_item, target_command):
			phase = Phase.BUSY
			_clear_marks()
			hud.hide_menus()
			hud.hide_forecast()
			acted = await _use_item(actor, c, target_item, target_command)
			_after_action()
	elif phase == Phase.TARGET:
		var target := state.unit_at(c)
		if target != null and state.can_target(actor, target, state.ability(target_ability)):
			phase = Phase.BUSY
			_clear_marks()
			hud.hide_menus()
			hud.hide_forecast()
			acted = await _use_ability(actor, target, target_ability)
			_after_action()


func _after_action() -> void:
	if await _check_over():
		return
	if not actor.is_alive():  # story events can remove the actor
		_end_turn(actor.facing)
	elif moved and (acted or state.is_submerged(actor.cell)):
		_choose_facing()
	else:
		_enter_menu()


# --- AI turn ---------------------------------------------------------------

## AI allies show their command menu while they choose, so the player sees what a
## seasoned job can do. Enemies just act.
func _run_ai_turn() -> void:
	phase = Phase.BUSY
	var u := actor
	var show_menu := u.team == "player"
	hud.show_message(("%s's turn" if u.team == "player" else "Enemy: %s") % u.display_name)
	await _pause(0.35)
	var plan := BattleAI.plan(state, u)
	var title := "%s (AI)" % u.display_name
	if show_menu:
		hud.show_commands(title, state.commands_for(u, false, false), true)
		await _pause(AI_STEP)
	if plan.cell != u.cell:
		if show_menu:
			hud.highlight("move")
			_mark_cells(state.stop_cells(u).keys(), MOVE_COLOR, u.cell)
			await _pause(AI_STEP)
		_clear_marks()
		await _move_unit(u, Pathfinder.path_to(state.full_reach(u), plan.cell))
		moved = true
	var target: BattleUnit = plan.target
	if target != null:
		var ability_id: String = plan.ability
		if show_menu:
			hud.show_commands(title, state.commands_for(u, moved, false), true)
			hud.highlight(plan.menu)
			if plan.menu == "skill" or plan.menu == "shield":
				await _pause(AI_STEP)
				hud.show_options(plan.menu, state.options_for(u, plan.menu), true)
				hud.highlight(ability_id)
			_mark_cells(state.cells_in_range(u.cell, state.ability(ability_id)), TARGET_COLOR)
			hud.show_forecast(u, target, str(state.ability(ability_id).get("name", ability_id)), state.forecast(u, target, ability_id))
			await _pause(AI_STEP * 1.6)
		_clear_marks()
		hud.hide_forecast()
		acted = await _use_ability(u, target, ability_id)
	if await _check_over():
		return
	if show_menu and u.is_alive() and not (moved and acted) and not state.is_submerged(u.cell):
		hud.show_commands(title, state.commands_for(u, moved, acted), true)
		hud.highlight("skip")
		await _pause(AI_STEP)
	hud.hide_menus()
	_end_turn(state.facing_toward_foes(u))


# --- actions ---------------------------------------------------------------

## A flight has no intermediate footfalls. Rise above the highest obstacle along
## the route, glide across, then settle over the destination ring.
func _fly(u: BattleUnit, from: Vector2i, to: Vector2i) -> void:
	var node: Node3D = unit_nodes[u.id]
	var a := MapBuilder.cell_to_world(map, from)
	var b := MapBuilder.cell_to_world(map, to)
	var distance := Vector2(from).distance_to(Vector2(to))
	var altitude := maxf(a.y, b.y) + 0.5 + 0.15 * distance
	var samples := ceili(distance * 4)
	for i in range(1, samples):
		var cell := Vector2i(Vector2(from).lerp(Vector2(to), float(i) / samples).round())
		if cell == from or cell == to or not map.in_bounds(cell):
			continue
		var tree: bool = db.get_record("terrain", map.terrain_at(cell)).get("prop", "") == "tree"
		var clearance := 3.6 if tree else (1.8 if state.unit_at(cell) else 0.6)
		altitude = maxf(altitude, MapBuilder.top_y(map.height_at(cell)) + clearance)
	node.rotation.y = atan2(b.x - a.x, b.z - a.z)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		var p := a.lerp(b, smoothstep(0.2, 0.8, t))
		p.y = lerpf(a.y, altitude, smoothstep(0.0, 0.3, t))
		p.y = lerpf(p.y, b.y, smoothstep(0.7, 1.0, t))
		node.position = p, 0.0, 1.0, 0.28 + distance * 0.1 + (altitude - minf(a.y, b.y)) * 0.08)
	await tw.finished


func _move_unit(u: BattleUnit, path: Array[Vector2i]) -> void:
	var node: Node3D = unit_nodes[u.id]
	_walk(u, true)
	for i in range(1, path.size()):
		if u.move_pattern == "fly":
			await _fly(u, path[i - 1], path[i])
			if u.team == "player":
				_touch_pickups(path[i])
			continue
		var a := MapBuilder.cell_to_world(map, path[i - 1])
		var b := MapBuilder.cell_to_world(map, path[i])
		u.facing = path[i] - path[i - 1]
		_refresh_unit(u)
		var start := float(state.is_submerged(path[i - 1]))
		var end := float(state.is_submerged(path[i]))
		_set_immersion(u, start)
		var arc := 0.04 if start == 1.0 and end == 1.0 else 0.25
		var peak := (a + b) * 0.5 + Vector3.UP * (arc + absf(b.y - a.y) * 0.6)
		var tw := create_tween()
		tw.tween_method(func(t: float) -> void:
			node.position = a.lerp(peak, t).lerp(peak.lerp(b, t), t)
			_set_immersion(u, lerpf(start, end, t)), 0.0, 1.0, 0.16)
		await tw.finished
		if u.team == "player":
			_touch_pickups(path[i])
	_walk(u, false)
	var picked := state.move_unit(u, path)
	_refresh_unit(u)
	hud.set_actor(u, db, state.is_submerged(u.cell))
	_focus_camera(u.cell)
	await _show_pickups(picked)


func _use_ability(u: BattleUnit, target: BattleUnit, ability_id: String) -> bool:
	var label := str(state.ability(ability_id).get("name", ability_id))
	var out := state.perform(u, target, ability_id)
	if not out.valid:
		return false
	_refresh_unit(u)
	hud.show_message("%s: %s → %s" % [u.display_name, label, target.display_name])
	await _lunge(u, target, out.kind == "physical")
	for result: Dictionary in out.results:
		_show_outcome(result.unit, result)
	if int(out.drain) > 0:
		_float_text(u, "+%d HP" % out.drain, Color(0.4, 1.0, 0.5))
		_refresh_unit(u)
	if str(out.stole) != "":
		hud.show_message("%s stole %s!" % [u.display_name, db.get_record("items", out.stole).get("name", out.stole)])
	hud.set_actor(actor, db, state.is_submerged(actor.cell))
	hud.set_timeline(state.timeline())
	await _pause(0.7)
	await _after_knockouts(u, out.results)
	return true


## Uses or throws an item at the unit on center. Everyone in the splash shows their result.
func _use_item(u: BattleUnit, center: Vector2i, item_id: String, command: String) -> bool:
	var target := state.unit_at(center)
	var item_name := str(db.get_record("items", item_id).get("name", item_id))
	var out := state.use_item(u, center, item_id, command)
	if not out.valid:
		return false
	_refresh_unit(u)
	hud.show_message("%s: %s %s → %s" % [u.display_name, "Throw" if command == "throw" else "Use", item_name, target.display_name])
	if command == "throw":
		await _throw_arc(u.cell, center)
	elif target != u:
		await _lunge(u, target)
	for result: Dictionary in out.results:
		_show_outcome(result.unit, result)
	hud.set_actor(actor, db, state.is_submerged(actor.cell))
	hud.set_timeline(state.timeline())
	await _pause(0.8)
	await _after_knockouts(u, out.results)
	return true


func _after_knockouts(u: BattleUnit, results: Array) -> void:
	for out: Dictionary in results:
		if not out.ko:
			continue
		var target: BattleUnit = out.unit
		if target.is_undead():
			hud.show_message("%s is down! Undead units cannot be revived." % target.display_name)
		elif target.team == "player":
			hud.show_message("%s is knocked out! %d turns to revive them." % [target.display_name, target.ko_turns])
		else:
			hud.show_message("%s is down!" % target.display_name)
		await _pause(0.5)
		await _run_events("ko:" + target.data_id, state.knockout_context(u, target))


## Floating text for one result from BattleState.perform or use_item.
func _show_outcome(target: BattleUnit, out: Dictionary) -> void:
	var text := ""
	var color := Color(1, 0.95, 0.8)
	match str(out.kind) if out.hit else "failed":
		"failed":
			text = str(out.outcome).capitalize() + "!"
			color = Color(0.75, 0.85, 1.0)
		"revive":
			text = "Revived!" if out.revived else "No effect"
			color = Color(0.5, 1.0, 0.7)
		"guard":
			text = "Shield up"
			color = GOLD
		"steal":
			text = "Stolen!"
			color = GOLD
		"status":
			text = str(out.get("status", "")).capitalize() if str(out.get("status", "")) != "" else "No effect"
			color = Color(0.85, 0.7, 1.0)
		"heal":
			if out.amount > 0:
				text = "+%d HP" % out.change
			color = Color(0.4, 1.0, 0.5)
		_:
			text = str(-out.change)
			if out.crit:
				text += " Critical!"
				color = Color(1, 0.7, 0.3)
			elif out.side != "front" and str(out.kind) == "physical":
				text += " (%s)" % out.side
			if out.kind == "harm":
				text += "\nUndead!"
				color = Color(0.85, 0.6, 1.0)
			elif out.friendly:
				text += "\nFriendly fire!"
				color = Color(1, 0.65, 0.3)
	if str(out.get("status", "")) != "" and str(out.kind) != "status":
		text += "\n" + str(out.status).capitalize()
	if out.mp_change > 0 or text == "":
		text += ("\n" if text != "" else "") + "+%d MP" % out.mp_change
	_float_text(target, text, color)
	_refresh_unit(target)


# --- story events ----------------------------------------------------------

func _run_events(trigger: String, ctx: Dictionary = {}) -> void:
	var events := state.take_events(trigger)
	if events.is_empty():
		return
	hud.hide_menus()
	hud.hide_forecast()
	_clear_marks()
	skip_dialog = false
	for ev in events:
		for cmd in ev.get("do", []):
			await _play_command(cmd, ctx)
	skip_dialog = false
	_refresh_all()
	hud.set_timeline(state.timeline())


func _play_command(cmd: Dictionary, ctx: Dictionary) -> void:
	if cmd.has("say"):
		var who := str(cmd.say)
		var u := state.resolve_unit(who, ctx)
		if u != null and u.on_field():
			_focus_camera(u.cell)
		var team := u.team if u != null else str(db.get_record("units", who).get("team", "player"))
		var speaker := "" if who == "tip" else state.speaker_name(who, ctx)
		if who == "narrator":
			speaker = "…"
		# The speaker's chat-bubble face for the mood, drawn in the gear they wear right now.
		var face_id := u.data_id if u != null else who
		var worn := u.equipment if u != null else PackedStringArray(db.get_record("units", who).get("equipment", []))
		var job := u.job if u != null else str(db.get_record("units", who).get("job", ""))
		var face := art.dressed_face(art.dressed(db, face_id, job, worn, false), str(cmd.get("mood", "neutral")))
		await _say(speaker, str(cmd.get("text", "")), TEAM_COLORS.get(team, Color.WHITE).lightened(0.35), face)
		return
	if cmd.has("wait"):
		await _pause(float(cmd.wait))
		return
	if cmd.has("focus"):
		var f := state.resolve_unit(str(cmd.focus), ctx)
		if f != null:
			_focus_camera(f.cell)
			await _pause(0.4)
		return
	var res := state.apply_command(cmd, ctx)
	match str(res.get("type", "")):
		"steal":
			if res.ok:
				var item_name := str(db.get_record("items", res.item).get("name", res.item))
				var by: BattleUnit = res.by
				_focus_camera(by.cell)
				_float_text(by, "Stole the %s!" % item_name, GOLD)
				hud.show_message("%s stole the %s!" % [by.display_name, item_name])
				hud.set_actor(by, db, state.is_submerged(by.cell))
				_refresh_unit(res.from)
				await _pause(1.2)
		"flee":
			await _run_off(res.unit, res.path)
		"arrive":
			if res.unit != null:
				_add_unit_node(res.unit)
				await _drop_in(res.unit)


func _say(speaker: String, text: String, color: Color, face: Texture2D = null) -> void:
	if skip_dialog:
		return
	var before := phase
	phase = Phase.DIALOG
	hud.show_dialog(speaker, text, color, face)
	if autoplay:
		await _pause(1.0 + text.length() * 0.035)  # time to read it when watching
	else:
		await _advance
	hud.hide_dialog()
	if phase == Phase.DIALOG:
		phase = before


func _run_off(u: BattleUnit, path: Array[Vector2i]) -> void:
	var node: Node3D = unit_nodes[u.id]
	node.visible = true
	hud.show_message("%s runs off!" % u.display_name)
	_walk(u, true)
	for i in range(1, path.size()):
		if u.move_pattern == "fly":
			u.facing = BattleState.axis_toward(Vector2(path[i] - path[i - 1]))
			await _fly(u, path[i - 1], path[i])
			continue
		var tw := create_tween()
		tw.tween_property(node, "position", MapBuilder.cell_to_world(map, path[i]), 0.09)
		var start := float(state.is_submerged(path[i - 1]))
		var end := float(state.is_submerged(path[i]))
		tw.parallel().tween_method(func(t: float) -> void: _set_immersion(u, t), start, end, 0.09)
		u.facing = path[i] - path[i - 1]
		node.rotation.y = atan2(float(u.facing.x), float(u.facing.y))
		await tw.finished
	var fade := create_tween()
	fade.tween_property(node, "position", node.position + Vector3(u.facing.x, 0.4, u.facing.y) * 1.2, 0.25)
	await fade.finished
	_walk(u, false)
	node.visible = false


func _drop_in(u: BattleUnit) -> void:
	var node: Node3D = unit_nodes[u.id]
	var goal := node.position
	node.position = goal + Vector3.UP * 5.0
	_focus_camera(u.cell)
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(node, "position", goal, 0.45)
	await tw.finished
	_float_text(u, "%s joins the battle!" % u.display_name, GOLD)
	hud.show_message("%s joins the battle!" % u.display_name)
	hud.set_timeline(state.timeline())
	await _pause(0.8)


# --- pickups ---------------------------------------------------------------

## Draws gems and chests that are on the field and removes the ones picked up. The lucky tile
## stays hidden.
func _sync_pickups() -> void:
	var live := {}
	for p in state.pickups:
		if p.kind == "lucky":
			continue
		live[p.id] = true
		if not pickup_nodes.has(p.id):
			var node := _make_gem(p) if p.kind == "gem" else _make_chest()
			node.position = MapBuilder.cell_to_world(map, p.cell)
			pickups_root.add_child(node)
			pickup_nodes[p.id] = node
	for id: int in pickup_nodes.keys():
		if not live.has(id):
			var node: Node3D = pickup_nodes[id]
			pickup_nodes.erase(id)
			node.queue_free()


## A party member steps on a tile: what lies there sparkles and vanishes. The rules roll it once
## the move ends (BattleState.move_unit).
func _touch_pickups(c: Vector2i) -> void:
	for p in state.pickups_at(c):
		_sparkle(MapBuilder.cell_to_world(map, c), GOLD if p.kind != "gem" else Color(0.7, 0.9, 1.0))
		var node: Node3D = pickup_nodes.get(p.id)
		if node != null:
			node.visible = false


## What a move picked up, one find at a time.
func _show_pickups(picked: Array[Dictionary]) -> void:
	for found in picked:
		var u: BattleUnit = found.unit
		var p: Dictionary = found.pickup
		var item := str(found.item)
		var item_name := str(db.get_record("items", item).get("name", item))
		var source := ""
		match str(p.kind):
			"gem":
				source = "%s claims %s's gem" % [u.display_name, p.from]
			"lucky":
				source = "%s found the lucky tile" % u.display_name
			_:
				source = "%s opens a chest" % u.display_name
		if item == "":
			_float_text(u, "Empty", Color(0.8, 0.8, 0.85))
			hud.show_message("%s. Nothing inside." % source)
		else:
			_float_text(u, "+ " + item_name, GOLD)
			hud.show_message("%s: %s!" % [source, item_name])
		await _pause(0.9)
	_sync_pickups()


## A low-poly gem that bobs and turns above the tile, tinted by the fallen unit's side.
func _make_gem(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Gem_%d" % p.id
	var spin := Node3D.new()
	root.add_child(spin)
	var mesh := SphereMesh.new()
	mesh.radial_segments = 4
	mesh.rings = 2
	mesh.radius = 0.18
	mesh.height = 0.5
	var mat := StandardMaterial3D.new()
	var tint: Color = GEM_COLORS.get(str(p.team), GEM_COLORS.player)
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 0.8
	mat.metallic = 0.3
	mat.roughness = 0.2
	var gem := _mesh(spin, mesh, Vector3(0, 0.75, 0), mat)
	gem.name = "Crystal"
	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.2
	disc.bottom_radius = 0.2
	disc.height = 0.01
	shadow.mesh = disc
	var shade := StandardMaterial3D.new()
	shade.albedo_color = Color(0, 0, 0, 0.35)
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = shade
	shadow.position.y = 0.02
	root.add_child(shadow)
	var turn := spin.create_tween().set_loops()
	turn.tween_property(spin, "rotation:y", TAU, 2.4).from(0.0)
	var bob := gem.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(gem, "position:y", 0.85, 0.9)
	bob.tween_property(gem, "position:y", 0.75, 0.9)
	spin.scale = Vector3.ONE * 0.1
	spin.create_tween().tween_property(spin, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return root


## A small wooden chest with a gold band.
func _make_chest() -> Node3D:
	var root := Node3D.new()
	root.name = "Chest"
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.28, 0.14)
	var trim := StandardMaterial3D.new()
	trim.albedo_color = GOLD
	trim.metallic = 0.6
	trim.roughness = 0.35
	var body := BoxMesh.new()
	body.size = Vector3(0.56, 0.3, 0.38)
	_mesh(root, body, Vector3(0, 0.15, 0), wood)
	var lid := BoxMesh.new()
	lid.size = Vector3(0.6, 0.14, 0.42)
	_mesh(root, lid, Vector3(0, 0.37, 0), wood)
	var band := BoxMesh.new()
	band.size = Vector3(0.08, 0.46, 0.44)
	_mesh(root, band, Vector3(0, 0.23, 0), trim)
	var lock := BoxMesh.new()
	lock.size = Vector3(0.1, 0.1, 0.04)
	_mesh(root, lock, Vector3(0, 0.27, 0.22), trim)
	root.rotation.y = deg_to_rad(15.0)
	return root


## A little puff of smoke where a body vanishes.
func _puff(at: Vector3) -> void:
	for i in 7:
		var smoke := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.16
		ball.height = 0.32
		smoke.mesh = ball
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.82, 0.82, 0.86, 0.85)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smoke.material_override = mat
		var angle := TAU * i / 7.0
		smoke.position = at + Vector3(0, 0.35, 0)
		add_child(smoke)
		var drift := Vector3(cos(angle) * 0.45, 0.35 + 0.1 * (i % 3), sin(angle) * 0.45)
		var tw := smoke.create_tween().set_parallel()
		tw.tween_property(smoke, "position", smoke.position + drift, 0.6).set_ease(Tween.EASE_OUT)
		tw.tween_property(smoke, "scale", Vector3.ONE * 2.2, 0.6)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.6)
		tw.chain().tween_callback(smoke.queue_free)


## Glints rising from a tile when something is picked up.
func _sparkle(at: Vector3, color: Color) -> void:
	for i in 6:
		var glint := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.05
		ball.height = 0.1
		glint.mesh = ball
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glint.material_override = mat
		var angle := TAU * i / 6.0
		glint.position = at + Vector3(cos(angle) * 0.25, 0.2, sin(angle) * 0.25)
		add_child(glint)
		var tw := glint.create_tween().set_parallel()
		tw.tween_property(glint, "position:y", glint.position.y + 1.0, 0.7)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.7)
		tw.chain().tween_callback(glint.queue_free)


## A thrown item flies in an arc from one tile to another.
func _throw_arc(from: Vector2i, to: Vector2i) -> void:
	var a := MapBuilder.cell_to_world(map, from) + Vector3.UP * 0.9
	var b := MapBuilder.cell_to_world(map, to) + Vector3.UP * 0.6
	var peak := (a + b) * 0.5 + Vector3.UP * (1.0 + a.distance_to(b) * 0.15)
	var thrown := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.09
	ball.height = 0.18
	thrown.mesh = ball
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.9, 0.8)
	thrown.material_override = mat
	thrown.position = a
	add_child(thrown)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void: thrown.position = a.lerp(peak, t).lerp(peak.lerp(b, t), t), 0.0, 1.0, 0.35)
	await tw.finished
	thrown.queue_free()


# --- input -----------------------------------------------------------------

func _input(event: InputEvent) -> void:
	# Block mouse presses before GUI dispatch in controller mode. Keep Pause accessible.
	if settings.controller and event is InputEventMouseButton and not hud.over_pause_button(event.position):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not autoplay and event.is_action_pressed("pause_game"):
		_open_pause()
		return
	if event.is_action_pressed("battle_escape"):
		if not autoplay and not _cancel():
			_open_pause()
		return
	if event.is_action_pressed("rotate_left"):
		_rotate_camera(-1)
		return
	if event.is_action_pressed("rotate_right"):
		_rotate_camera(1)
		return
	if phase == Phase.OVER and event.is_action_pressed("replay"):
		watch_index = 0
		_restart()
		return
	if phase == Phase.DIALOG:
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		if click or event.is_action_pressed("ui_accept"):
			hud.advance_dialog()
		elif event.is_action_pressed("ui_cancel"):
			skip_dialog = true
			_advance.emit()
		return
	if event.is_action_pressed("ui_cancel"):
		_cancel()
	elif event.is_action_pressed("zoom_in"):
		_zoom(true)
	elif event.is_action_pressed("zoom_out"):
		_zoom(false)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_zoom(true)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom(false)
			MOUSE_BUTTON_RIGHT:
				_cancel()
			MOUSE_BUTTON_LEFT:
				var c: Variant = _cell_at(event.position)
				if c != null:
					_on_cell_clicked(c)
	elif event is InputEventMouseMotion and not settings.controller:
		_point_at(_cell_at(event.position), true)
	elif phase in [Phase.MOVE, Phase.TARGET]:
		_board_input(event)


func _zoom(closer: bool) -> void:
	camera.size = clampf(camera.size * (0.9 if closer else 1.1), 4.0, 60.0)
	_refresh_hover()


func _board_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		if _cursor != BattleState.NOWHERE:
			_on_cell_clicked(_cursor)
		return
	for action: String in GameSettings.DIRECTIONS:
		if GameSettings.step_pressed(event, action):
			# Four adjacent squares project diagonally. Up picks upper left, right
			# picks upper right, etc. Each camera turn shifts the grid by 90 degrees.
			var dir := Vector2(GameSettings.DIRECTIONS[action]).rotated(-(cam_turns + 1) * PI / 2)
			var start := actor.cell if _cursor == BattleState.NOWHERE else _cursor
			var next := start + Vector2i(dir.round())
			if map.in_bounds(next):
				_point_at(next)
			return


## Shows the tile and unit under the mouse or grid cursor, plus the forecast while aiming.
func _point_at(c: Variant, from_mouse: bool = false) -> void:
	_mouse_aim = from_mouse
	_cursor = c if c != null else BattleState.NOWHERE
	# The gold turn ring already marks the actor while picking a facing.
	hover_mark.visible = c != null and not (phase == Phase.FACING and c == actor.cell)
	if c == null:
		hud.clear_hover()
		hud.hide_forecast()
		return
	hover_mark.position = MapBuilder.cell_to_world(map, c) + Vector3.UP * 0.03
	var u := state.unit_at(c)
	hud.set_hover(c, map, db, u)
	MapBuilder.clear(area_root)
	if phase == Phase.TARGET and target_item != "":
		var entries := state.forecast_item(actor, c, target_item, target_command)
		if entries.is_empty():
			hud.hide_forecast()
			return
		for cell in state.item_area(c, target_item, actor):
			var mark := _make_mark(AREA_COLOR)
			mark.position = MapBuilder.cell_to_world(map, cell) + Vector3.UP * 0.04
			area_root.add_child(mark)
		var verb := "Throw" if target_command == "throw" else "Use"
		hud.show_item_forecast(actor, "%s %s" % [verb, db.get_record("items", target_item).get("name", target_item)], entries)
	elif phase == Phase.TARGET:
		var ab := state.ability(target_ability)
		if u != null and state.can_target(actor, u, ab) and int(ab.get("area", 0)) > 0:
			for cell in state.area_cells(c, int(ab.area), actor):
				var mark := _make_mark(AREA_COLOR)
				mark.position = MapBuilder.cell_to_world(map, cell) + Vector3.UP * 0.04
				area_root.add_child(mark)
		if u != null and state.can_target(actor, u, ab):
			hud.show_forecast(actor, u, str(ab.get("name", target_ability)), state.forecast(actor, u, target_ability))
		else:
			hud.hide_forecast()


## Re-reads the hover after the board changed, so HP and forecasts are never stale.
func _refresh_hover() -> void:
	if not _mouse_aim and phase in [Phase.MOVE, Phase.TARGET] and _cursor != BattleState.NOWHERE:
		_point_at(_cursor)
	elif not settings.controller and get_viewport().gui_get_hovered_control() == null:
		_point_at(_cell_at(get_viewport().get_mouse_position()), true)
	else:
		_point_at(null)


# --- visuals ---------------------------------------------------------------

func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _lunge(u: BattleUnit, target: BattleUnit, attack := false) -> void:
	if target == u:
		return
	var node: Node3D = unit_nodes[u.id]
	var home := node.position
	var toward := (MapBuilder.cell_to_world(map, target.cell) - home).normalized() * 0.3
	var model := node.get_node("Body") as BattleModel
	var tw := create_tween()
	tw.tween_property(node, "position", home + toward, 0.08)
	if attack:
		tw.parallel().tween_property(model, "strike", 1.0, 0.08)
	tw.tween_property(node, "position", home, 0.12)
	if attack:
		tw.parallel().tween_property(model, "strike", 0.0, 0.12)
	await tw.finished


func _float_text(u: BattleUnit, text: String, color: Color) -> void:
	if not settings.options.numbers:
		return
	var label := Label3D.new()
	label.text = text
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.01
	label.outline_size = 10
	label.render_priority = 4
	label.outline_render_priority = 3
	label.position = MapBuilder.cell_to_world(map, u.cell) + Vector3.UP * 1.3
	add_child(label)
	var tw := create_tween().set_parallel()
	tw.tween_property(label, "position:y", label.position.y + 0.8, 1.0)
	tw.tween_property(label, "modulate:a", 0.0, 0.8).set_delay(0.5)
	tw.chain().tween_callback(label.queue_free)


func _make_ring() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.46
	torus.outer_radius = 0.51
	mi.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = GOLD
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.04
	add_child(mi)
	return mi


## Marks of one color share a mesh and material, so a move range costs no new resources.
func _make_mark(color: Color) -> MeshInstance3D:
	if _mark_mesh == null:
		_mark_mesh = PlaneMesh.new()
		_mark_mesh.size = Vector2(0.96, 0.96)
	if not _mark_materials.has(color):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://src/battle/tile_mark.gdshader")
		mat.set_shader_parameter("tint", color)
		_mark_materials[color] = mat
	var mi := MeshInstance3D.new()
	mi.mesh = _mark_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _mark_materials[color]
	return mi


func _add_mark(c: Vector2i, color: Color) -> void:
	var mark := _make_mark(color)
	mark.position = MapBuilder.cell_to_world(map, c) + Vector3.UP * 0.02
	marks_root.add_child(mark)


func _mark_cells(cells: Array, color: Color, skip: Vector2i = Vector2i(-1, -1)) -> void:
	_clear_marks()
	for c in cells:
		if c != skip:
			_add_mark(c, color)


func _clear_marks() -> void:
	MapBuilder.clear(marks_root)
	MapBuilder.clear(area_root)


func _rotate_camera(dir: int) -> void:
	cam_turns += dir
	if settings.options.camera == "Instant":
		cam_pivot.rotation_degrees.y = 45.0 + 90.0 * cam_turns
		_refresh_hover()
		return
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(cam_pivot, "rotation_degrees:y", 45.0 + 90.0 * cam_turns, 0.35)
	tw.tween_callback(_refresh_hover)


## Keep the active unit in view even if it crosses the map alone.
func _focus_camera(c: Vector2i) -> void:
	var subject := MapBuilder.cell_to_world(map, c) + Vector3.UP * 0.7
	var offset := (_fight_center() - subject) * 0.5
	var goal := subject + offset.limit_length(camera.size * 0.22)
	if camera.size >= _overview_size:
		goal = _overview_center
	if settings.options.camera == "Instant":
		cam_pivot.position = goal
		_refresh_hover()
		return
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(cam_pivot, "position", goal, 0.4)
	tw.tween_callback(_refresh_hover)


## The middle of everyone still standing on the field, at the camera's look height.
func _fight_center() -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for u in state.units:
		if u.on_field() and not u.is_down():
			sum += MapBuilder.cell_to_world(map, u.cell)
			count += 1
	var mid := sum / count if count > 0 else MapBuilder.center(map)
	return Vector3(mid.x, focus_height, mid.z)


## The cell under the mouse. A standing unit's body counts as its cell, so pointing
## at a unit picks that unit and not the tile behind it.
func _cell_at(screen_pos: Vector2) -> Variant:
	var picked: Variant = null
	var nearest := INF
	var forward := -camera.global_transform.basis.z
	for u in state.units:
		if not u.is_alive() or not unit_nodes.has(u.id):
			continue
		var node: Node3D = unit_nodes[u.id]
		var tall := (node.get_node("Body") as BattleModel).height
		if state.is_submerged(u.cell):
			tall = 0.4
		var feet := camera.unproject_position(node.global_position)
		var head := camera.unproject_position(node.global_position + Vector3.UP * tall)
		var half_width := (feet.y - head.y) * 0.3
		if screen_pos.y < head.y - half_width or screen_pos.y > feet.y or absf(screen_pos.x - feet.x) > half_width:
			continue
		var depth := forward.dot(node.global_position - camera.global_position)
		if depth < nearest:
			nearest = depth
			picked = u.cell
	if picked != null:
		return picked
	var hit := _ground.intersect_ray(camera.project_ray_origin(screen_pos), camera.project_ray_normal(screen_pos))
	return MapBuilder.cell_at(map, hit)
