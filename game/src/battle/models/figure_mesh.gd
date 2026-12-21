extends RefCounted
## Mesh sculpting tools. Figures face +Z, Y is up and 100 model units span a tile.
## Each articulated piece is a single indexed surface, including its painted details.

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func finish(pivot := Vector3.ZERO, features := PackedVector2Array()) -> ArrayMesh:
	for i in _vertices.size():
		_vertices[i] -= pivot
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	if not features.is_empty():
		features.resize(_vertices.size())
		arrays[Mesh.ARRAY_TEX_UV2] = features
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_vertices = PackedVector3Array()
	_normals = PackedVector3Array()
	_colors = PackedColorArray()
	_indices = PackedInt32Array()
	return mesh


## Join a series of elliptical sections. The normals follow the taper, including
## curved tips. Bake a little bounced light into the underside of each shape.
func _join(start: int, sides: int, color: Color) -> void:
	var last := _vertices.size() - sides
	for i in range(start, _vertices.size()):
		var j := (i - start) % sides
		var row := i - j
		var next := row + (j + 1) % sides
		var across := _vertices[next] - _vertices[row + (j + sides - 1) % sides]
		var along := _vertices[mini(last, row + sides) + j] - _vertices[maxi(start, row - sides) + j]
		var normal := across.cross(along).normalized()
		_normals.append(normal)
		var shade := clampf(0.5 - normal.y * 0.5, 0.0, 1.0)
		var tone := color.lerp(Color("#291a38"), 0.37 * shade * shade)
		_colors.append(tone.lerp(Color("#fff1c5"), 0.11 * pow(1.0 - shade, 3)))
		if row < last:
			_indices.append_array(PackedInt32Array([i, i + sides, next, next, i + sides, next + sides]))


## Rows are height, half width, half depth and optional forward offset.
func loft(center: Vector3, rows: Array, color: Color, sides := 12, basis := Basis.IDENTITY) -> void:
	var start := _vertices.size()
	for row: Array in rows:
		var z := float(row[3]) if row.size() > 3 else 0.0
		for i in sides:
			var angle := TAU * i / sides
			var p := Vector3(sin(angle) * maxf(row[1], 0.01), row[0], cos(angle) * maxf(row[2], 0.01) + z)
			_vertices.append(center + basis * p)
	_join(start, sides, color)


func oval(center: Vector3, radii: Vector3, color: Color, basis := Basis.IDENTITY, sides := 10) -> void:
	var rows := []
	for i in 9:
		var angle := PI * (i / 8.0 - 0.5)
		rows.append([sin(angle) * radii.y, cos(angle) * radii.x, cos(angle) * radii.z])
	loft(center, rows, color, sides, basis)


## Carry the cross section along a curved path. The narrower axis can be flattened
## for locks of hair, cloth, blades and other forms with a distinct profile.
func sweep(path: Array, widths: Array, color: Color, depth := 1.0, axis := Vector3.RIGHT, sides := 8) -> void:
	var start := _vertices.size()
	for i in path.size():
		var tangent: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(0, i - 1)]).normalized()
		if absf(axis.dot(tangent)) > 0.98:
			axis = Vector3.UP if absf(tangent.y) < 0.9 else Vector3.BACK
		axis = axis.slide(tangent).normalized()
		var front := axis.cross(tangent)
		for j in sides:
			var angle := TAU * j / sides
			var offset := axis * sin(angle) + front * depth * cos(angle)
			_vertices.append(path[i] + offset * maxf(widths[i], 0.012))
	_join(start, sides, color)


## A box with flat faces and the same baked light as the rounded shapes, such as a book's
## covers and pages. `half` holds the half sizes along the basis axes.
func box(center: Vector3, half: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	for axis in 3:
		for side: int in [-1, 1]:
			var n := Vector3.ZERO
			n[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1
			var v := n.cross(u)
			var normal := (basis * n).normalized()
			var shade := clampf(0.5 - normal.y * 0.5, 0.0, 1.0)
			var tone := color.lerp(Color("#291a38"), 0.37 * shade * shade).lerp(Color("#fff1c5"), 0.11 * pow(1.0 - shade, 3))
			var start := _vertices.size()
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				_vertices.append(center + basis * ((n + u * corner.x + v * corner.y) * half))
				_normals.append(normal)
				_colors.append(tone)
			_indices.append_array(PackedInt32Array([start, start + 2, start + 1, start, start + 3, start + 2]))


func rod(a: Vector3, b: Vector3, radius: float, color: Color, sides := 8) -> void:
	sweep([a, a.lerp(b, 0.055), a.lerp(b, 0.945), b], [0, radius, radius, 0], color, 1.0, Vector3.RIGHT, sides)


## Raised trim in the XY plane, turned with the piece it sits on.
func hoop(center: Vector3, radius: float, tube: float, color: Color, basis := Basis.IDENTITY, segments := 20) -> void:
	var path := []
	var sizes := []
	for i in segments + 1:
		var a := TAU * i / segments
		path.append(center + basis * Vector3(cos(a), sin(a), 0) * radius)
		sizes.append(tube)
	sweep(path, sizes, color, 1.0, basis.z, 6)


## Glossy animal eyes with a dark rim, a vertical pupil and a pin of light.
func eye(center: Vector3, size: float, iris: Color, turn: Basis, narrow := 0.82) -> void:
	var ink := Color("#1c142b")
	oval(center, Vector3(1.18, narrow+0.17, 0.51)*size, ink, turn, 12)
	oval(center + turn.z*size*0.23, Vector3(1, narrow, 0.52)*size, iris, turn, 12)
	oval(center + turn.z*size*0.56, Vector3(0.36, narrow*0.92, 0.3)*size, ink, turn)
	oval(center + (turn*Vector3(-0.23, narrow*0.47, 0.81))*size, Vector3.ONE*size*0.2, Color.WHITE, turn, 6)


## Beveled stone. Give each face its own normal so the edges stay sharp.
func crag(p: Vector3, r: Vector3, tint: Color, turn := Basis.IDENTITY) -> void:
	var first_vertex := _vertices.size()
	var first_index := _indices.size()
	loft(p, [[-r.y, 0, 0], [-r.y*0.93, r.x*0.79, r.z*0.73], [-r.y*0.42, r.x, r.z],
		[r.y*0.58, r.x*0.93, r.z*0.96], [r.y*0.9, r.x*0.72, r.z*0.66, -r.z*0.14],
		[r.y, 0, 0, -r.z*0.19]], tint, 6, turn)
	var corners := _vertices.slice(first_vertex)
	var tones := _colors.slice(first_vertex)
	_vertices.resize(first_vertex)
	_colors.resize(first_vertex)
	_normals.resize(first_vertex)
	for i in range(first_index, _indices.size(), 3):
		var a := corners[_indices[i] - first_vertex]
		var b := corners[_indices[i+1] - first_vertex]
		var c := corners[_indices[i+2] - first_vertex]
		var normal := (c-a).cross(b-a).normalized()
		for j in range(i, i+3):
			var k := _indices[j] - first_vertex
			_indices[j] = _vertices.size()
			_vertices.append(corners[k])
			_colors.append(tones[k])
			_normals.append(normal)
