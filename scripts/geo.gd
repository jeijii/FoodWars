class_name Geo
## Builds one mesh out of many shapes, grouped by texture. Everything in the game is modelled with this.

var xf := Transform3D.IDENTITY  # applied to every shape added
var soft := false  # round off lofts, for bodies
var inward := false  # face the inside, for pots and tubs
var _surfaces := {}


## Corners go bottom-left, bottom-right, top-right, top-left as seen from outside.
func quad(tex: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color := Color.WHITE, tiles := Vector2.ONE, normals: Array[Vector3] = [], corners: Array[Vector2] = []) -> void:
	if not _surfaces.has(tex):
		_surfaces[tex] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
	var s: Array = _surfaces[tex]
	var n := (c - a).cross(d - b).normalized()
	var points: Array[Vector3] = [a, b, c, d]
	var uvs: Array[Vector2] = [Vector2(0, tiles.y), tiles, Vector2(tiles.x, 0), Vector2.ZERO]
	if corners:
		uvs = corners
	for i: int in [0, 2, 1, 0, 3, 2]:
		s[0].append(xf * points[i])
		s[1].append((xf.basis * (normals[i] if normals else n)).normalized())
		s[2].append(color)
		s[3].append(uvs[i])


## `tile` is texture repeats per metre; 0 stretches the picture over each face. `taper` shrinks the top.
func box(tex: String, size: Vector3, pos: Vector3, color := Color.WHITE, tile := 1.0, rot := Vector3.ZERO, taper := Vector2.ONE) -> void:
	var old := xf
	xf = xf * Transform3D(Basis.from_euler(rot), pos)
	var h := size / 2.0
	var t := Vector3(h.x * taper.x, h.y, h.z * taper.y)
	var p := func(x: float, y: float, z: float) -> Vector3:
		var e := t if y > 0.0 else h
		return Vector3(e.x * x, h.y * y, e.z * z)
	var wide := Vector2(size.x, size.y) * tile if tile > 0.0 else Vector2.ONE
	var deep := Vector2(size.z, size.y) * tile if tile > 0.0 else Vector2.ONE
	var flat := Vector2(size.x, size.z) * tile if tile > 0.0 else Vector2.ONE
	quad(tex, p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, 1, 1), p.call(-1, 1, 1), color, wide)
	quad(tex, p.call(1, -1, -1), p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(1, 1, -1), color, wide)
	quad(tex, p.call(1, -1, 1), p.call(1, -1, -1), p.call(1, 1, -1), p.call(1, 1, 1), color, deep)
	quad(tex, p.call(-1, -1, -1), p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(-1, 1, -1), color, deep)
	quad(tex, p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, 1, -1), p.call(-1, 1, -1), color, flat)
	quad(tex, p.call(-1, -1, -1), p.call(1, -1, -1), p.call(1, -1, 1), p.call(-1, -1, 1), color.darkened(0.3), flat)
	xf = old


## A skin wrapped around rings of [y, radius x, radius z, offset z], bottom to top. The picture's middle faces -Z.
func loft(tex: String, rings: Array, segs: int, pos := Vector3.ZERO, color := Color.WHITE, tiles := Vector2.ONE, rot := Vector3.ZERO, caps := true) -> void:
	var old := xf
	xf = xf * Transform3D(Basis.from_euler(rot), pos)
	segs *= 2
	if soft and rings.size() > 3:
		rings = _rounded(rings)
	var low: float = rings[0][0]
	var span := maxf(rings[-1][0] - low, 0.001)
	# Lean of the surface between each pair of rings, and smoothed at each ring unless there is a hard edge.
	var leans: Array[float] = []
	for r in rings.size() - 1:
		leans.append(atan((rings[r][1] - rings[r + 1][1]) / maxf(absf(rings[r + 1][0] - rings[r][0]), 0.0005)))
	var points: Array[PackedVector3Array] = []
	for ring: Array in rings:
		var line := PackedVector3Array()
		for i in segs + 1:
			var a := TAU * (i % segs) / segs
			line.append(Vector3(sin(a) * ring[1], ring[0], cos(a) * ring[2] + (ring[3] if ring.size() > 3 else 0.0)))
		points.append(line)
	for r in rings.size() - 1:
		var below := leans[r]
		var above := leans[r]
		if r > 0 and absf(leans[r - 1] - leans[r]) < 0.95:
			below = (leans[r - 1] + leans[r]) / 2.0
		if r < leans.size() - 1 and absf(leans[r + 1] - leans[r]) < 0.95:
			above = (leans[r + 1] + leans[r]) / 2.0
		var v0: float = tiles.y * (1.0 - (rings[r][0] - low) / span)
		var v1: float = tiles.y * (1.0 - (rings[r + 1][0] - low) / span)
		for i in segs:
			var u0 := tiles.x * i / segs
			var u1 := tiles.x * (i + 1) / segs
			var a0 := TAU * i / segs
			var a1 := TAU * (i + 1) / segs
			var n: Array[Vector3] = [_lean(a0, below), _lean(a1, below), _lean(a1, above), _lean(a0, above)]
			if inward:
				quad(tex, points[r][i + 1], points[r][i], points[r + 1][i], points[r + 1][i + 1], color, Vector2.ONE, [-n[1], -n[0], -n[3], -n[2]], [Vector2(u1, v0), Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1)])
			else:
				quad(tex, points[r][i], points[r][i + 1], points[r + 1][i + 1], points[r + 1][i], color, Vector2.ONE, n, [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)])
	if caps:
		for top: bool in [false, true]:
			if inward and top:
				continue
			var ring: Array = rings[-1] if top else rings[0]
			if ring[1] < 0.004:
				continue
			var line := points[-1] if top else points[0]
			var mid := Vector3(0, ring[0], ring[3] if ring.size() > 3 else 0.0)
			var up := top or inward
			var size := maxf(0.3, ring[1] * 1.4)
			var flat := func(p: Vector3) -> Vector2: return Vector2(p.x / maxf(ring[1], 0.001), p.z / maxf(ring[1], 0.001)) * size * 0.5 + Vector2(0.5, 0.5)
			for i in range(0, segs, 2):
				var a := line[i]
				var b := line[i + 1]
				var c := line[i + 2]
				var way := Vector3.UP if up else Vector3.DOWN
				if up:
					quad(tex, mid, a, b, c, color, Vector2.ONE, [way, way, way, way], [flat.call(mid), flat.call(a), flat.call(b), flat.call(c)])
				else:
					quad(tex, mid, c, b, a, color.darkened(0.3), Vector2.ONE, [way, way, way, way], [flat.call(mid), flat.call(c), flat.call(b), flat.call(a)])
	xf = old


