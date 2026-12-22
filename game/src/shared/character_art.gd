@tool
class_name CharacterArt
extends RefCounted
## Reads art/squires/party.json for 2D walks, map portraits, the Squires preview
## and battle model scale and gear accents. No game rule reads this.
##
## Each manifest character names its gameplay unit (`unit_id`) and lists `outfits` (keys of the
## top-level `outfits` item lists). `frames` (SpriteFrames files) and `faces` (row group in the
## portrait and bubble atlases) match `outfits` by index. Optional `scale` draws a character
## larger or smaller than the squires; every walk sheet shares one pixel scale.

const ROOT := "res://art/squires/"
const MANIFEST := ROOT + "party.json"
const SHOULDER_ROW := 129  # First armor pixel in a 160px face layer (layers.py, face_layers).
const FACE_MOODS: PackedStringArray = ["neutral", "joy", "worry"]  # the moods the 2D faces draw
const JOYFUL: PackedStringArray = ["confident", "proud", "smug", "laugh", "excited", "cheer", "relieved", "warm", "wink", "taunt", "cackle", "evil_laugh", "nod"]
const TROUBLED: PackedStringArray = ["sad", "cry", "pleading", "embarrassed", "ashamed", "nervous", "scared", "pain", "exhausted", "weak", "sigh", "surprised", "shocked"]

var characters := {}  # unit_id -> manifest entry
var outfits := {}  # outfit key -> Array of item ids
var _accents := {}  # rarity name ("Rare") -> "#RRGGBB" from rarity_accents
var _atlases := {}
var _looks := {}
var _strips := {}
var _face_layers: Array = []
var _face_path := ""
var _face_sheet: Image
var _strip_path := ""
var _strip_sheet: Image
var _textures := {}  # atlas name -> Texture2D, loaded on first use


static func load_manifest(path: String = MANIFEST) -> CharacterArt:
	var art := CharacterArt.new()
	var data: Variant = JsonUtil.load_file(path)
	if not data is Dictionary:
		return art
	art.outfits = data.get("outfits", {})
	art._accents = data.get("rarity_accents", {})
	art._atlases = data.get("atlases", {})
	if data.has("gear_layers"):
		var layout: Dictionary = JsonUtil.load_file(ROOT + str(data.gear_layers.file))
		art._strips = layout.walk
		art._face_layers = layout.faces
		art._face_path = data.gear_layers.faces
	for c: Variant in data.get("characters", []):
		if c is Dictionary and c.has("unit_id"):
			art.characters[str(c.unit_id)] = c
	return art


func has_art(unit_id: String) -> bool:
	return characters.has(unit_id)


## A presentation rule only. The full equipment list still drives stats, sets and map art.
static func bareheaded_in_battle(unit_id: String) -> bool:
	return unit_id == "lincs"


## The outfit to draw for the items a unit wears: the biggest outfit whose items are all worn,
## so the art never shows gear the unit doesn't have (Lincs without his sword gets his unarmed
## look). The first outfit when none fits, -1 without art.
func outfit_index(unit_id: String, worn: PackedStringArray) -> int:
	if not characters.has(unit_id):
		return -1
	var keys: Array = characters[unit_id].get("outfits", [])
	var best := 0
	var best_size := -1
	for i in keys.size():
		var items: Array = outfits.get(str(keys[i]), [])
		if items.size() > best_size and items.all(func(id: Variant) -> bool: return str(id) in worn):
			best = i
			best_size = items.size()
	return best


## An outfit's name for menus: "Level 1 Unarmed" for lincs-level-1-unarmed. Empty without art.
func outfit_title(unit_id: String, outfit: int) -> String:
	var keys: Array = characters.get(unit_id, {}).get("outfits", [])
	if outfit < 0 or outfit >= keys.size():
		return ""
	return str(keys[outfit]).trim_prefix(unit_id + "-").replace("-", " ").capitalize()


## World-map art and outfit titles. Keep one result per character so repeated redraws
## reuse the walk and browsing many different combinations doesn't retain every texture.
class Look:
	extends RefCounted
	var unit_id: String
	var outfit: int
	var face_outfit: int  # the outfit whose faces sit under the face layers
	var layers := PackedStringArray()
	var title: String
	var frames: SpriteFrames


