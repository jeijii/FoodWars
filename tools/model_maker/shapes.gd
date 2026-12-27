extends RefCounted
## Turns a recipe into triangles. In a recipe x is right, y is up, and the front of the thing is +Z, towards you.
## Pictures are named patches (see pictures.gd); every corner remembers which patch it shows and where on it.

var points: Array[Vector3] = []  # three per triangle, anticlockwise from outside
var normals: Array[Vector3] = []
var uvs: Array[Vector2] = []  # 0 to 1 on the patch
var patches: Array[String] = []  # one per triangle
var notes: Array[String] = []


func build(parts: Array) -> void:
	for i in parts.size():
		var part: Dictionary = parts[i]
		var first := points.size()
		match part.get("shape", ""):
			"box": _box(part)
			"lathe": _lathe(part)
			"slab": _slab(part)
			"tube": _tube(part)
			"mesh": _mesh(part)
			_:
				notes.append("Part %d has no shape I know (%s). Use box, lathe, slab, tube or mesh." % [i, part.get("shape", "none")])
				continue
		if points.size() == first:
			notes.append("Part %d (%s) came out empty." % [i, part.shape])
			continue
		_smooth(first, deg_to_rad(float(part.get("smooth", 45.0))))
		_place(first, part)


static func vec(v: Variant, otherwise := Vector3.ZERO) -> Vector3:
	if v is Array and v.size() >= 3:
		return Vector3(v[0], v[1], v[2])
	return Vector3.ONE * float(v) if v is float or v is int else otherwise


static func _turned(v: Variant) -> Basis:
	return Basis.from_euler(vec(v) * PI / 180.0)


func _picture(part: Dictionary, sides: Array) -> String:
	for side: String in sides:
		if part.get(side) is String:
			return part[side]
	return str(part.get("picture", "#999999"))


## How many sides a round thing has.
static func _segments(part: Dictionary, otherwise: int) -> int:
	return clampi(int(part.get("segments", part.sides if part.get("sides") is float else otherwise)), 3, 32)


func _tri(patch: String, corners: Array[Vector3], spots: Array[Vector2]) -> void:
	if (corners[1] - corners[0]).cross(corners[2] - corners[0]).length_squared() < 1e-14:
		return
	points.append_array(corners)
	uvs.append_array(spots)
	for i in 3:
		normals.append(Vector3.ZERO)
	patches.append(patch)


## Corners go bottom-left, bottom-right, top-right, top-left as seen from outside.
func _quad(patch: String, c: Array[Vector3], spots: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]) -> void:
	_tri(patch, [c[0], c[1], c[2]], [spots[0], spots[1], spots[2]])
	_tri(patch, [c[0], c[2], c[3]], [spots[0], spots[2], spots[3]])


func _box(part: Dictionary) -> void:
	var h := vec(part.get("size"), Vector3.ONE) / 2.0
	var taper: Array = part.get("taper", [1.0, 1.0])
	var p := func(x: float, y: float, z: float) -> Vector3:
		return Vector3(h.x * x * (float(taper[0]) if y > 0 else 1.0), h.y * y, h.z * z * (float(taper[1]) if y > 0 else 1.0))
	_quad(_picture(part, ["front", "sides"]), [p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, 1, 1), p.call(-1, 1, 1)])
	_quad(_picture(part, ["back", "sides"]), [p.call(1, -1, -1), p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(1, 1, -1)])
	_quad(_picture(part, ["right", "sides"]), [p.call(1, -1, 1), p.call(1, -1, -1), p.call(1, 1, -1), p.call(1, 1, 1)])
	_quad(_picture(part, ["left", "sides"]), [p.call(-1, -1, -1), p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(-1, 1, -1)])
	_quad(_picture(part, ["top"]), [p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, 1, -1), p.call(-1, 1, -1)])
	_quad(_picture(part, ["bottom"]), [p.call(-1, -1, -1), p.call(1, -1, -1), p.call(1, -1, 1), p.call(-1, -1, 1)])


