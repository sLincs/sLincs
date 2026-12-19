class_name WorldChart
extends Control
## A chart in source pixels with fixed-size labels and hit targets at every zoom.

const PAPER := Color("ffedc0")
const INK := Color("291b15")
const GOLD := Color("ffda68")
const BLUE := Color("297cea")
const GREEN := Color("2ec176")
const QUARTERS := ["nw", "ne", "sw", "se"]
const HOME := Rect2(0, 395, 884, 497)
const WEST := Rect2(-30, 27, 1580, 889)
const WORLD := Rect2(Vector2.ZERO, WorldTravel.SIZE)
const FACING := [&"E", &"SE", &"S", &"SW", &"W", &"NW", &"N", &"NE"]

var journey: WorldTravel
var selected := ""
var preview: Array[Dictionary] = []
var revealing := PackedStringArray()
var reveal := 1.0
var hero := AnimatedSprite2D.new()
var traveler: Vector2
var _paper := ShaderMaterial.new()
var _view := Rect2()
var _scale := 1.0
var _labels: Dictionary[String, Rect2] = {}
var _font: Font


func setup(world: WorldTravel, background: TextureRect) -> void:
	journey = world
	_font = get_theme_font("font", "CardName")
	mouse_filter = MOUSE_FILTER_IGNORE
	background.texture = preload("res://art/world/continent.png")
	background.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.mouse_filter = MOUSE_FILTER_IGNORE
	_paper.shader = preload("res://src/world/chart.gdshader")
	background.material = _paper
	add_child(hero)
	hero.offset = MenuStyle.Figure.CELL * 0.5 - MenuStyle.Figure.FEET
	traveler = world.position
	resized.connect(_fit)
	set_view(camera(), visibility_mask())


func camera() -> Rect2:
	match journey.kingdoms().size():
		1: return HOME
		2: return WEST
		_: return WORLD


func visibility_mask() -> Vector4:
	var known := Vector4.ZERO
	for id in journey.kingdoms():
		known[QUARTERS.find(journey.db.get_record("kingdoms", id).quarter)] = 1.0
	return known


func set_view(rect: Rect2, known: Vector4) -> void:
	_view = rect
	_paper.set_shader_parameter("known", known)
	_fit()


func _fit() -> void:
	_scale = minf(size.x / _view.size.x, size.y / _view.size.y)
	var span := size / _scale
	var origin := _view.get_center() - span * 0.5
	_paper.set_shader_parameter("view", Vector4(origin.x, origin.y, span.x, span.y))
	hero.scale = Vector2.ONE * (0.35 if journey.kingdoms().size() == 1 else 0.28)
	move_to(traveler)
	queue_redraw()


func project(at: Vector2) -> Vector2:
	return size * 0.5 + (at - _view.get_center()) * _scale


func move_to(at: Vector2) -> void:
	traveler = at
	hero.position = project(at) - Vector2(0, 5)


func face(direction: Vector2) -> void:
	if direction.is_zero_approx():
		hero.stop()
		hero.animation = &"SE"
	else:
		hero.play(FACING[posmod(roundi(direction.angle() * 4.0 / PI), 8)])


func hit(at: Vector2) -> String:
	for id in journey.settlements():
		var dot := project(journey.point(id))
		if at.distance_to(dot) < 27.0 or _labels.get(id, Rect2()).has_point(at):
			return id
	return ""


func _draw() -> void:
	if journey == null:
		return
	var close := journey.kingdoms().size() == 1
	if journey.kingdoms().size() == 2:
		_compass(project(Vector2(1120, 410)), 111)
		_inscription("UNCHARTED", project(Vector2(1120, 575)), 22)
	for id in journey.roads():
		_road(id)
	for id in journey.kingdoms():
		var realm := journey.db.get_record("kingdoms", id)
		_inscription(realm.name.to_upper(), project(Vector2(realm.x, realm.y)), 32 if close else 23)
	_labels.clear()
	for id in journey.settlements():
		_place(id, close)


func _road(id: String) -> void:
	var path := journey.vertices(id)
	var points := PackedVector2Array()
	var selected_road := preview.any(func(v: Dictionary) -> bool: return v.road == id)
	for vertex in path:
		points.append(project(vertex.at))
	if id in revealing:
		points = _partial(points, reveal)
	if points.size() >= 2:
		draw_polyline(points, Color(INK, 0.82), 8 if selected_road else 6, true)
		draw_polyline(points, GOLD if selected_road else Color("d5ad76"), 4 if selected_road else 2, true)
	# No green markers while the pen is still drawing this road.
	if id in revealing and reveal < 1.0:
		if not points.is_empty():
			draw_circle(points[-1], 5, GOLD, true, -1, true)
		return
	for v in path:
		if v.chance > 0:
			marker(self, project(v.at), 10, GREEN)


static func _partial(line: PackedVector2Array, fraction: float) -> PackedVector2Array:
	var dist := 0.0
	for i in range(1, line.size()):
		dist += line[i - 1].distance_to(line[i])
	var remaining := fraction * dist
	var out := PackedVector2Array([line[0]])
	for i in range(1, line.size()):
		var length := line[i - 1].distance_to(line[i])
		if remaining < length:
			out.append(line[i - 1].move_toward(line[i], remaining))
			break
		out.append(line[i])
		remaining -= length
	return out