## Pass false for outfit titles and atlas portraits to skip loading the walk sheet.
func dressed(db: GameData, unit_id: String, job: String, worn: PackedStringArray, with_walk := true) -> Look:
	var look := Look.new()
	look.unit_id = unit_id
	look.outfit = outfit_index(unit_id, worn)
	look.face_outfit = look.outfit
	if look.outfit < 0:
		look.title = "No character art yet"
		return look
	var character: Dictionary = characters[unit_id]
	look.title = outfit_title(unit_id, look.outfit)
	if character.has("gear") and character.job == job:
		var set_id := Party.completed_set(db, job, worn)
		if _strips.has(set_id):
			look.outfit = 0
			look.face_outfit = 0
			look.layers.append(set_id)
			look.title = db.get_record("equipment_sets", set_id).name
		else:
			look.layers = _gear_layers(db, worn, outfits[character.outfits[look.outfit]])
			look.face_outfit = _face_outfit(db, unit_id, worn, look.outfit)
			if not look.layers.is_empty():
				look.title = "%s gear" % db.get_record("jobs", job).name
			elif worn.is_empty():
				look.title = "No Armor"
	if not with_walk:
		return look
	var previous: Look = _looks.get(unit_id)
	if previous != null and previous.outfit == look.outfit and previous.layers == look.layers:
		return previous
	look.frames = walk(unit_id, look.outfit)
	if not look.layers.is_empty():
		look.frames = _layered_walk(look.frames, character.gear, look.layers)
	_looks[unit_id] = look
	return look


## Keep the original gear where there is an exact strip. All other items, even Legendary
## ones, use the job's generic piece. The sheathed weapon sits over the tunic and belt.
func _gear_layers(db: GameData, worn: PackedStringArray, baked: Array) -> PackedStringArray:
	var layers := PackedStringArray()
	var weapon := ""
	for id in worn:
		if id in baked:
			continue
		var item := db.get_record("items", id)
		var slot := str(item.get("slot", ""))
		var key := str(item.weapon_class) if slot == "weapon" else slot
		if _strips.has(id) and db.equipment_set_for(id).is_empty():
			key = id
		if not _strips.has(key):
			continue
		if slot == "weapon":
			weapon = key
		else:
			layers.append(key)
	if weapon != "":
		layers.append(weapon)
	return layers


## Original headgear drawn as a walk layer keeps the faces drawn with it: a Squire who swaps
## only the tunic still wears the leather cap in the portrait.
func _face_outfit(db: GameData, unit_id: String, worn: PackedStringArray, outfit: int) -> int:
	var keys: Array = characters[unit_id].outfits
	for id in worn:
		if db.get_record("items", id).get("slot") != "head" or id in outfits.get(str(keys[outfit]), []):
			continue
		for i in keys.size():
			if id in outfits.get(str(keys[i]), []):
				return i
	return outfit


## Strips store [atlas top, offset inside the walk cell, strip height]. Each contains the
## passing pose and two contacts for all eight directions. Never edit a shared resource.
func _layered_walk(base: SpriteFrames, path: String, layers: PackedStringArray) -> SpriteFrames:
	var frame := base.get_frame_texture(&"S", 0) as AtlasTexture
	var sheet := frame.atlas.get_image()
	sheet.clear_mipmaps()
	if path != _strip_path:
		_strip_sheet = (load(ROOT + path) as Texture2D).get_image()
		_strip_path = path
	for key in layers:
		var strip: Array = _strips[key]
		var height := int(strip[2])
		for row in 3:
			var src := Rect2i(0, int(strip[0]) + row * height, sheet.get_width(), height)
			sheet.blend_rect(_strip_sheet, src, Vector2i(0, row * int(frame.region.size.y) + int(strip[1])))
	sheet.generate_mipmaps()
	var texture := ImageTexture.create_from_image(sheet)
	var frames := base.duplicate(true) as SpriteFrames
	for direction in frames.get_animation_names():
		for i in frames.get_frame_count(direction):
			var cell := frames.get_frame_texture(direction, i) as AtlasTexture
			cell.atlas = texture
	return frames


