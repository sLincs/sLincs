class_name MenuStyle
extends RefCounted
## Look and small widgets shared by the party and equipment screens: one theme, the palette,
## rarity colors from the art manifest, bars, faces, badges and the standing figure.
## Base size 1600 x 900 (canvas_items stretch, expand aspect): 1280 x 720 draws everything at 80%,
## and wider screens get even side margins around a column at most MAX_WIDTH wide.

const BG := Color(0.05, 0.058, 0.078)
const PANEL := Color(0.09, 0.1, 0.13)
const TEXT := Color(0.94, 0.93, 0.89)
const MUTED := Color(0.94, 0.93, 0.89, 0.6)
const GOLD := Color(1.0, 0.85, 0.35)  # focus and selection, as in the battle HUD
const GOOD := Color(0.52, 0.88, 0.5)
const BAD := Color(1.0, 0.52, 0.45)
const GUEST := Color(0.5, 0.86, 0.86)
const DEV := Color(1.0, 0.62, 0.32)
const COMMON := Color(0.86, 0.86, 0.84)  # Common items have no accent
const LEATHER := 0  # Leather role: menu panels, the battle HUD and pause frames
const CARD := 1  # Leather role: name cards, the job plate and chat bubbles, a lighter hide
const SOFT := Color(0.93, 0.87, 0.76)  # small text on leather
## Menu themes players pick in Settings (GameSettings "theme"). Each tints the pixel grain of every
## Leather panel: [panel, card, rim]. The first is the default.
const SKIN_NAMES := ["Saddle Leather", "Slate Stone", "Mossy Hide", "Crimson Velvet", "Twilight", "Tidewater"]
const SKINS := {
	"Saddle Leather": [Color(0.55, 0.4, 0.26), Color(0.72, 0.55, 0.36), Color(0.2, 0.12, 0.06)],
	"Slate Stone": [Color(0.4, 0.44, 0.5), Color(0.55, 0.6, 0.66), Color(0.1, 0.12, 0.16)],
	"Mossy Hide": [Color(0.35, 0.45, 0.29), Color(0.5, 0.6, 0.38), Color(0.09, 0.14, 0.07)],
	"Crimson Velvet": [Color(0.54, 0.23, 0.24), Color(0.7, 0.36, 0.33), Color(0.2, 0.05, 0.06)],
	"Twilight": [Color(0.38, 0.32, 0.55), Color(0.53, 0.46, 0.7), Color(0.11, 0.08, 0.2)],
	"Tidewater": [Color(0.22, 0.45, 0.48), Color(0.34, 0.6, 0.62), Color(0.05, 0.14, 0.16)],
}
static var skin: String = SKIN_NAMES[0]
static var skin_version := 0  # bumps on every change so Leather panels refresh their edges
const INK := Color(0.07, 0.09, 0.15)  # dark text on the lit tab
const BAR_FILLS := {"HpBar": Color(0.4, 0.8, 0.45), "MpBar": Color(0.4, 0.62, 1.0), "JpBar": Color(0.9, 0.72, 0.3)}
const MAX_WIDTH := 1720
const MARGIN := 36


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	t.set_color("font_color", "Label", TEXT)
	shade_text(t)
	t.set_stylebox("panel", "PanelContainer", Leather.new(LEATHER, 18))
	t.set_stylebox("normal", "Button", _box(Color(0, 0, 0, 0.2), 6, 10))
	t.set_stylebox("hover", "Button", _box(Color(1, 0.9, 0.7, 0.1), 6, 10))
	var chosen := _box(Color(GOLD, 0.1), 6, 10, Color(GOLD, 0.4), 1)  # the member or slot on show
	t.set_stylebox("pressed", "Button", chosen)
	t.set_stylebox("hover_pressed", "Button", chosen)
	t.set_stylebox("focus", "Button", _box(Color(GOLD, 0.1), 6, 10, GOLD, 2))
	t.set_stylebox("disabled", "Button", _box(Color(1, 1, 1, 0.02), 6, 10))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(TEXT, 0.38))
	t.set_stylebox("background", "ProgressBar", _box(Color(0, 0, 0, 0.5), 3, 0))
	for bar: String in BAR_FILLS:
		t.set_type_variation(bar, "ProgressBar")
		t.set_stylebox("fill", bar, _box(BAR_FILLS[bar], 3, 0))
	# The party menu's tabs: Units, Inventory, Chronicle, Options. The open one is lit.
	t.set_type_variation("MenuTab", "Button")
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Liberation Serif", "DejaVu Serif", "Times New Roman"])
	serif.font_weight = 600
	pixel_text(serif)
	t.set_font("font", "MenuTab", serif)
	t.set_font_size("font_size", "MenuTab", 24)
	_label_variation(t, "CardName", 31, Color("fff3dc"))
	t.set_font("font", "CardName", serif)
	t.set_stylebox("normal", "MenuTab", _box(Color(0.08, 0.07, 0.07, 0.9), 4, 8, Color(0.96, 0.81, 0.57, 0.35), 1))
	t.set_stylebox("hover", "MenuTab", _box(Color(0.16, 0.14, 0.13, 0.92), 4, 8, Color(GOLD, 0.55), 1))
	var open := _box(Color(0.97, 0.83, 0.56), 4, 8, Color(1, 0.95, 0.8), 1)
	t.set_stylebox("pressed", "MenuTab", open)
	t.set_stylebox("hover_pressed", "MenuTab", open)
	t.set_stylebox("disabled", "MenuTab", _box(Color(0.08, 0.07, 0.07, 0.5), 4, 8, Color(1, 1, 1, 0.06), 1))
	t.set_stylebox("focus", "MenuTab", StyleBoxEmpty.new())
	for state in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "MenuTab", INK)
	t.set_color("font_disabled_color", "MenuTab", Color(TEXT, 0.42))
	# Units on the roster grid stand on the floor without a box; the pointer and their tile show focus.
	t.set_type_variation("UnitTile", "Button")
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		t.set_stylebox(state, "UnitTile", StyleBoxEmpty.new())
	# Scroll bars: a dark slot cut into the leather with a gold grip, shown only when needed.
	t.set_stylebox("scroll", "VScrollBar", _box(Color(0, 0, 0, 0.3), 4, 5))
	t.set_stylebox("grabber", "VScrollBar", _box(Color(GOLD, 0.55), 4, 5))
	t.set_stylebox("grabber_highlight", "VScrollBar", _box(Color(GOLD, 0.8), 4, 5))
	t.set_stylebox("grabber_pressed", "VScrollBar", _box(GOLD, 4, 5))
	t.set_constant("scrollbar_h_separation", "ScrollContainer", 10)
	_label_variation(t, "Title", 32, TEXT)
	_label_variation(t, "Name", 30, TEXT)
	_label_variation(t, "Heading", 16, Color(GOLD, 0.85))
	_label_variation(t, "Small", 16, SOFT)
	t.set_constant("separation", "VBoxContainer", 6)
	t.set_constant("separation", "HBoxContainer", 10)
	return t