## Rings of [height, radius, radius front to back, shift x, shift z] from bottom to top. With axis "x" it lies down, left to right.
func _lathe(part: Dictionary) -> void:
	var rings: Array = part.get("rings", [])
	var sides := _segments(part, 8)
	var square := clampf(float(part.get("square", 0.0)), 0.0, 1.0)
	var around: bool = part.get("wrap", "front") == "around"
	if rings.size() < 2:
		return
	var lines: Array = []
	for ring: Array in rings:
		var line: Array[Vector3] = []
		for i in sides + 1:
			var a := TAU * (i % sides) / sides + (PI / sides if square > 0.0 else 0.0) + PI  # the join is at the back
			var d := Vector2(sin(a), cos(a))
			d *= lerpf(1.0, 1.0 / maxf(absf(d.x), absf(d.y)), square)
			line.append(Vector3(d.x * float(ring[1]) + (float(ring[3]) if ring.size() > 3 else 0.0), ring[0], d.y * float(ring[2] if ring.size() > 2 else ring[1]) + (float(ring[4]) if ring.size() > 4 else 0.0)))
		lines.append(line)
	var lying: bool = part.get("axis", "y") == "x"
	if lying:
		for line: Array[Vector3] in lines:
			for i in line.size():
				line[i] = Vector3(line[i].y, -line[i].x, line[i].z)
	var low := Vector3.INF
	var high := -Vector3.INF
	for line: Array[Vector3] in lines:
		for p in line:
			low = low.min(p)
			high = high.max(p)
	var size := (high - low).max(Vector3.ONE * 0.0001)
	var flat := func(p: Vector3) -> Vector2: return Vector2((p.x - low.x) / size.x, (high.y - p.y) / size.y)
	var above := func(p: Vector3) -> Vector2: return Vector2((p.x - low.x) / size.x, (p.z - low.z) / size.z)
	var skin := _picture(part, ["sides"])
	for r in rings.size() - 1:
		for i in sides:
			var c: Array[Vector3] = [lines[r][i], lines[r][i + 1], lines[r + 1][i + 1], lines[r + 1][i]]
			var spots: Array[Vector2] = []
			if around:
				var span := maxf(float(rings[-1][0]) - float(rings[0][0]), 0.0001)
				var v0 := 1.0 - (float(rings[r][0]) - float(rings[0][0])) / span
				var v1 := 1.0 - (float(rings[r + 1][0]) - float(rings[0][0])) / span
				spots = [Vector2(float(i) / sides, v0), Vector2(float(i + 1) / sides, v0), Vector2(float(i + 1) / sides, v1), Vector2(float(i) / sides, v1)]
			else:
				spots.assign(c.map(flat))
			_quad(skin, c, spots)
	for top: bool in [false, true]:
		var ring: Array = lines[-1] if top else lines[0]
		var side: String = "top" if top else "bottom"
		var mid := Vector3.ZERO
		for i in sides:
			mid += ring[i] / sides
		var look: Callable = above if part.has(side) and not lying else flat
		for i in sides:
			var c: Array[Vector3] = [mid, ring[i], ring[i + 1]]
			if not top:
				c = [mid, ring[i + 1], ring[i]]
			var spots: Array[Vector2] = []
			spots.assign(c.map(look))
			_tri(_picture(part, [side, "sides"]), c, spots)


