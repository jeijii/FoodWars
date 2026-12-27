class_name Geo
## Builds one mesh out of many shapes, grouped by texture. Everything in the game is modelled with this.

var xf := Transform3D.IDENTITY  # applied to every shape added
var boxy := 0.0  # 0 = round lofts, 1 = square ones; use 4, 8 or 12 sides
var crease := 0.6  # turns sharper than this get a hard edge
var asset := ""  # what is being modelled, so that a skin can be for one thing only
var inward := false  # face the inside, for pots and tubs
var _surfaces := {}
static var ignore_made := false  # the model maker wants to see what it is replacing


## Corners go bottom-left, bottom-right, top-right, top-left as seen from outside.
func quad(tex: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color := Color.WHITE, tiles := Vector2.ONE, normals: Array[Vector3] = [], corners: Array[Vector2] = []) -> void:
	var s := _surface(asset + "." + tex if asset else tex)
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
	var low: float = rings[0][0]
	var span := maxf(rings[-1][0] - low, 0.001)
	var widest: Array = rings[0]
	for ring: Array in rings:
		if ring[1] > widest[1]:
			widest = ring
	# The outline seen from above, and which way each side of it faces.
	var outline := PackedVector2Array()
	for i in segs + 1:
		var a := TAU * (i % segs) / segs
		var d := Vector2(sin(a), cos(a))
		outline.append(d * lerpf(1.0, 1.0 / maxf(absf(d.x), absf(d.y)), boxy))
	var sides := PackedVector2Array()
	for i in segs:
		var e := (outline[i + 1] - outline[i]) * Vector2(widest[1], widest[2])
		sides.append(Vector2(-e.y, e.x).normalized())
	var leans: Array[float] = []
	for r in rings.size() - 1:
		leans.append(atan((rings[r][1] - rings[r + 1][1]) / maxf(absf(rings[r + 1][0] - rings[r][0]), 0.0005)))
	var points: Array[PackedVector3Array] = []
	for ring: Array in rings:
		var line := PackedVector3Array()
		for d in outline:
			line.append(Vector3(d.x * ring[1], ring[0], d.y * ring[2] + (ring[3] if ring.size() > 3 else 0.0)))
		points.append(line)
	for r in rings.size() - 1:
		var below := leans[r]
		var above := leans[r]
		if r > 0 and absf(leans[r - 1] - leans[r]) < crease:
			below = (leans[r - 1] + leans[r]) / 2.0
		if r < leans.size() - 1 and absf(leans[r + 1] - leans[r]) < crease:
			above = (leans[r + 1] + leans[r]) / 2.0
		var v0: float = tiles.y * (1.0 - (rings[r][0] - low) / span)
		var v1: float = tiles.y * (1.0 - (rings[r + 1][0] - low) / span)
		for i in segs:
			var u0 := tiles.x * i / segs
			var u1 := tiles.x * (i + 1) / segs
			var a0 := _shared(sides[i], sides[(i + segs - 1) % segs])
			var a1 := _shared(sides[i], sides[(i + 1) % segs])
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
				var c := line[mini(i + 2, segs)]
				var way := Vector3.UP if up else Vector3.DOWN
				if up:
					quad(tex, mid, a, b, c, color, Vector2.ONE, [way, way, way, way], [flat.call(mid), flat.call(a), flat.call(b), flat.call(c)])
				else:
					quad(tex, mid, c, b, a, color.darkened(0.3), Vector2.ONE, [way, way, way, way], [flat.call(mid), flat.call(c), flat.call(b), flat.call(a)])
	xf = old


## Neighbouring sides share their shading unless the corner between them is sharp.
func _shared(side: Vector2, next: Vector2) -> Vector2:
	return (side + next).normalized() if absf(side.angle_to(next)) < crease else side


static func _lean(side: Vector2, lean: float) -> Vector3:
	return Vector3(side.x * cos(lean), sin(lean), side.y * cos(lean))


func cylinder(tex: String, radius: float, height: float, pos: Vector3, color := Color.WHITE, segs := 8, top := -1.0, rot := Vector3.ZERO, tiles := Vector2(2, 1)) -> void:
	var t := radius if top < 0.0 else top
	loft(tex, [[-height / 2, radius, radius], [height / 2, t, t]], segs, pos, color, tiles, rot)


func ball(tex: String, radius: Vector3, pos: Vector3, color := Color.WHITE, segs := 8) -> void:
	var rings: Array = []
	for i in 5:
		var a := -PI / 2 + PI * i / 4.0
		rings.append([sin(a) * radius.y, maxf(cos(a) * radius.x, 0.001), maxf(cos(a) * radius.z, 0.001)])
	loft(tex, rings, segs, pos, color)