## Switches every Leather panel to the named menu theme (unknown names fall back to the default)
## and redraws `root`'s tree so open screens change at once.
static func use_skin(skin_name: String, root: Node = null) -> void:
	if not SKINS.has(skin_name):
		skin_name = SKIN_NAMES[0]
	if skin_name == skin:
		return
	skin = skin_name
	skin_version += 1
	if root != null:
		root.propagate_call("queue_redraw")


## The current theme's color for LEATHER, CARD or 2 (the rim).
static func skin_color(role: int) -> Color:
	return SKINS[skin][role]


## Hard-edged glyphs to match the pixel panels: no smoothing, snapped to whole pixels. The
## project's default font gets the same from the [gui] settings in project.godot.
static func pixel_text(font: SystemFont) -> void:
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.hinting = TextServer.HINTING_NORMAL
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED


## A dark drop shadow under every label so text reads on mottled leather.
static func shade_text(t: Theme) -> void:
	t.set_color("font_shadow_color", "Label", Color(0.08, 0.04, 0.02, 0.85))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 2)
	t.set_constant("shadow_outline_size", "Label", 3)


static func _label_variation(t: Theme, variation: String, font_size: int, color: Color) -> void:
	t.set_type_variation(variation, "Label")
	t.set_font_size("font_size", variation, font_size)
	t.set_color("font_color", variation, color)


