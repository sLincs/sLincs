---
name: godot-engineering
description: Write, debug, test and speed up Godot 4 GDScript projects. Covers scene and node structure, signals, resources, autoloads, @tool editor code, headless command-line runs, the import cache, .uid files, Godot 3 to 4 traps and frame-time profiling. Use for any Godot code change, engine error or performance problem.
---
# Godot 4 engineering

Use the project's pinned engine build (for example `scripts/GODOT_VERSION`, or `config/features` in `project.godot`). APIs change between minor versions. Before using an unfamiliar method, check the class reference for that version: `https://docs.godotengine.org/en/<4.x>/classes/`.

## Structure

- Keep game rules in plain `RefCounted` classes or static functions with no node access. Scenes, UI and input call into them. Then rules run headless, deterministically and under test.
- Give each scene one job. Call down into children with methods. Signal up to parents. Avoid `get_parent()` chains and long absolute node paths. Wire with `%UniqueName`, `@export` node references or constructor arguments.
- Use autoloads only for real global services (settings, audio, save manager). Game state a test must reset does not belong there.
- Put content in data: JSON tables or `Resource` files with a schema and validation. Loading a `.tres` or `.res` from outside `res://` can run embedded scripts. Never load untrusted resources, such as saves, mods or downloads. Use JSON or `ConfigFile` for those.
- Large hand-edited `.tscn` diffs are hard to review and merge. Build tool panels and dynamic UI in code or in small scenes.

## GDScript habits

- Type everything: `var hp: int`, `:=` inference, `Array[Unit]`, `Dictionary[String, int]` (4.4+) and return types. Typed code fails at parse time instead of mid-game, and runs faster.
- Put `@tool` only on scripts the editor must run. Guard editor-only branches with `Engine.is_editor_hint()`. A `@tool` script's `_ready` also runs inside the editor.
- JSON numbers load as floats. Cast with `int()` where an integer is meant, and store 64-bit values as strings.
- Inject a `RandomNumberGenerator` with an explicit `seed` wherever results matter. The global `randi()` and `randf()` make tests and replays unrepeatable.
- A function that uses `await` becomes a coroutine. Callers that need its result must `await` it too. After any await, the node or target may be freed, so check `is_instance_valid()`.
- Free nodes with `queue_free()`. `RefCounted` objects free themselves, but reference cycles between them leak.

## Godot 3 → 4 traps

Old tutorials and model memory often produce Godot 3 code. Translate it.

- `yield` → `await`. `export`, `onready`, `tool` → `@export`, `@onready`, `@tool`. `setget` → `var x: int: set = _set_x`.
- `Spatial` → `Node3D`. `KinematicBody2D` → `CharacterBody2D` with the `velocity` property and `move_and_slide()` without arguments. `Reference` → `RefCounted`. `Transform` → `Transform3D`.
- `instance()` → `instantiate()`. `change_scene()` → `change_scene_to_file()`. Tween nodes → `create_tween()`.
- `connect("sig", obj, "m")` → `sig.connect(obj.m)`. Prefer `sig.emit(x)` over `emit_signal("sig", x)`.
- `File` and `Directory` → `FileAccess` and `DirAccess`. `to_json` and `parse_json` → `JSON.stringify` and `JSON.parse_string`.
- `PoolStringArray` → `PackedStringArray`. `rand_range` → `randf_range`. `stepify` → `snapped`. `deg2rad` → `deg_to_rad`. `OS.get_ticks_msec()` → `Time.get_ticks_msec()`. `rect_size` → `size`. `BUTTON_LEFT` → `MOUSE_BUTTON_LEFT`.

## Headless and command line

- `godot --headless --path <project> --import` refreshes imports and the global class cache. Run it on a fresh clone and after adding `class_name` scripts or assets. Otherwise headless scripts fail with "Identifier not declared" for classes that exist.
- `godot --headless --path <project> -s res://tool.gd -- args` runs a script that `extends SceneTree`. Read the arguments after `--` with `OS.get_cmdline_user_args()`. End with `quit(code)`: the exit code is the result.
- Run the main scene unattended with `--fixed-fps 60 --quit-after <frames>`. Runs become repeatable and bounded.
- Headless mode renders nothing. For screenshots and recordings, use a real or virtual display (see `game-qa`).
- Treat `SCRIPT ERROR`, `Parse Error` and `ERROR:` lines as failures even when the exit code is 0.
- Since 4.4, `.uid` files sit next to scripts and shaders. Commit them, and never commit `.godot/`. Move files in the editor's FileSystem dock, or move the `.uid` or `.import` file with them, so references don't break.

## Debugging

- Reproduce in the smallest scene or a headless script first. Prefer `push_error` and `push_warning` to `print`: they record the file and line.
- `assert()` runs only in debug builds. Never put side effects inside it.
- Errors about a base of type `Nil` mean a missing node path, dictionary key or uninitialized variable. "Previously freed" means a stale reference after `queue_free()` or an await.

## Performance

- At 60 fps the budget is 16.6 ms per frame. Measure before changing anything. Use the editor's Debugger → Profiler, Visual Profiler and Monitors, or `Performance.get_monitor(Performance.TIME_PROCESS)`. `--print-fps` gives a quick number.
- Time pure code headless with `Time.get_ticks_usec()` around many iterations. Use the same seed and inputs before and after.
- Usual wins: replace per-frame polling with events, cache node lookups in `@onready`, stop allocating arrays and dictionaries in `_process`, type hot code, and use packed arrays. Draw repeated meshes with `MultiMeshInstance3D`, limit shadow-casting lights and pool frequently spawned nodes.
- Turn-based AI cost grows with cells × targets × actions. Prune early, and reuse one pathfinding result per unit per turn. Spread long searches over frames with `await get_tree().process_frame` so input and animation stay smooth.
- Report the same measurement before and after.
