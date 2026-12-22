extends RefCounted
## Assemble a joint from the studio's local-space pieces. Cache by the dyes the
## geometry actually uses, so a new belt doesn't rebuild the boots or face.

const LIBRARY := preload("res://art/sculpted/figures.res")
static var kits: Dictionary = LIBRARY.get_meta("kits")

var _key := "mesh:"
var _layers := []


## Place a piece with `place`, a joint-space transform. Frames may scale a piece to fit the
## body, and a negative determinant mirrors it (gear is modelled on the left side).
func add(piece: Dictionary, palette: PackedColorArray, place := Transform3D.IDENTITY) -> void:
	_key += "%s%s" % [piece.key, place]
	for channel: int in piece.channels:
		_key += palette[channel].to_html(false)
	_layers.append([piece, palette, place])


func finish(cache: Dictionary, is_head: bool) -> ArrayMesh:
	if cache.has(_key):
		return cache[_key]
	var xyz := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var eyes := PackedVector2Array()
	for layer: Array in _layers:
		var piece: Dictionary = layer[0]
		var palette: PackedColorArray = layer[1]
		var place: Transform3D = layer[2]
		var points: PackedVector3Array = piece.xyz
		var directions: PackedVector3Array = piece.normals
		var paint: PackedColorArray = piece.colors.duplicate()
		var dyes: PackedByteArray = piece.dyes
		var triangles: PackedInt32Array = piece.indices
		if place != Transform3D.IDENTITY:
			points = place * points
			if place.basis != Basis.IDENTITY:
				var turn := Transform3D(place.basis.inverse().transposed(), Vector3.ZERO)
				directions = turn * directions
				for i in directions.size():
					directions[i] = directions[i].normalized()
				if place.basis.determinant() < 0:
					triangles = triangles.duplicate()
					triangles.reverse()
		if not xyz.is_empty():
			triangles = triangles.duplicate()
			var first := xyz.size()
			for i in triangles.size():
				triangles[i] += first
		if not piece.channels.is_empty():
			for i in paint.size():
				if dyes[i]:
					paint[i] *= palette[dyes[i]]
		xyz.append_array(points)
		normals.append_array(directions)
		indices.append_array(triangles)
		colors.append_array(paint)
		eyes.append_array(piece.eyes)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = xyz
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_TEX_UV2] = eyes
	var mesh: ArrayMesh
	if is_head:
		# Simplify once per distinct head for the distant camera and shadows.
		var source := ImporterMesh.new()
		source.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		source.generate_lods(60.0, 25.0, [])
		mesh = source.get_mesh()
	else:
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	cache[_key] = mesh
	return mesh