static func _box(bg: Color, radius: int, margin: int, border := Color.TRANSPARENT, border_width := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.border_color = border
	s.set_border_width_all(border_width)
	return s


## The page frame: the backdrop (the stone floor when `stone`) and a centered column at most
## MAX_WIDTH wide.
static func page(parent: Control, stone: bool = false) -> VBoxContainer:
	var bg := Backdrop.new(stone)
	parent.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 18)
	parent.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)
	var fit := func() -> void:
		var side := int(maxf(MARGIN, (parent.size.x - MAX_WIDTH) * 0.5))
		margin.add_theme_constant_override("margin_left", side)
		margin.add_theme_constant_override("margin_right", side)
	parent.resized.connect(fit)
	fit.call()
	return column


static func label(text: String, variation: String = "", color := Color.TRANSPARENT) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	if color.a > 0.0:
		l.add_theme_color_override("font_color", color)
	return l


static func heading(text: String) -> Label:
	return label(text.to_upper(), "Heading")


static func panel(parent: Control, min_width: int = 0) -> VBoxContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size.x = min_width
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	p.add_child(col)
	return col


## A small outlined tag, such as SPECIAL, GUEST or DEV SAMPLE STASH. Text and shape carry the
## meaning, not only the color.
static func badge(text: String, color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var s := _box(Color(color, 0.13), 9, 0, Color(color, 0.75), 1)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(label(text, "Small", color))
	return p


## "HP" with a bar and numbers. `variation`: "HpBar", "MpBar" or "JpBar".
static func bar(caption: String, value: int, max_value: int, variation: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var cap := label(caption, "Small")
	cap.custom_minimum_size.x = 30
	row.add_child(cap)
	var b := ProgressBar.new()
	b.theme_type_variation = variation
	b.show_percentage = false
	b.max_value = maxi(1, max_value)
	b.value = value
	b.custom_minimum_size = Vector2(90, 10)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(b)
	var numbers := label("%d/%d" % [value, max_value], "Small")
	numbers.custom_minimum_size.x = 62
	numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(numbers)
	return row


## Item name color: the manifest's rarity accent, lifted a little for contrast on dark panels.
static func rarity_color(art: CharacterArt, rarity: String) -> Color:
	var accent := art.rarity_accent(rarity)
	return COMMON if accent.a < 0.5 else accent.lerp(Color.WHITE, 0.22)


## Rarity besides color: one diamond per tier above Common, in the exact manifest accent.
static func pips(art: CharacterArt, item: Dictionary) -> Pips:
	return Pips.new(Party.rarity_rank(item), art.rarity_accent(str(item.get("rarity", "common"))))


## An item name in its rarity color followed by its pips, or a muted dash for an empty slot.
static func item_name(art: CharacterArt, item: Dictionary, empty_text: String = "—") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if item.is_empty():
		row.add_child(label(empty_text, "", MUTED))
		return row
	var rarity := str(item.get("rarity", "common"))
	row.add_child(label(str(item.get("name", "")), "", rarity_color(art, rarity)))
	row.add_child(pips(art, item))
	return row


## A focusable button holding a composed row (faces, bars, colored names). Hovering focuses it, so
## mouse and keys always agree on what is selected.
static func row_button(content: Control, height: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size.y = height
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	margin.add_child(content)
	b.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pass_mouse(b)
	b.mouse_entered.connect(b.grab_focus)
	return b


## Lets clicks and hovering through to the button under a composed row.
static func pass_mouse(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		pass_mouse(child)


## Shows a button as the chosen one (the member or slot on show) while focus is elsewhere.
static func mark(b: Button, chosen: bool) -> void:
	for state in ["normal", "hover"]:
		if chosen:
			b.add_theme_stylebox_override(state, b.get_theme_stylebox("pressed"))
		else:
			b.remove_theme_stylebox_override(state)


## Explicit up and down neighbors that wrap, so lists never depend on layout to navigate.
static func chain(buttons: Array) -> void:
	for i in buttons.size():
		var b: Button = buttons[i]
		b.focus_neighbor_top = b.get_path_to(buttons[posmod(i - 1, buttons.size())])
		b.focus_neighbor_bottom = b.get_path_to(buttons[posmod(i + 1, buttons.size())])


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


## Diamonds for a rarity tier.
class Pips:
	extends Control
	var count := 0
	var color := Color.WHITE

	func _init(tiers: int, accent: Color) -> void:
		count = tiers
		color = accent
		custom_minimum_size = Vector2(count * 12, 14)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in count:
			var c := Vector2(6 + i * 12, size.y * 0.5)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5.5), c + Vector2(4.5, 0), c + Vector2(0, 5.5), c + Vector2(-4.5, 0)]), color)