func _place(id: String, close: bool) -> void:
	var rec := journey.db.get_record("settlements", id)
	var at := project(journey.point(id))
	var radius := (21 if close else 17) if rec.major else (14 if close else 11)
	var focused := id == selected
	var story: bool = journey.next_event().get("place", "") == id
	if focused:
		for i in [0, 2, 3]:
			var axis := Vector2.RIGHT.rotated(i * PI * 0.5)
			var tip := at + axis * (radius + 6)
			var side := axis.orthogonal() * 6
			var p := PackedVector2Array([tip, tip + axis * 11 + side, tip + axis * 11 - side, tip])
			draw_polyline(p, INK, 4, true)
			draw_colored_polygon(p, GOLD)
	marker(self, at, radius, BLUE, rec.major)
	if story:
		pennant(self, at + Vector2(radius + 6, -9))
	var px := (30 if rec.major else 26) if close else (24 if rec.major else 21)
	var extent := _font.get_string_size(rec.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var box := Rect2((at + Vector2(-extent.x * 0.5, radius + 9)).round(), extent)
	_labels[id] = box.grow(6)
	var origin := box.position + Vector2(0, _font.get_ascent(px))
	draw_string_outline(_font, origin, rec.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 7, INK)
	draw_string(_font, origin, rec.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px, GOLD if focused else Color("fffae6"))


## Brass-set cabochons. Capital crowns, sword marks and a story flag also read without colour.
static func marker(canvas: CanvasItem, at: Vector2, r: float, color: Color, capital: bool = false) -> void:
	canvas.draw_circle(at + Vector2(1, 3), r + 3, Color("140f0d88"), true, -1, true)
	canvas.draw_circle(at, r + 2, INK, true, -1, true)
	canvas.draw_circle(at, r, Color("f8d995"), true, -1, true)
	canvas.draw_circle(at, r - 2, color.darkened(0.64), true, -1, true)
	canvas.draw_circle(at - Vector2.ONE, r - 3, color, true, -1, true)
	if color == GREEN:
		for x: float in [-1.0, 1.0]:
			canvas.draw_line(at + Vector2(-4 * x, 4), at + Vector2(4 * x, -4), INK, 3.8, true)
			canvas.draw_line(at + Vector2(-4 * x, 4), at + Vector2(4 * x, -4), Color.WHITE, 1.8, true)
	elif capital:
		var transform := Transform2D(0.0, Vector2.ONE * r * 0.06, 0, at)
		var crown := transform * PackedVector2Array([Vector2(-10, -5), Vector2(-5, 0), Vector2(0, -8),
			Vector2(5, 0), Vector2(10, -5), Vector2(7, 6), Vector2(-7, 6), Vector2(-10, -5)])
		canvas.draw_polyline(crown, INK, 3.5, true)
		canvas.draw_colored_polygon(crown, GOLD)
	else:
		canvas.draw_circle(at - Vector2(0.24, 0.34) * r, 0.26 * r, Color("bceaff"), true, -1, true)


static func pennant(canvas: CanvasItem, at: Vector2) -> void:
	canvas.draw_line(at, at - Vector2(0, 34), INK, 4, true)
	var p := PackedVector2Array([at + Vector2(0, -36), at + Vector2(30, -27), at + Vector2(0, -17), at + Vector2(0, -36)])
	canvas.draw_polyline(p, INK, 4, true)
	canvas.draw_colored_polygon(p, GOLD)


func _inscription(text: String, at: Vector2, px: int) -> void:
	var title := " ".join(text.split(""))
	var span := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var origin := (at + Vector2(-span * 0.5, px * 0.34)).round()
	draw_string_outline(_font, origin, title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(INK, 0.86))
	draw_string(_font, origin, title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, PAPER)
	for side: float in [-1.0, 1.0]:
		var start := at + Vector2((span * 0.5 + 14) * side, 0)
		draw_line(start, start + Vector2(side * 35, 0), INK, 4, true)
		draw_line(start, start + Vector2(side * 35, 0), PAPER, 2, true)
		draw_circle(start, 3, PAPER, true, -1, true)


func _compass(at: Vector2, radius: float) -> void:
	draw_arc(at, radius * 0.8, 0, TAU, 128, Color(PAPER, 0.65), 2, true)
	draw_arc(at, radius * 0.74, 0, TAU, 128, Color(PAPER, 0.45), 1.5, true)
	for i in 8:
		var dir := Vector2.UP.rotated(i * TAU / 8.0)
		var tip := at + dir * radius * (1.15 if i % 2 == 0 else 0.63)
		for sign_x: float in [-1.0, 1.0]:
			var mid := at + dir.rotated(sign_x * PI / 8) * radius * 0.23
			draw_colored_polygon(PackedVector2Array([at, tip, mid]), Color(PAPER, 0.8 if sign_x < 0 else 0.29))
	draw_circle(at, 6, PAPER, true, -1, true)