static func _lean(around: float, lean: float) -> Vector3:
	return Vector3(sin(around) * cos(lean), sin(lean), cos(around) * cos(lean))


## Puts two extra rings between each pair, on a curve through them all.
static func _rounded(rings: Array) -> Array:
	var out: Array = []
	for r in rings.size() - 1:
		for step in 3:
			var ring: Array = []
			for k in 4:
				var get_k := func(i: int) -> float:
					var from: Array = rings[clampi(i, 0, rings.size() - 1)]
					return from[k] if from.size() > k else 0.0
				var v := cubic_interpolate(get_k.call(r), get_k.call(r + 1), get_k.call(r - 1), get_k.call(r + 2), step / 3.0)
				ring.append(maxf(v, 0.001) if k in [1, 2] else (clampf(v, get_k.call(r), get_k.call(r + 1)) if k == 0 else v))
			out.append(ring)
	out.append(rings[-1])
	return out


## A rounded stick along Y, for fingers.
func capsule(tex: String, r: float, length: float, pos: Vector3, color := Color.WHITE, rot := Vector3.ZERO) -> void:
	var h := length / 2.0
	loft(tex, [[-h, r * 0.35, r * 0.35], [-h + r * 0.5, r * 0.9, r * 0.9], [h - r * 0.5, r * 0.9, r * 0.9], [h, r * 0.35, r * 0.35]], 4, pos, color, Vector2(0.3, 0.3), rot)


func cylinder(tex: String, radius: float, height: float, pos: Vector3, color := Color.WHITE, segs := 8, top := -1.0, rot := Vector3.ZERO, tiles := Vector2(2, 1)) -> void:
	var t := radius if top < 0.0 else top
	loft(tex, [[-height / 2, radius, radius], [height / 2, t, t]], segs, pos, color, tiles, rot)


func ball(tex: String, radius: Vector3, pos: Vector3, color := Color.WHITE, segs := 8) -> void:
	var rings: Array = []
	for i in 8:
		var a := -PI / 2 + PI * i / 7.0
		rings.append([sin(a) * radius.y, maxf(cos(a) * radius.x, 0.001), maxf(cos(a) * radius.z, 0.001)])
	loft(tex, rings, segs, pos, color)


## Copies another model in, so that many can be drawn in one go.
func merge(other: Geo, offset: Vector3) -> void:
	for tex: String in other._surfaces:
		var from: Array = other._surfaces[tex]
		if not _surfaces.has(tex):
			_surfaces[tex] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
		var to: Array = _surfaces[tex]
		to[0].append_array(Transform3D(Basis.IDENTITY, offset) * (from[0] as PackedVector3Array))
		for i: int in [1, 2, 3]:
			to[i].append_array(from[i])


func build(grime := 0.0) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for tex: String in _surfaces:
		var s: Array = _surfaces[tex]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s[0]
		arrays[Mesh.ARRAY_NORMAL] = s[1]
		arrays[Mesh.ARRAY_COLOR] = s[2]
		arrays[Mesh.ARRAY_TEX_UV] = s[3]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Art.mat(tex, grime, 0.35 if tex == "coals" else 0.0))
	return mesh


func attach(parent: Node3D, pos := Vector3.ZERO, grime := 0.0) -> MeshInstance3D:
	return put(parent, build(grime), pos)


static func put(parent: Node3D, mesh: Mesh, pos := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	parent.add_child(node)
	return node
