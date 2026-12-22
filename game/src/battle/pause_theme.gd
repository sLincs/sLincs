class_name PauseTheme
extends Theme
## Shared palette and controls for the pause screen, settings and confirmations.

const INK := Color("101a2b")
const PAPER := Color("fff3dc")
const GOLD := Color("f5cb79")
const BRASS := Color("a98b56")
const MUTED := MenuStyle.SOFT
const LINE := Color(0, 0, 0, 0.35)
const SLOT := Color(0.07, 0.06, 0.06)  # controls sit in dark slots cut into the leather, any theme
const TEAL := Color("6bdfc0")


func _init() -> void:
	default_font_size = 19
	set_color("font_color", "Label", PAPER)
	MenuStyle.shade_text(self)
	set_constant("separation", "VBoxContainer", 8)
	set_constant("separation", "HBoxContainer", 12)
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Liberation Serif", "DejaVu Serif", "Times New Roman"])
	MenuStyle.pixel_text(serif)
	for kind: String in ["Title", "Heading"]:
		set_type_variation(kind, "Label")
		set_font("font", kind, GameFonts.title() if kind == "Title" else serif)
		set_font_size("font_size", kind, 56 if kind == "Title" else 38)
	for kind: String in ["Caption", "Hint", "Health"]:
		set_type_variation(kind, "Label")
		set_font_size("font_size", kind, 17)
		set_color("font_color", kind, GOLD if kind == "Caption" else MUTED)
	var frame := MenuStyle.Leather.new(MenuStyle.LEATHER, 36, 18)
	frame.content_margin_top = 28
	frame.content_margin_bottom = 28
	set_stylebox("panel", "PanelContainer", frame)
	for kind: String in ["HSeparator", "VSeparator"]:
		var line := StyleBoxLine.new()
		line.color = LINE
		line.vertical = kind == "VSeparator"
		set_stylebox("separator", kind, line)
		set_constant("separation", kind, 1)
	set_stylebox("background", "ProgressBar", _box(SLOT))
	set_stylebox("fill", "ProgressBar", _box(MenuStyle.BAR_FILLS.HpBar))
	set_stylebox("slider", "HSlider", _box(LINE, Color.TRANSPARENT, 3))
	set_stylebox("grabber_area", "HSlider", _box(BRASS))
	set_stylebox("grabber_area_highlight", "HSlider", _box(GOLD))
	set_stylebox("focus", "HSlider", _box(Color.TRANSPARENT, GOLD))

	var normal := _box(Color(SLOT, 0.7), Color(0, 0, 0, 0.45), 4)
	var hover := _box(Color(SLOT, 0.45), BRASS, 4)
	var focus := _box(Color(SLOT, 0.5), GOLD, 4)
	focus.set_border_width_all(2)
	set_stylebox("normal", "Button", normal)
	set_stylebox("disabled", "Button", _box(Color(SLOT, 0.5)))
	set_stylebox("hover", "Button", hover)
	set_stylebox("focus", "Button", focus)
	set_stylebox("pressed", "Button", _box(Color(SLOT, 0.35), GOLD, 4))
	set_color("font_color", "Button", PAPER)
	set_color("font_focus_color", "Button", GOLD)
	set_color("font_hover_color", "Button", GOLD)
	set_color("font_pressed_color", "Button", GOLD)
	set_color("font_disabled_color", "Button", Color(PAPER, 0.45))
	for kind: String in ["Choice", "Primary", "Tab", "Binding"]:
		set_type_variation(kind, "Button")
	set_font_size("font_size", "Binding", 17)
	set_font_size("font_size", "Choice", 23)
	set_stylebox("normal", "Choice", _box(Color(SLOT, 0.8)))
	var selected := _box(GOLD, PAPER, 4)
	for state: String in ["focus", "hover", "pressed"]:
		set_stylebox(state, "Choice", selected)
		set_color("font_" + state + "_color", "Choice", INK)
	set_stylebox("normal", "Primary", _box(Color(SLOT, 0.7), TEAL, 4))
	set_color("font_color", "Primary", PAPER)
	set_stylebox("normal", "Tab", _box(Color(SLOT, 0.8)))
	var active := _box(Color(SLOT, 0.5))
	active.border_color = GOLD
	active.border_width_bottom = 2
	set_stylebox("pressed", "Tab", active)


static func _box(fill: Color, edge: Color = Color.TRANSPARENT, margin: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(3)
	box.set_content_margin_all(margin)
	if edge.a > 0.0:
		box.border_color = edge
		box.set_border_width_all(1)
	return box


static func label(parent: Control, text: String, kind: String = "", center: bool = false) -> Label:
	var item := MenuStyle.label(text, kind)
	if center:
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(item)
	return item


static func button(parent: Control, text: String, action: Callable, kind: String = "") -> Button:
	var item := Button.new()
	item.text = text
	item.theme_type_variation = kind
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.custom_minimum_size.y = 44
	item.pressed.connect(action)
	parent.add_child(item)
	return item


## Draw at the container's final size so the inlay follows every page and UI scale.
static func draw_frame(panel: PanelContainer) -> void:
	var size := panel.size
	panel.draw_rect(Rect2(Vector2(7, 7), size - Vector2(14, 14)), Color(BRASS, 0.5), false)
	for x in [0, 1]:
		for y in [0, 1]:
			var corner := Vector2(size.x * x, size.y * y)
			var dir := Vector2(1 - 2 * x, 1 - 2 * y)
			var p := corner + dir * 7
			panel.draw_line(p, p + dir * Vector2(42, 0), GOLD, 2)
			panel.draw_line(p, p + dir * Vector2(0, 42), GOLD, 2)
			_diamond(panel, corner + dir * 15, 4)


static func _diamond(canvas: Control, at: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for dir: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		points.append(at + dir * radius)
	canvas.draw_colored_polygon(points, GOLD)


static func ornament(parent: Control) -> void:
	var rule := Control.new()
	rule.custom_minimum_size = Vector2(120, 22)
	rule.draw.connect(func() -> void:
		var mid := rule.size * 0.5
		_diamond(rule, mid, 7)
		for side in [-1, 1]:
			_diamond(rule, mid + Vector2(14 * side, 0), 3)
			rule.draw_line(mid + Vector2(22 * side, 0), mid + Vector2((mid.x - 12) * side, 0), BRASS))
	parent.add_child(rule)