## A stuffed bin bag with a knot on top.
func sack(size: Vector3, pos: Vector3, color := Color.WHITE, turn := 0.0) -> void:
	var was := boxy
	boxy = 0.55
	loft("rubber", [[-size.y, size.x * 0.8, size.z * 0.75], [-size.y * 0.55, size.x, size.z], [size.y * 0.25, size.x * 0.85, size.z * 0.9, size.z * 0.08], [size.y * 0.8, size.x * 0.28, size.z * 0.3, size.z * 0.12],
		[size.y * 0.95, size.x * 0.08, size.z * 0.08, size.z * 0.12], [size.y * 1.25, size.x * 0.24, size.z * 0.14, size.z * 0.12]], 8, pos, color, Vector2(2, 1), Vector3(0.08, turn, 0.06))
	boxy = was


func _surface(name: String) -> Array:
	if not _surfaces.has(name):
		_surfaces[name] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
	return _surfaces[name]


## Copies another model in, so that many can be drawn in one go. Each keeps its own grime and glow.
func merge(other: Geo, place: Transform3D, grime := 0.0, glow := 0.0) -> void:
	for name: String in other._surfaces:
		var from: Array = other._surfaces[name]
		var to := _surface("%s|%s|%s" % [name, grime, glow])
		to[0].append_array(place * (from[0] as PackedVector3Array))
		to[1].append_array(Transform3D(place.basis, Vector3.ZERO) * (from[1] as PackedVector3Array))
		to[2].append_array(from[2])
		to[3].append_array(from[3])


func bounds() -> AABB:
	var box := AABB()
	var first := true
	for s: Array in _surfaces.values():
		for i in range(0, s[0].size(), 2):
			box = AABB(s[0][i], Vector3.ZERO) if first else box.expand(s[0][i])
			first = false
	return box


## A model made with tools/model_maker, if there is one for this asset. It takes the place of the one built in code.
static func made(called: String) -> Geo:
	var file := "res://assets/models/%s.res" % called
	if ignore_made or not ResourceLoader.exists(file):
		return null
	var g := Geo.new()
	g.asset = called
	g.add_mesh("model_" + called, load(file))
	return g


## Copies in a finished mesh.
func add_mesh(tex: String, mesh: Mesh) -> void:
	var from := mesh.surface_get_arrays(0)
	var index: PackedInt32Array = from[Mesh.ARRAY_INDEX]
	var to := _surface(tex)
	for i in index:
		to[0].append(xf * from[Mesh.ARRAY_VERTEX][i])
		to[1].append((xf.basis * from[Mesh.ARRAY_NORMAL][i]).normalized())
		to[2].append(Color.WHITE)
		to[3].append(from[Mesh.ARRAY_TEX_UV][i])


func is_empty() -> bool:
	return _surfaces.is_empty()


## One surface for everything, whatever it is made of: every separate surface has to be drawn separately, and that
## is what costs time. The skin editor keeps them apart, to be able to change one texture on its own.
func build(grime := 0.0) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var all: Array = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
	var pages := PackedVector2Array()
	for key: String in _surfaces:
		var s: Array = _surfaces[key]
		var about := key.split("|")
		var name := about[0]
		var dirt := float(about[1]) if about.size() > 1 else grime
		var glow := float(about[2]) if about.size() > 1 else 0.0
		if Art.base(name) == "coals":
			glow = 0.35
		if Art.packed and not Art.holes(name):
			for i in 4:
				all[i].append_array(s[i])
			var page := PackedVector2Array()
			page.resize(s[0].size())
			page.fill(Vector2(Art.page(name), roundf(dirt * 100.0) + 128.0 * roundf(glow * 50.0)))
			pages.append_array(page)
		else:
			_add(mesh, s, PackedVector2Array(), Art.mat(name, dirt, glow))
	if not pages.is_empty():
		_add(mesh, all, pages, Art.everything())
	return mesh


static func _add(mesh: ArrayMesh, s: Array, pages: PackedVector2Array, material: Material) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = s[0]
	arrays[Mesh.ARRAY_NORMAL] = s[1]
	arrays[Mesh.ARRAY_COLOR] = s[2]
	arrays[Mesh.ARRAY_TEX_UV] = s[3]
	if not pages.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = pages
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


func attach(parent: Node3D, pos := Vector3.ZERO, grime := 0.0) -> MeshInstance3D:
	return put(parent, build(grime), pos)


static func put(parent: Node3D, mesh: Mesh, pos := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	parent.add_child(node)
	return node