## A face from the portrait atlas on a soft tile, or the initial on a disc when there is no art.
class Face:
	extends Control
	var texture: Texture2D
	var initial := "?"

	func _init(px: int) -> void:
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_face(tex: Texture2D, display_name: String) -> void:
		texture = tex
		initial = display_name.left(1)
		queue_redraw()

	func _draw() -> void:
		var tile := MenuStyle._box(Color(1, 1, 1, 0.06), 8, 0, Color(1, 1, 1, 0.1), 1)
		draw_style_box(tile, Rect2(Vector2.ZERO, size))
		if texture != null:
			draw_texture_rect(texture, Rect2(Vector2.ZERO, size), false)
			return
		draw_circle(size * 0.5, size.x * 0.36, Color(MenuStyle.GOLD, 0.25))
		var font := get_theme_default_font()
		var font_size := int(size.y * 0.42)
		var baseline := size.y * 0.5 + font.get_ascent(font_size) * 0.36
		draw_string(font, Vector2(0, baseline), initial, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, MenuStyle.TEXT)


## A character standing on a soft shadow: the standing frame of the walk for the worn gear (see
## CharacterArt), a photo of the 3D battle look (FigureBooth), or a plain silhouette when no art
## exists for the character yet.
class Figure:
	extends Control
	const CELL := Vector2(160, 224)
	const FEET := Vector2(80, 220)  # boots in each walk cell
	static var _premultiplied: ShaderMaterial
	var frames: SpriteFrames
	var direction := &"SE"  # three-quarter view shows the sword and the shield side
	var art_scale := 1.0  # Odran draws larger, as in battle
	var photo: Texture2D  # drawn instead of the walk frames
	var photo_rect := Rect2()  # where the photo stands, in cell pixels from the boots

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_frames(f: SpriteFrames, scale_of: float = 1.0) -> void:
		frames = f
		art_scale = scale_of
		photo = null
		material = null
		texture_filter = TEXTURE_FILTER_PARENT_NODE
		queue_redraw()

	## A FigureBooth photo. The battle model already has the character's size (Odran included),
	## and its mipmaps keep the small figures at the back of the dais smooth.
	func show_photo(tex: Texture2D, rect: Rect2) -> void:
		photo = tex
		photo_rect = rect
		if _premultiplied == null:
			_premultiplied = ShaderMaterial.new()
			_premultiplied.shader = preload("res://src/party/figure_photo.gdshader")
		material = _premultiplied
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		queue_redraw()

	func texture() -> Texture2D:
		if frames == null or not frames.has_animation(direction):
			return null
		return frames.get_frame_texture(direction, 0)

	func _draw() -> void:
		var feet := Vector2(size.x * 0.5, size.y - 16)
		var zoom := minf((size.y - 24) / (CELL.y * 1.12), size.x / CELL.x) * art_scale
		if photo != null:
			zoom = minf((size.y - 24) / CELL.y, size.x / CELL.x)  # no headroom needed for Odran
		draw_set_transform(feet, 0, Vector2(1, 0.3))
		draw_circle(Vector2.ZERO, 48 * zoom, Color(0, 0, 0, 0.4))
		draw_set_transform(Vector2.ZERO)
		if photo != null:
			draw_texture_rect(photo, Rect2(feet + photo_rect.position * zoom, photo_rect.size * zoom), false)
			return
		var tex := texture()
		if tex != null:
			draw_texture_rect(tex, Rect2(feet - FEET * zoom, CELL * zoom), false)
			return
		var shade := Color(1, 1, 1, 0.13)
		draw_circle(feet + Vector2(0, -178) * zoom, 22 * zoom, shade)
		draw_rect(Rect2(feet + Vector2(-34, -150) * zoom, Vector2(68, 92) * zoom), shade)
		draw_rect(Rect2(feet + Vector2(-26, -58) * zoom, Vector2(20, 58) * zoom), shade)
		draw_rect(Rect2(feet + Vector2(6, -58) * zoom, Vector2(20, 58) * zoom), shade)


