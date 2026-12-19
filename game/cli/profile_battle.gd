extends SceneTree
## Benchmark a battle while the AI plays it: frame times, script time and what the renderer draws.
## Run with a window (a real display, or Xvfb in the cloud) and a fixed frame rate so every run
## shows the same moments of the same battle:
##   godot --path game --fixed-fps 30 -s res://cli/profile_battle.gd -- --frames=900 --watch=1
## Options: --frames=N (default 900) and --warmup=N frames to skip (default 30). Every other
## argument goes to the battle, for example --map=res://maps/x.json. Headless runs measure
## script time only.

const BATTLE := "res://scenes/battle.tscn"

var _frames := 900
var _warmup := 30
var _count := 0
var _last := 0
var _drawing := 0
var _rows: Array[PackedFloat64Array] = []
var _viewport: RID


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			_frames = int(arg.trim_prefix("--frames="))
		elif arg.begins_with("--warmup="):
			_warmup = int(arg.trim_prefix("--warmup="))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_viewport = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_viewport, true)
	change_scene_to_file(BATTLE)
	if DisplayServer.get_name() == "headless":
		process_frame.connect(func() -> void:
			_drawing = Time.get_ticks_usec()
			_sample())
	else:
		RenderingServer.frame_pre_draw.connect(func() -> void: _drawing = Time.get_ticks_usec())
		RenderingServer.frame_post_draw.connect(_sample)


## One row per drawn frame. Script time runs from the end of the last draw to the start of this one.
func _sample() -> void:
	var now := Time.get_ticks_usec()
	_count += 1
	if _count > _warmup and _last > 0:
		var info := func(kind: int, what: int) -> float:
			return float(RenderingServer.viewport_get_render_info(_viewport, kind, what))
		var visible := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
		var shadow := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
		_rows.append(PackedFloat64Array([
			(now - _last) / 1000.0,
			(_drawing - _last) / 1000.0,
			(now - _drawing) / 1000.0,
			RenderingServer.viewport_get_measured_render_time_cpu(_viewport) + RenderingServer.get_frame_setup_time_cpu(),
			RenderingServer.viewport_get_measured_render_time_gpu(_viewport),
			info.call(visible, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			info.call(shadow, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			info.call(visible, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			info.call(shadow, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			info.call(visible, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
			info.call(shadow, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
			_count,
		]))
	_last = now
	if _rows.size() == _frames:
		_report()
		quit()


func _report() -> void:
	var names := ["frame ms", "script ms", "draw ms", "render cpu ms", "render gpu ms", "draw calls", "shadow draw calls",
		"triangles", "shadow triangles", "objects", "shadow objects"]
	print("\n%d frames after %d warmup, %s" % [_rows.size(), _warmup, RenderingServer.get_current_rendering_method()])
	print("%-18s %9s %9s %9s %9s" % ["", "mean", "p50", "p95", "max"])
	for col in names.size():
		var values := PackedFloat64Array()
		for row in _rows:
			values.append(row[col])
		var total := 0.0
		for v in values:
			total += v
		values.sort()
		var at := func(q: float) -> float: return values[mini(values.size() - 1, int(q * values.size()))]
		print("%-18s %9.2f %9.2f %9.2f %9.2f" % [names[col], total / values.size(), at.call(0.5), at.call(0.95), values[-1]])
	var slow := _rows.duplicate()
	slow.sort_custom(func(a: PackedFloat64Array, b: PackedFloat64Array) -> bool: return a[0] > b[0])
	var worst := PackedStringArray()
	for row: PackedFloat64Array in slow.slice(0, 8):
		worst.append("#%d %.1f ms (script %.1f)" % [row[-1], row[0], row[1]])
	print("slowest: ", ", ".join(worst))
	var scene := current_scene
	if scene != null:
		print("nodes %d, mesh instances %d" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			scene.find_children("*", "GeometryInstance3D", true, false).size()])
