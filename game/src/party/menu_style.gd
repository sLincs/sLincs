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
const BAR_FILLS := {"HpBar": Color(0.4, 0.8, 0.45), "MpBar": Color(0.4, 0.62, 1.0)}
const MAX_WIDTH := 1720
const MARGIN := 36


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, 10, 18, Color(1, 1, 1, 0.08), 1))
	t.set_stylebox("normal", "Button", _box(Color(1, 1, 1, 0.045), 6, 10))
	t.set_stylebox("hover", "Button", _box(Color(1, 1, 1, 0.09), 6, 10))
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
	_label_variation(t, "Title", 32, TEXT)
	_label_variation(t, "Name", 30, TEXT)
	_label_variation(t, "Heading", 16, Color(GOLD, 0.75))
	_label_variation(t, "Small", 16, MUTED)
	t.set_constant("separation", "VBoxContainer", 6)
	t.set_constant("separation", "HBoxContainer", 10)
	return t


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


## The page frame: a full-screen background and a centered column at most MAX_WIDTH wide.
static func page(parent: Control) -> VBoxContainer:
	var bg := ColorRect.new()
	bg.color = BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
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


## "HP" with a bar and numbers. `variation`: "HpBar" or "MpBar".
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


## The look under a figure: [the outfit the art draws for these items, a dev note naming worn
## items it leaves out because nobody has drawn that gear combination yet ("" when all are drawn)].
static func look_lines(db: GameData, art: CharacterArt, unit_id: String, worn: PackedStringArray) -> PackedStringArray:
	if not art.has_art(unit_id):
		return PackedStringArray(["No character art yet", ""])
	var names := PackedStringArray()
	for item_id in art.undrawn(unit_id, worn):
		names.append(str(db.get_record("items", item_id).get("name", item_id)))
	var look := "Look: " + art.outfit_title(unit_id, art.outfit_index(unit_id, worn))
	return PackedStringArray([look, "Not drawn yet: " + ", ".join(names) if not names.is_empty() else ""])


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
## CharacterArt), or a plain silhouette when no art exists for the character.
class Figure:
	extends Control
	const CELL := Vector2(160, 224)
	const FEET := Vector2(80, 220)  # boots in each walk cell
	var frames: SpriteFrames
	var direction := &"SE"  # three-quarter view shows the sword and the shield side
	var art_scale := 1.0  # Odran draws larger, as in battle

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_frames(f: SpriteFrames, scale_of: float = 1.0) -> void:
		frames = f
		art_scale = scale_of
		queue_redraw()

	func texture() -> Texture2D:
		if frames == null or not frames.has_animation(direction):
			return null
		return frames.get_frame_texture(direction, 0)

	func _draw() -> void:
		var feet := Vector2(size.x * 0.5, size.y - 16)
		var zoom := minf((size.y - 24) / (CELL.y * 1.12), size.x / CELL.x) * art_scale
		draw_set_transform(feet, 0, Vector2(1, 0.3))
		draw_circle(Vector2.ZERO, 48 * zoom, Color(0, 0, 0, 0.4))
		draw_set_transform(Vector2.ZERO)
		var tex := texture()
		if tex != null:
			draw_texture_rect(tex, Rect2(feet - FEET * zoom, CELL * zoom), false)
			return
		var shade := Color(1, 1, 1, 0.13)
		draw_circle(feet + Vector2(0, -178) * zoom, 22 * zoom, shade)
		draw_rect(Rect2(feet + Vector2(-34, -150) * zoom, Vector2(68, 92) * zoom), shade)
		draw_rect(Rect2(feet + Vector2(-26, -58) * zoom, Vector2(20, 58) * zoom), shade)
		draw_rect(Rect2(feet + Vector2(6, -58) * zoom, Vector2(20, 58) * zoom), shade)
