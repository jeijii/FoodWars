class_name Geo
## Builds one low-poly mesh out of many shapes, grouped by texture. Everything in the game is modelled with this.

var xf := Transform3D.IDENTITY  # applied to every shape added
var _surfaces := {}


## Corners go bottom-left, bottom-right, top-right, top-left as seen from outside.
func quad(tex: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color := Color.WHITE, tiles := Vector2.ONE, normals: Array[Vector3] = []) -> void:
	if not _surfaces.has(tex):
		_surfaces[tex] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
	var s: Array = _surfaces[tex]
	var n := (c - a).cross(d - b).normalized()
	var points: Array[Vector3] = [a, b, c, d]
	var uvs: Array[Vector2] = [Vector2(0, tiles.y), tiles, Vector2(tiles.x, 0), Vector2.ZERO]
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
	var low: float = rings[0][0]
	var span := maxf(rings[-1][0] - low, 0.001)
	var at := func(ring: Array, i: int) -> Vector3:
		var a := TAU * i / segs
		return Vector3(sin(a) * ring[1], ring[0], cos(a) * ring[2] + (ring[3] if ring.size() > 3 else 0.0))
	for r in rings.size() - 1:
		var lo: Array = rings[r]
		var hi: Array = rings[r + 1]
		var slope: float = (lo[1] - hi[1]) / maxf(absf(hi[0] - lo[0]), 0.02)
		for i in segs:
			var n0 := Vector3(sin(TAU * i / segs), slope, cos(TAU * i / segs)).normalized()
			var n1 := Vector3(sin(TAU * (i + 1) / segs), slope, cos(TAU * (i + 1) / segs)).normalized()
			quad(tex, at.call(lo, i), at.call(lo, i + 1), at.call(hi, i + 1), at.call(hi, i), color, Vector2.ONE, [n0, n1, n1, n0])
			var uv: PackedVector2Array = _surfaces[tex][3]
			var u0 := tiles.x * i / segs
			var u1 := tiles.x * (i + 1) / segs
			var v0: float = tiles.y * (1.0 - (lo[0] - low) / span)
			var v1: float = tiles.y * (1.0 - (hi[0] - low) / span)
			var k := uv.size() - 6
			for pair: Vector2 in [Vector2(u0, v0), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1)]:
				uv[k] = pair
				k += 1
			_surfaces[tex][3] = uv
	if caps:
		for top: bool in [false, true]:
			var ring: Array = rings[-1] if top else rings[0]
			if ring[1] < 0.004:
				continue
			var mid := Vector3(0, ring[0], ring[3] if ring.size() > 3 else 0.0)
			for i in range(0, segs, 2):
				var a: Vector3 = at.call(ring, i)
				var b: Vector3 = at.call(ring, i + 1)
				var c: Vector3 = at.call(ring, i + 2)
				if top:
					quad(tex, mid, a, b, c, color, Vector2.ONE * maxf(0.3, ring[1] * 0.7))
				else:
					quad(tex, mid, c, b, a, color.darkened(0.3), Vector2(0.3, 0.3))
	xf = old


func cylinder(tex: String, radius: float, height: float, pos: Vector3, color := Color.WHITE, segs := 8, top := -1.0, rot := Vector3.ZERO, tiles := Vector2(2, 1)) -> void:
	var t := radius if top < 0.0 else top
	loft(tex, [[-height / 2, radius, radius], [height / 2, t, t]], segs, pos, color, tiles, rot)


func ball(tex: String, radius: Vector3, pos: Vector3, color := Color.WHITE, segs := 8) -> void:
	var rings: Array = []
	for i in 5:
		var a := -PI / 2 + PI * i / 4.0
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