## A flat outline with some depth: trace it over the picture. `round` puffs up the edges.
func _slab(part: Dictionary) -> void:
	var outline := PackedVector2Array()
	for p: Array in part.get("outline", [[0, 0], [1, 0], [1, 1], [0, 1]]):
		outline.append(Vector2(p[0], p[1]))
	if outline.size() > 3 and outline[0].distance_to(outline[-1]) < 0.0001:
		outline.remove_at(outline.size() - 1)
	var given: Array = part.get("size", [1, 1])
	var size := Vector2(given[0], given[1])
	var depth := float(part.get("depth", 0.1)) / 2.0
	var puff := clampf(float(part.get("round", 0.0)), 0.0, 1.0)
	if not Geometry2D.is_polygon_clockwise(outline):  # pictures have y down, so this is anticlockwise to look at
		outline.reverse()
	var faces := Geometry2D.triangulate_polygon(outline)
	if faces.is_empty():
		notes.append("A slab's outline crosses itself, so it could not be filled. Trace it again in one loop.")
		return
	var n := outline.size()
	var inner := PackedVector2Array()
	for i in n:
		var before := ((outline[i] - outline[(i + n - 1) % n]) * size).normalized()
		var after := ((outline[(i + 1) % n] - outline[i]) * size).normalized()
		var way := (before + after).normalized().orthogonal()
		inner.append(outline[i] + way * minf(size.x, size.y) * 0.16 * puff / size)
	if puff > 0.0 and Geometry2D.triangulate_polygon(inner).is_empty():
		inner = outline
		notes.append("A slab is too thin somewhere to round its edges, so they were left sharp.")
	if puff > 0.0:
		faces = Geometry2D.triangulate_polygon(inner)
	var at := func(p: Vector2, z: float) -> Vector3: return Vector3((p.x - 0.5) * size.x, (0.5 - p.y) * size.y, z)
	for front: bool in [true, false]:
		var skin := _picture(part, ["front" if front else "back"])
		var z := depth if front else -depth
		for t in range(0, faces.size(), 3):
			var c: Array[Vector2] = [inner[faces[t]], inner[faces[t + 1]], inner[faces[t + 2]]]
			var turn := (c[1] - c[0]).cross(c[2] - c[0])  # y is down here
			if (turn > 0.0) == front:
				c = [c[0], c[2], c[1]]
			_tri(skin, [at.call(c[0], z), at.call(c[1], z), at.call(c[2], z)], c)
	# Round the edge: out from the front face, along the side, and back in.
	var rows: Array = [[inner, depth], [outline, depth * (1.0 - puff * 0.75)], [outline, -depth * (1.0 - puff * 0.75)], [inner, -depth]] if puff > 0.0 else [[outline, depth], [outline, -depth]]
	var middle := Vector2.ZERO
	for p in outline:
		middle += p / n
	var edge := _picture(part, ["sides"])
	for r in rows.size() - 1:
		for i in n:
			var j := (i + 1) % n
			var c: Array[Vector3] = [at.call(rows[r + 1][0][i], rows[r + 1][1]), at.call(rows[r + 1][0][j], rows[r + 1][1]), at.call(rows[r][0][j], rows[r][1]), at.call(rows[r][0][i], rows[r][1])]
			var spots: Array[Vector2] = [rows[r + 1][0][i], rows[r + 1][0][j], rows[r][0][j], rows[r][0][i]]
			if part.has("sides"):
				spots = [Vector2(float(i) / n, float(r + 1) / (rows.size() - 1)), Vector2(float(i + 1) / n, float(r + 1) / (rows.size() - 1)), Vector2(float(i + 1) / n, float(r) / (rows.size() - 1)), Vector2(float(i) / n, float(r) / (rows.size() - 1))]
			else:
				for k in 4:
					spots[k] = spots[k].lerp(middle, 0.05)  # just inside, clear of the background
			_quad(edge, c, spots)


## A pipe along a line of points, for handles, straws and hoses.
func _tube(part: Dictionary) -> void:
	var path: Array = part.get("path", [])
	var sides := _segments(part, 6)
	if path.size() < 2:
		return
	var lines: Array = []
	var up := Vector3.ZERO
	for i in path.size():
		var here := vec(path[i])
		var way := (vec(path[mini(i + 1, path.size() - 1)]) - vec(path[maxi(i - 1, 0)])).normalized()
		if up == Vector3.ZERO or absf(up.dot(way)) > 0.95:
			up = Vector3.FORWARD if absf(way.dot(Vector3.FORWARD)) < 0.8 else Vector3.UP
		var x := way.cross(up).normalized()
		up = x.cross(way).normalized()
		var radius: Variant = part.get("radius", 0.02)
		var r: float = radius[mini(i, radius.size() - 1)] if radius is Array else radius
		var line: Array[Vector3] = []
		for k in sides + 1:
			var a := TAU * (k % sides) / sides
			line.append(here + (x * cos(a) + up * sin(a)) * r)
		lines.append(line)
	var skin := _picture(part, ["sides"])
	for i in lines.size() - 1:
		for k in sides:
			var v0 := 1.0 - float(i) / (lines.size() - 1)
			var v1 := 1.0 - float(i + 1) / (lines.size() - 1)
			_quad(skin, [lines[i][k + 1], lines[i][k], lines[i + 1][k], lines[i + 1][k + 1]], [Vector2(float(k + 1) / sides, v0), Vector2(float(k) / sides, v0), Vector2(float(k) / sides, v1), Vector2(float(k + 1) / sides, v1)])
	for end: bool in [false, true]:
		var line: Array = lines[-1] if end else lines[0]
		for k in range(1, sides - 1):
			_tri(skin, [line[0], line[k + 1], line[k]] if end else [line[0], line[k], line[k + 1]], [Vector2(0.5, 0.5), Vector2(0.6, 0.5), Vector2(0.5, 0.6)])


