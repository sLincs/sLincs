class_name GameSettings
extends RefCounted
## Local PC preferences. Keys in the file are action names, independent of the menu order.
## Each option lists its label, default and allowed values.

const PATH := "user://settings.json"
const VERSION := 1
const KEYBOARD := "Keyboard & mouse"
const CONTROLLER := "Controller"
const DEVICE := ["Input device", KEYBOARD, [KEYBOARD, CONTROLLER]]
const GAME := {
	"speed": ["Battle speed", 100, [50, 75, 100, 125, 150, 200]],
	"text": ["Dialogue speed", "Instant", ["Slow", "Normal", "Fast", "Instant"]],
	"camera": ["Camera movement", "Smooth", ["Smooth", "Instant"]],
	"numbers": ["Floating combat text", true, [false, true]],
	"timeline": ["Turn order", true, [false, true]],
	"focus": ["Pause on focus loss", false, [false, true]],
}
const DISPLAY := {
	"window": ["Window mode", "Windowed", ["Windowed", "Fullscreen"]],
	"size": ["Window size", "1600 × 900", ["1280 × 720", "1366 × 768", "1600 × 900", "1920 × 1080", "2560 × 1440"]],
	"vsync": ["Vertical sync", true, [false, true]],
	"fps": ["Frame limit", 0, [0, 30, 60, 90, 120, 144, 165, 240]],
	"msaa": ["Anti-aliasing", "4×", ["Off", "2×", "4×", "8×"]],
	"scale": ["Interface scale", 100, [90, 95, 100, 105, 110]],
	"theme": ["Menu theme", "Saddle Leather", MenuStyle.SKIN_NAMES],
	"volume": ["Master volume", 100, [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65, 70, 75, 80, 85, 90, 95, 100]],
}
# Label, keyboard key, standard PC gamepad button. The left stick also navigates.
const ACTIONS := {
	"ui_up": ["Move up", KEY_UP, JOY_BUTTON_DPAD_UP],
	"ui_down": ["Move down", KEY_DOWN, JOY_BUTTON_DPAD_DOWN],
	"ui_left": ["Move left", KEY_LEFT, JOY_BUTTON_DPAD_LEFT],
	"ui_right": ["Move right", KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT],
	"ui_accept": ["Confirm / advance", KEY_ENTER, JOY_BUTTON_A],
	"ui_cancel": ["Back / skip dialogue", KEY_BACKSPACE, JOY_BUTTON_B],
	"rotate_left": ["Rotate left", KEY_Q, JOY_BUTTON_LEFT_SHOULDER],
	"rotate_right": ["Rotate right", KEY_E, JOY_BUTTON_RIGHT_SHOULDER],
	"zoom_in": ["Zoom in", KEY_EQUAL, JOY_BUTTON_Y],
	"zoom_out": ["Zoom out", KEY_MINUS, JOY_BUTTON_X],
	"pause_game": ["Pause anywhere", KEY_P, JOY_BUTTON_START],
	"replay": ["Replay after battle", KEY_R, JOY_BUTTON_BACK],
}
const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L stick click", JOY_BUTTON_RIGHT_STICK: "R stick click",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
	JOY_BUTTON_START: "Start", JOY_BUTTON_BACK: "Select",
}
const OPTIONAL: PackedStringArray = ["theme"]  # options newer files have; older ones get the default
const DIRECTIONS := {"ui_up": Vector2i.UP, "ui_down": Vector2i.DOWN, "ui_left": Vector2i.LEFT, "ui_right": Vector2i.RIGHT}

var options := {"device": DEVICE[1]}
var keys := {}
var buttons := {}
var controller := false  # Effective battle input. Always fall back when unplugged.


func _init() -> void:
	for group: Dictionary in [GAME, DISPLAY]:
		for id in group:
			options[id] = group[id][1]
	for action in ACTIONS:
		keys[action] = ACTIONS[action][1]
		buttons[action] = ACTIONS[action][2]


func copy() -> GameSettings:
	var result := GameSettings.new()
	result.options = options.duplicate()
	result.keys = keys.duplicate()
	result.buttons = buttons.duplicate()
	return result


static func valid_binding(code: int, pad: bool) -> bool:
	if pad:
		return PAD_NAMES.has(code)
	if code in [KEY_ESCAPE, KEY_TAB, KEY_CTRL, KEY_ALT, KEY_META, KEY_SHIFT, KEY_UNKNOWN]:
		return false
	return code >= KEY_SPACE and code < KEY_UNKNOWN and OS.find_keycode_from_string(OS.get_keycode_string(code)) == code


func binding(action: String, pad: bool) -> String:
	if pad:
		return PAD_NAMES[buttons[action]]
	match keys[action]:
		KEY_EQUAL: return "="
		KEY_MINUS: return "−"
	return OS.get_keycode_string(keys[action])


func hint(action: String) -> String:
	return binding(action, controller)


func direction_hint() -> String:
	if controller:
		return "Left stick"
	for action in DIRECTIONS:
		if keys[action] != ACTIONS[action][1]:
			return "%s/%s/%s/%s" % [hint("ui_up"), hint("ui_left"), hint("ui_down"), hint("ui_right")]
	return "Arrows"