## Pixel leather: a mottled hide of chunky grain inside a hard dark rim with a stepped inner
## shade and a pixel bevel (light top and left, dark bottom and right). The hide is one seamless
## procedural tile drawn at its own size, so big and small panels share the same grain. `role`
## picks the tint from the current menu theme (see SKINS): LEATHER for menu panels, CARD for
## name cards, plates and chat bubbles.
class Leather:
	extends StyleBox
	const PIXEL := 3  # screen pixels per grain pixel
	const TILE := 64 * PIXEL
	static var _grain: ImageTexture
	var role := LEATHER
	var _version := -1
	var _shadow := StyleBoxFlat.new()
	var _edge := StyleBoxFlat.new()
	var _rim := StyleBoxFlat.new()
	var _light := StyleBoxFlat.new()
	var _dark := StyleBoxFlat.new()

	func _init(tone_role: int = LEATHER, margin: int = 18, shadow: int = 0) -> void:
		role = tone_role
		set_content_margin_all(margin)
		for s: StyleBoxFlat in [_shadow, _edge, _rim, _light, _dark]:
			s.draw_center = false
			s.bg_color = Color(0, 0, 0, 0)
			s.anti_aliasing = false
		_shadow.shadow_color = Color(0, 0, 0, 0.45)
		_shadow.shadow_size = shadow
		_shadow.shadow_offset = Vector2(0, shadow * 0.3)
		_edge.set_border_width_all(PIXEL * 2)
		_rim.set_border_width_all(PIXEL)
		_light.border_color = Color(1, 0.96, 0.88, 0.28)
		_light.border_width_top = PIXEL
		_light.border_width_left = PIXEL
		_dark.border_color = Color(0, 0, 0, 0.22)
		_dark.border_width_bottom = PIXEL
		_dark.border_width_right = PIXEL

	func tone() -> Color:
		return MenuStyle.skin_color(role)

	func _draw(item: RID, rect: Rect2) -> void:
		if _version != MenuStyle.skin_version:
			_version = MenuStyle.skin_version
			var rim := MenuStyle.skin_color(2)
			_rim.border_color = rim
			_edge.border_color = Color(rim, 0.3)
		if _shadow.shadow_size > 0:
			_shadow.draw(item, rect)
		var tex := grain()
		var color := tone()
		var inner := rect.grow(-PIXEL)
		var y := 0.0
		while y < inner.size.y:
			var x := 0.0
			var h := minf(TILE, inner.size.y - y)
			while x < inner.size.x:
				var w := minf(TILE, inner.size.x - x)
				RenderingServer.canvas_item_add_texture_rect_region(item, Rect2(inner.position + Vector2(x, y), Vector2(w, h)),
						tex.get_rid(), Rect2(0, 0, w, h), color)
				x += TILE
			y += TILE
		_edge.draw(item, inner)
		_light.draw(item, inner)
		_dark.draw(item, inner)
		_rim.draw(item, rect)

	## The shared hide: neutral grain, brightest 1.0, posterized into a few shades and blown up
	## to PIXEL-sized blocks, that the theme tint colors.
	static func grain() -> ImageTexture:
		if _grain != null:
			return _grain
		var size := TILE / PIXEL
		var blotch := FastNoiseLite.new()
		blotch.seed = 7
		blotch.frequency = 0.035
		blotch.fractal_octaves = 3
		var fine := FastNoiseLite.new()
		fine.seed = 31
		fine.frequency = 0.25
		fine.fractal_octaves = 1
		var a := blotch.get_seamless_image(size, size).get_data()
		var b := fine.get_seamless_image(size, size).get_data()
		var rgb := PackedByteArray()
		rgb.resize(size * size * 3)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in size * size:
			var v := 0.8 + 0.18 * (a[i] / 255.0) + 0.1 * (b[i] / 255.0 - 0.5)
			if rng.randf() < 0.02:
				v -= 0.08  # pores and scuffs
			v = clampf(snappedf(v, 0.045), 0.0, 1.0)
			for c in 3:
				rgb[i * 3 + c] = int(v * 255.0)
		var image := Image.create_from_data(size, size, false, Image.FORMAT_RGB8, rgb)
		image.resize(TILE, TILE, Image.INTERPOLATE_NEAREST)
		_grain = ImageTexture.create_from_image(image)
		return _grain