## Corner points and faces typed in by hand, anticlockwise from outside. The picture is thrown onto it from `from`.
func _mesh(part: Dictionary) -> void:
	var given: Array[Vector3] = []
	for p: Array in part.get("points", []):
		given.append(vec(p))
	var low := Vector3.INF
	var high := -Vector3.INF
	for p in given:
		low = low.min(p)
		high = high.max(p)
	var size := (high - low).max(Vector3.ONE * 0.0001)
	for face: Array in part.get("faces", []):
		if face.any(func(i: float) -> bool: return int(i) < 0 or int(i) >= given.size()):
			notes.append("A mesh face points at a corner that does not exist: %s" % [face])
			continue
		for k in range(1, face.size() - 1):
			var c: Array[Vector3] = [given[int(face[0])], given[int(face[k])], given[int(face[k + 1])]]
			var n := (c[1] - c[0]).cross(c[2] - c[0]).normalized()
			var from: String = part.get("from", "each")
			if from == "each":
				from = "top" if absf(n.y) > maxf(absf(n.x), absf(n.z)) else ("side" if absf(n.x) > absf(n.z) else "front")
			var spots: Array[Vector2] = []
			for p in c:
				var u := (p - low) / size
				spots.append(Vector2(u.x, 1.0 - u.y) if from == "front" else (Vector2(u.x, u.z) if from == "top" else Vector2(1.0 - u.z, 1.0 - u.y)))
			var side: String = from if from != "side" else ("right" if n.x > 0 else "left")
			_tri(_picture(part, [side, "sides"] if side in ["left", "right"] else [side]), c, spots)


## Shares shading between faces that meet at a gentle angle. Sharper than that stays a hard edge.
func _smooth(first: int, angle: float) -> void:
	var facing := {}  # place -> normals of the faces there
	for t in range(first, points.size(), 3):
		var n := (points[t + 1] - points[t]).cross(points[t + 2] - points[t])  # longer for bigger faces
		for k in 3:
			facing.get_or_add(points[t + k].snappedf(0.0001), []).append(n)
	for t in range(first, points.size(), 3):
		var own := (points[t + 1] - points[t]).cross(points[t + 2] - points[t]).normalized()
		for k in 3:
			var sum := Vector3.ZERO
			for n: Vector3 in facing[points[t + k].snappedf(0.0001)]:
				if own.angle_to(n) <= angle + 0.001:
					sum += n
			normals[t + k] = sum.normalized() if sum.length() > 0.0 else own


## Puts a finished part where it belongs, with its mirror image and copies.
func _place(first: int, part: Dictionary) -> void:
	var place := Transform3D(_turned(part.get("turn")).scaled_local(vec(part.get("scale"), Vector3.ONE)), vec(part.get("at")))
	var places: Array[Transform3D] = [place]
	var mirror: String = part.get("mirror", "")
	for axis in mirror:
		var flip := Vector3(-1 if axis == "x" else 1, -1 if axis == "y" else 1, -1 if axis == "z" else 1)
		for old: Transform3D in places.duplicate():
			places.append(Transform3D(Basis.from_scale(flip), Vector3.ZERO) * old)
	for copy: Dictionary in part.get("copies", []):
		places.append(Transform3D(_turned(copy.get("turn")), vec(copy.get("at"))) * place)
	var end := points.size()
	var old_points := points.slice(first)
	var old_normals := normals.slice(first)
	var old_uvs := uvs.slice(first)
	var old_patches := patches.slice(first / 3)
	for i in places.size():
		var to := places[i]
		if i > 0:
			points.append_array(old_points)
			normals.append_array(old_normals)
			uvs.append_array(old_uvs)
			patches.append_array(old_patches)
		var start := first + i * (end - first)
		var turned := to.basis.inverse().transposed()
		for k in end - first:
			points[start + k] = to * old_points[k]
			normals[start + k] = (turned * old_normals[k]).normalized()
		if to.basis.determinant() < 0.0:  # a mirror image is inside out
			for t in range(start, start + end - first, 3):
				for list: Array in [points, normals, uvs]:
					var was: Variant = list[t + 1]
					list[t + 1] = list[t + 2]
					list[t + 2] = was
