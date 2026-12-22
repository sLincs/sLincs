class_name FigureBooth
extends SubViewport
## Photographs a unit's 3D battle look as a standing figure for the menus. It uses the battle
## meshes with the unit's team colors, job uniform and gear, in three-quarter view on a
## transparent background. Job Assignment stands these photos on its dais. The booth takes one
## photo per frame, starting with the largest figure on screen, so the dais fills in from the
## front without a stall. Photos last as long as the booth. Headless runs (tests) take requests
## but never shoot.

const Model := preload("res://src/battle/models/battle_model.gd")
const SCALE := 2  # photo pixels per cell pixel, sharp up to 4K
const PPU := 124.0  # cell pixels (MenuStyle.Figure.CELL) per model unit, close to the 2D walk height
const FRAME := Vector2(272, 320)  # the film in cell pixels: room for Odran's plume, or a staff and shield
const FEET := Vector2(136, 288)  # where the boots stand on the film
const BORDER := 2  # clear cell pixels kept round each photo, so the edges filter cleanly
const PITCH := -16.5  # camera tilt, as on the class uniform sheet
const YAW := 18.0  # a three-quarter turn that shows both the weapon and the shield

var db: GameData
var art: CharacterArt
var live := DisplayServer.get_name() != "headless"
var _model := Model.new()
var _meshes := {}  # outfit parts, shared by every photo from this booth
var _photos := {}  # outfit key -> [Texture2D, Rect2 in cell pixels from the boots]
var _queue: Array[Array] = []  # [outfit key, unit, figure] waiting for film
var _shooting := ""  # the outfit key on film this frame


func setup(data: GameData, character_art: CharacterArt, preview_gear := false) -> FigureBooth:
	_model.preview_gear = preview_gear
	db = data
	art = character_art
	return self


func _init() -> void:
	size = Vector2i(FRAME * SCALE)
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = FRAME.y / PPU
	camera.rotation_degrees.x = PITCH
	# Slide the camera so the model's origin, between its boots, lands on FEET.
	camera.position = (camera.basis.x * (FRAME.x * 0.5 - FEET.x) + camera.basis.y * (FEET.y - FRAME.y * 0.5)) / PPU + camera.basis.z * 10.0
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a0b8e1")
	env.ambient_light_energy = 0.49
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	camera.environment = env
	add_child(camera)
	# The battle sun's color, with a cool rim light from behind.
	for lamp: Array in [[Vector3(-42, 32, 0), Color("#ffdfac"), 1.05], [Vector3(-25, -112, 0), Color("#bce4ff"), 0.67]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = lamp[0]
		light.light_color = lamp[1]
		light.light_energy = lamp[2]
		add_child(light)
	_model.rotation_degrees.y = YAW
	add_child(_model)


func _ready() -> void:
	_model.set_process(false)  # a still: the pose changes only with the outfit
	set_process(live and not _queue.is_empty())
	RenderingServer.frame_post_draw.connect(_develop)


## Same mesh cache for the static bust and full-length view.
func portrait(unit: BattleUnit, face: MenuStyle.Face) -> void:
	face.show_model(Model.outfit(db, art, unit, _meshes, _model.preview_gear))


func outfit_title(unit: BattleUnit) -> String:
	if art.has_art(unit.data_id) and db.get_record("units", unit.data_id).job == unit.job:
		return art.dressed(db, unit.data_id, unit.job, unit.equipment, false).title
	return Jobs.job_name(db, unit.job) + " gear"


## Stands unit's look on figure, at once if the booth already has it.
func photograph(unit: BattleUnit, figure: MenuStyle.Figure) -> void:
	var key := Model.outfit_key(unit)
	# An Equip cursor can cross several rows before the next photograph.
	for request: Array in _queue.duplicate():
		if not is_instance_valid(request[2]) or request[2] == figure:
			_queue.erase(request)
	figure.outfit_key = key
	if _photos.has(key):
		figure.show_photo(_photos[key][0], _photos[key][1])
		return
	_queue.append([key, unit, figure])
	set_process(live)


func _process(_delta: float) -> void:
	if _shooting != "":
		return
	var next := _largest()
	if next.is_empty():
		set_process(false)
		return
	_model.dress(db, art, next[1], _meshes)
	_shooting = next[0]
	render_target_update_mode = SubViewport.UPDATE_ONCE


## The waiting figure that stands largest on screen. Figures that left the screen drop out.
func _largest() -> Array:
	var best: Array = []
	var biggest := 0.0
	for request: Array in _queue.duplicate():
		if not is_instance_valid(request[2]) or not (request[2] as Control).is_inside_tree():
			_queue.erase(request)
			continue
		var on_screen := (request[2] as Control).get_global_transform().get_scale().x
		if on_screen > biggest:
			best = request
			biggest = on_screen
	return best


## Takes the frame just rendered off the film.
func _develop() -> void:
	if _shooting == "":
		return
	var key := _shooting
	_shooting = ""
	_print(key, get_texture().get_image())


## Crops the film to the figure and hands the photo to every figure waiting for that look.
func _print(key: String, film: Image) -> void:
	var waiting := _queue.filter(func(request: Array) -> bool: return request[0] == key)
	for request: Array in waiting:
		_queue.erase(request)
	if film == null or film.is_empty():
		return
	film.convert(Image.FORMAT_RGBA8)
	var used := film.get_used_rect()
	if not used.has_area():
		return
	used = used.grow(BORDER * SCALE).intersection(Rect2i(Vector2i.ZERO, film.get_size()))
	var crop := film.get_region(used)
	crop.generate_mipmaps()
	var rect := Rect2(Vector2(used.position) / SCALE - FEET, Vector2(used.size) / SCALE)
	if _photos.size() >= 64:
		_photos.erase(_photos.keys()[0])
	_photos[key] = [ImageTexture.create_from_image(crop), rect]
	for request: Array in waiting:
		if is_instance_valid(request[2]) and request[2].outfit_key == key:
			(request[2] as MenuStyle.Figure).show_photo(_photos[key][0], rect)
