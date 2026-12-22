class_name GameFonts
## The game's typefaces, one job each. Files live in art/fonts/.
## Title: screen titles. Name: character names, item names, dialog. Stat: stat lines and
## descriptions (not item descriptions). Quantity: counts like x3.

const TITLE := "res://art/fonts/rosella_mirakle.ttf"
const NAME := "res://art/fonts/moonveil_stellarion.ttf"
const STAT := "res://art/fonts/ornable.otf"
const QUANTITY := "res://art/fonts/bosieh.otf"


## These faces are drawn smooth (the pixel look of the default font would wreck their strokes).
static func _smooth(path: String) -> Font:
	var f: FontFile = load(path)
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return f


static func title() -> Font:
	return _smooth(TITLE)


static func name_font() -> Font:
	return _smooth(NAME)


static func stat() -> Font:
	return _smooth(STAT)


static func quantity() -> Font:
	return _smooth(QUANTITY)


static func add_dialog_to(t: Theme) -> void:
	t.set_type_variation("Dialog", "Label")
	t.set_font("font", "Dialog", name_font())
	t.set_font_size("font_size", "Dialog", 24)
	t.set_type_variation("Name", "Dialog")
	t.set_font_size("font_size", "Name", 36)


## Adds the menu label variations to a theme.
static func add_to(t: Theme, title_size: int) -> void:
	add_dialog_to(t)
	for pair: Array in [["Title", title(), title_size], ["ItemName", name_font(), 26],
			["Stat", stat(), 22], ["Description", stat(), 24], ["Quantity", quantity(), 26]]:
		t.set_type_variation(pair[0], "Label")
		t.set_font("font", pair[0], pair[1])
		t.set_font_size("font_size", pair[0], pair[2])