## Keep the spacing of the inlaid map under the roster independent of the aspect ratio.
class Backdrop:
	extends ColorRect

	func _init(stone: bool = false) -> void:
		color = BG
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/party/stone_floor.gdshader") if stone else preload("res://src/party/party_backdrop.gdshader")
		material = m
		resized.connect(func() -> void: m.set_shader_parameter("rect_size", size))


## The floating pointer: a steel gauntlet with a gold cuff, pointing right with its fingertip on
## `target`. It glides to each new target and bobs while it waits. follow() picks the control to
## point at; `offset` places the fingertip relative to that control's top left corner.
class Pointer:
	extends Control
	const TIP := Vector2(63, 17)  # fingertip in drawing units
	const BOB := 7.0  # pixels of back-and-forth
	const OUTLINE := Color(0.06, 0.07, 0.11)
	const STEEL := Color(0.78, 0.82, 0.9)
	const LIGHT := Color(0.96, 0.97, 1.0)
	const SHADE := Color(0.55, 0.6, 0.7)
	const BRASS := Color(1.0, 0.8, 0.36)
	const BRASS_DARK := Color(0.72, 0.5, 0.2)
	var target_control: Control
	var offset := Vector2.ZERO
	var _time := 0.0
	var _start := Vector2.ZERO
	var _glide := 1.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(70, 46)

	## A layout change snaps to the new position. Player input glides from the current one.
	func follow(control: Control, at: Vector2, snap: bool = false) -> void:
		_start = global_position
		_glide = 1.0 if snap or not is_instance_valid(target_control) else 0.0
		target_control = control
		offset = at
		visible = control != null

	func _process(delta: float) -> void:
		if not is_instance_valid(target_control) or not is_visible_in_tree():
			return
		_time += delta
		_glide = minf(1.0, _glide + delta / 0.16)
		var end := target_control.global_position + offset - TIP
		var bob := Vector2.LEFT * (0.5 - 0.5 * cos(_time * TAU / 0.9)) * BOB
		global_position = _start.lerp(end + bob, ease(_glide, 0.3))

	func _draw() -> void:
		_shape(Vector2(2, 3), Color(0, 0, 0, 0.35), Color.TRANSPARENT)
		_shape(Vector2.ZERO, STEEL, OUTLINE)

	func _shape(at: Vector2, fill: Color, line: Color) -> void:
		var shadow := line.a == 0.0
		for finger: Rect2 in [Rect2(37.5, 31.5, 7.5, 6), Rect2(38, 26, 9, 6), Rect2(38, 20.5, 10, 6)]:
			_part(_rounded(Rect2(finger.position + at, finger.size), 2.6), fill.darkened(0.1) if not shadow else fill, line)
		_part(_points([[13, 13], [33, 11], [39, 13], [41, 17], [41, 33], [37, 38], [13, 36]], at), fill, line)
		_part(_points([[37, 12], [48, 12], [48, 21], [37, 21]], at), fill, line)
		_part(_points([[47, 12.5], [56, 13], [56, 20.5], [47, 20.5]], at), fill, line)
		_part(_points([[55, 13.5], [60, 14], [63, 16.5], [63, 17.5], [60, 20], [55, 20.5]], at), fill, line)
		_part(_points([[2, 8], [14, 12], [14, 36], [2, 40]], at), BRASS if not shadow else fill, line)
		if shadow:
			return
		for x: float in [21.0, 29.0]:
			draw_line(Vector2(x, 12.8) + at, Vector2(x, 36.2) + at, SHADE, 1.6, true)
		draw_line(Vector2(15.5, 14.2) + at, Vector2(32.5, 12.6) + at, LIGHT, 2.0, true)
		draw_line(Vector2(38.5, 13.6) + at, Vector2(61, 15.2) + at, LIGHT, 1.6, true)
		draw_line(Vector2(8, 10.5) + at, Vector2(8, 37.5) + at, BRASS_DARK, 2.0, true)
		draw_circle(Vector2(5, 14) + at, 1.4, BRASS_DARK)
		draw_circle(Vector2(5, 34) + at, 1.4, BRASS_DARK)

	func _part(points: PackedVector2Array, fill: Color, line: Color) -> void:
		draw_colored_polygon(points, fill)
		if line.a > 0.0:
			var closed := points.duplicate()
			closed.append(points[0])
			draw_polyline(closed, line, 2.0, true)

	static func _points(pairs: Array, at: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p: Array in pairs:
			out.append(Vector2(p[0], p[1]) + at)
		return out

	static func _rounded(r: Rect2, radius: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		var corners := [r.position + Vector2(r.size.x - radius, radius), r.end - Vector2(radius, radius), Vector2(r.position.x + radius, r.end.y - radius), r.position + Vector2(radius, radius)]
		for i in 4:
			for step in 4:
				var angle := -PI * 0.5 + (i + step / 3.0) * PI * 0.5
				out.append(corners[i] + Vector2(cos(angle), sin(angle)) * radius)
		return out


## A small five-pointed star: the special character mark on roster tiles.
class Star:
	extends Control
	var color := Color.WHITE

	func _init(c: Color, px: int = 16) -> void:
		color = c
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var points := PackedVector2Array()
		var r := size.x * 0.5
		for i in 10:
			var angle := -PI * 0.5 + i * PI / 5.0
			points.append(size * 0.5 + Vector2(cos(angle), sin(angle)) * (r if i % 2 == 0 else r * 0.45))
		draw_colored_polygon(points, color)


## Group the digits of a nonnegative balance, for example 1,234,567.
static func thousands(n: int) -> String:
	var digits := str(n)
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return digits + out


## The party's purse icons: a coin for GP and a quest pennant for QP.
class Icon:
	extends Control
	const RIM := Color(0.6, 0.4, 0.12)
	const COIN := Color(1.0, 0.8, 0.32)
	const PENNANT := Color(0.86, 0.33, 0.36)
	const POLE := Color(0.76, 0.62, 0.38)
	var kind := ""

	func _init(icon: String, px: int = 22) -> void:
		kind = icon
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5
		if kind == "gp":
			draw_circle(c, r, RIM)
			draw_circle(c, r * 0.82, COIN)
			draw_arc(c, r * 0.6, 0, TAU, 24, RIM, 1.2, true)
			_diamond(c, r * 0.3, RIM)
			draw_arc(c, r * 0.7, PI * 1.08, PI * 1.5, 8, Color(1, 1, 1, 0.6), 1.4, true)
			return
		var s := size
		draw_line(Vector2(s.x * 0.2, s.y * 0.06), Vector2(s.x * 0.2, s.y * 0.96), POLE, 2.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.24, s.y * 0.1), Vector2(s.x * 0.94, s.y * 0.1),
				Vector2(s.x * 0.72, s.y * 0.33), Vector2(s.x * 0.94, s.y * 0.56), Vector2(s.x * 0.24, s.y * 0.56)]), PENNANT)
		_diamond(Vector2(s.x * 0.47, s.y * 0.33), s.x * 0.11, COIN)

	func _diamond(at: Vector2, radius: float, color: Color) -> void:
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius, 0), at + Vector2(0, radius), at + Vector2(-radius, 0)]), color)