## A stick sends many motion events during a single tilt. Only step once per press.
static func step_pressed(event: InputEvent, action: String) -> bool:
	if event is InputEventJoypadMotion:
		return Input.is_action_just_pressed_by_event(action, event)
	return event.is_action_pressed(action, true)


## Swapping keeps every action reachable, even when exchanging the two confirm buttons.
func rebind(action: String, code: int, pad: bool) -> String:
	var bindings := buttons if pad else keys
	var other: Variant = bindings.find_key(code)
	if other != null and other != action:
		bindings[other] = bindings[action]
		bindings[action] = code
		return "Swapped with %s." % ACTIONS[other][0]
	bindings[action] = code
	return ""


# --- input -----------------------------------------------------------------

## Use the same fixed navigation as Party in pause menus. It stays available even if a
## controller is unplugged or a player needs to fix a binding.
func install_menu_inputs() -> void:
	InputMap.load_from_project_settings()
	InputMap.add_action("pause_game")
	_add_key("pause_game", keys.pause_game)
	_add_button("pause_game", buttons.pause_game)


func install_battle_inputs(connected: bool = not Input.get_connected_joypads().is_empty()) -> void:
	controller = options.device == CONTROLLER and connected
	for action: String in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		if controller:
			_add_button(action, buttons[action])
		else:
			_add_key(action, keys[action])
	if controller:
		for action: String in DIRECTIONS:
			var dir: Vector2i = DIRECTIONS[action]
			var stick := InputEventJoypadMotion.new()
			stick.device = -1
			stick.axis = JOY_AXIS_LEFT_X if dir.x else JOY_AXIS_LEFT_Y
			stick.axis_value = dir.x + dir.y
			InputMap.action_add_event(action, stick)
	else:
		_add_button("pause_game", JOY_BUTTON_START)
		for key: int in [KEY_SPACE, KEY_KP_ENTER]:
			if not key in keys.values():
				_add_key("ui_accept", key)
	if not InputMap.has_action("battle_escape"):
		InputMap.add_action("battle_escape")
		_add_key("battle_escape", KEY_ESCAPE)


static func _add_key(action: String, code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	InputMap.action_add_event(action, event)


static func _add_button(action: String, code: int) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.device = -1
	InputMap.action_add_event(action, event)


func apply_display(window: Window, previous: GameSettings = null) -> void:
	MenuStyle.use_skin(options.theme, window)
	window.content_scale_factor = options.scale / 100.0
	window.msaa_3d = DISPLAY.msaa[2].find(options.msaa)
	Engine.max_fps = options.fps
	AudioServer.set_bus_volume_linear(0, options.volume / 100.0)
	if DisplayServer.get_name() == "headless":
		return
	var sync := DisplayServer.VSYNC_ENABLED if options.vsync else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != sync:
		DisplayServer.window_set_vsync_mode(sync)
	# Don't undo a manual window resize when applying unrelated preferences.
	if previous and options.window == previous.options.window and options.size == previous.options.size:
		return
	if options.window == "Fullscreen":
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		var dims: PackedStringArray = options.size.split(" × ")
		var available := DisplayServer.screen_get_usable_rect(window.current_screen)
		window.size = Vector2i(int(dims[0]), int(dims[1])).min(available.size)
		window.move_to_center()


# --- persistence -----------------------------------------------------------

func read(path: String = PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return false
	var data: Variant = JsonUtil.normalize(json.data)
	if not data is Dictionary or data.get("version") != VERSION or not data.get("options") is Dictionary:
		return false
	for group: Dictionary in [{"device": DEVICE}, GAME, DISPLAY]:
		for id in group:
			if not data.options.has(id) and id in OPTIONAL:
				data.options[id] = group[id][1]  # added after the file was written
			if not data.options.get(id) in group[id][2]:
				return false
	for field: String in ["keys", "buttons"]:
		var bindings: Variant = data.get(field)
		if not bindings is Dictionary or bindings.size() != ACTIONS.size():
			return false
		var used := {}
		for action in ACTIONS:
			var code: Variant = bindings.get(action)
			if not code is int or used.has(code) or not valid_binding(code, field == "buttons"):
				return false
			used[code] = true
	options = data.options
	keys = data.keys
	buttons = data.buttons
	return true


func save(path: String = PATH) -> Error:
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var data := {"version": VERSION, "options": options, "keys": keys, "buttons": buttons}
	var written := file.store_string(JSON.stringify(data, "\t") + "\n")
	file.close()
	var check := GameSettings.new()
	if not written or not check.read(tmp):
		return ERR_FILE_CORRUPT
	# Keep the last readable copy even if the primary file was damaged.
	var backup := path + ".bak"
	var replace := check.read(path)
	if replace:
		var err := DirAccess.rename_absolute(path, backup)
		if err != OK:
			return err
	var result := DirAccess.rename_absolute(tmp, path)
	if result != OK and replace:
		DirAccess.rename_absolute(backup, path)
	return result