## The portrait crop only shows headgear and shoulders. The face beneath supplies the mood.
func dressed_face(look: Look, mood: String = "neutral", atlas: String = "bubbles", in_battle := false) -> Texture2D:
	var bare := (atlas == "bubbles" or in_battle) and bareheaded_in_battle(look.unit_id)
	var original := face(look.unit_id, 0 if bare else look.face_outfit, mood, atlas)
	if original == null:
		return null
	var composite: Image
	for key in look.layers:
		var row := _face_layers.find(key)
		if row < 0 or (bare and key == "head"):
			continue
		if composite == null:
			composite = original.get_image()
		if _face_sheet == null:
			_face_sheet = (load(ROOT + _face_path) as Texture2D).get_image()
		var col := int(characters[look.unit_id].column)
		var patch := _face_sheet.get_region(Rect2i(col * 160, row * 160, 160, 160))
		if bare:
			# The Glory set combines its crown and pauldrons in one strip.
			patch.fill_rect(Rect2i(0, 0, 160, SHOULDER_ROW), Color.TRANSPARENT)
		var pos := Vector2i.ZERO
		if atlas == "bubbles":
			patch.resize(138, 138, Image.INTERPOLATE_LANCZOS)
			pos = Vector2i(11, 11)
		composite.blend_rect(patch, Rect2i(Vector2i.ZERO, patch.get_size()), pos)
	return original if composite == null else ImageTexture.create_from_image(composite)


## The shared accent for an item rarity ("rare" or "Rare") from the manifest's rarity_accents:
## trim in the art, names and pips in menus. Common is transparent (no accent).
func rarity_accent(rarity: String) -> Color:
	return Color.from_string(str(_accents.get(rarity.capitalize(), "")), Color.TRANSPARENT)


## The walk for an outfit: clips "S", "SE" ... "SW", boots at (80, 220) of each 160 x 224 cell.
func walk(unit_id: String, outfit: int) -> SpriteFrames:
	var files: Array = characters.get(unit_id, {}).get("frames", [])
	if outfit < 0 or outfit >= files.size():
		return null
	return load(ROOT + "frames/" + str(files[outfit])) as SpriteFrames


func scale_of(unit_id: String) -> float:
	return float(characters.get(unit_id, {}).get("scale", 1.0))


## The 2D atlases draw three moods. Every other dialogue mood borrows the nearest of them.
static func face_mood(mood: String) -> String:
	if mood in FACE_MOODS:
		return mood
	if mood in JOYFUL:
		return "joy"
	if mood in TROUBLED:
		return "worry"
	return "neutral"


## A 2D face for an outfit from "bubbles" (Squires preview) or "portraits", `mood` one of
## BattleState.MOODS. Null without art.
func face(unit_id: String, outfit: int, mood: String = "neutral", atlas: String = "bubbles") -> Texture2D:
	var faces: Array = characters.get(unit_id, {}).get("faces", [])
	if outfit < 0 or outfit >= faces.size() or not _atlases.has(atlas):
		return null
	if atlas == "bubbles" and bareheaded_in_battle(unit_id):
		outfit = 0  # The editor also previews bubbles directly from the atlas.
	var info: Dictionary = _atlases[atlas]
	var rows: Array = info.get("rows", [])
	var prefix := "%s-%s" % [faces[outfit], face_mood(mood)]
	var row := -1
	for r in rows.size():
		if str(rows[r]) == prefix or str(rows[r]).begins_with(prefix + "-"):
			row = r
			break
	if row < 0:
		return null
	if not _textures.has(atlas):
		_textures[atlas] = load(ROOT + str(info.get("file", "")))
	var cell := Vector2(float(info.cell[0]), float(info.cell[1]))
	var tex := AtlasTexture.new()
	tex.atlas = _textures[atlas]
	tex.region = Rect2(Vector2(float(characters[unit_id].get("column", 0)), float(row)) * cell, cell)
	return tex
