@tool
class_name CharacterArt
extends RefCounted
## Reads the character art manifest (art/squires/party.json) for the battle and the Squires
## preview: which walk matches the gear a unit wears, and its dialogue faces. Looks only;
## no rule reads this.
##
## Each manifest character names its gameplay unit (`unit_id`) and lists `outfits` (keys of the
## top-level `outfits` item lists). `frames` (SpriteFrames files) and `faces` (row group in the
## portrait and bubble atlases) match `outfits` by index. Optional `scale` draws a character
## larger or smaller than the squires; every walk sheet shares one pixel scale.

const ROOT := "res://art/squires/"
const MANIFEST := ROOT + "party.json"

var characters := {}  # unit_id -> manifest entry
var outfits := {}  # outfit key -> Array of item ids
var _accents := {}  # rarity name ("Rare") -> "#RRGGBB" from rarity_accents
var _atlases := {}
var _textures := {}  # atlas name -> Texture2D, loaded on first use


static func load_manifest(path: String = MANIFEST) -> CharacterArt:
	var art := CharacterArt.new()
	var data: Variant = JsonUtil.load_file(path)
	if not data is Dictionary:
		return art
	art.outfits = data.get("outfits", {})
	art._accents = data.get("rarity_accents", {})
	art._atlases = data.get("atlases", {})
	for c: Variant in data.get("characters", []):
		if c is Dictionary and c.has("unit_id"):
			art.characters[str(c.unit_id)] = c
	return art


func has_art(unit_id: String) -> bool:
	return characters.has(unit_id)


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


## Worn items the drawn outfit leaves out, because nobody has drawn that gear combination yet.
## Every worn item for a unit without art.
func undrawn(unit_id: String, worn: PackedStringArray) -> PackedStringArray:
	var drawn: Array = []
	var outfit := outfit_index(unit_id, worn)
	if outfit >= 0:
		drawn = outfits.get(str(characters[unit_id].outfits[outfit]), [])
	var out := PackedStringArray()
	for item_id in worn:
		if not item_id in drawn:
			out.append(item_id)
	return out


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


## A dialogue face for an outfit: `atlas` "bubbles" (chat bubble) or "portraits", `mood` one of
## BattleState.MOODS. Null without art.
func face(unit_id: String, outfit: int, mood: String = "neutral", atlas: String = "bubbles") -> Texture2D:
	var faces: Array = characters.get(unit_id, {}).get("faces", [])
	if outfit < 0 or outfit >= faces.size() or not _atlases.has(atlas):
		return null
	var info: Dictionary = _atlases[atlas]
	var rows: Array = info.get("rows", [])
	var prefix := "%s-%s" % [faces[outfit], mood if mood in BattleState.MOODS else "neutral"]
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
