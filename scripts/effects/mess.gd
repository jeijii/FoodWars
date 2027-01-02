class_name Mess
extends Node3D
## Bodily fluids and body parts. Flying bits leave a splat on whatever they hit, and splats stay for the whole match.
## Each peer makes its own mess, so nobody's puddles match exactly, and nothing here affects the rules.

const COLORS := {"blood": Color(0.62, 0.03, 0.03), "puke": Color(0.72, 0.78, 0.18), "poop": Color(0.36, 0.2, 0.08), "pee": Color(0.93, 0.8, 0.2),
	"ketchup": Color(0.8, 0.07, 0.04), "mustard": Color(1.0, 0.78, 0.08),
	"broth": Color(0.62, 0.42, 0.2), "curry": Color(0.9, 0.48, 0.1), "salsa": Color(0.7, 0.16, 0.06)}
const LEFTOVERS: Array[String] = ["ketchup", "broth", "curry", "salsa"]  # what each trade's food leaves behind
const SPLATS_EACH := 1500  # per picture; the oldest are painted over
const DROPS_MAX := 220  # of blood and such in the air at once
const GIBLETS_EACH := 24  # lying around, of each of the six kinds; the oldest are used again
const CART_SPLATS := 26

var sfx: Sfx
var _layers: Array[MultiMesh] = []
var _next: Array[int] = [0, 0, 0, 0]
var _bits: Array[Dictionary] = []  # in the air: {mm, i, at, from, turn, scale, v, spin, color, size, solid, t}
var _drops: MultiMesh  # all drawn in one go, and so is each kind of giblet
var _giblets: Array[MultiMesh] = []
var _next_drop := 0
var _next_giblet: Array[int] = [0, 0, 0, 0, 0, 0]
var _tick := 0
var _on_carts := {}  # model node -> splat nodes


func _ready() -> void:
	for i in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var quad := QuadMesh.new()
		quad.material = Art.mat("splat%d" % i)
		mm.mesh = quad
		mm.instance_count = SPLATS_EACH
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 40, 120))
		_layers.append(mm)
		_show(mm)
	var g := Geo.new()
	g.ball("food", Vector3(0.05, 0.05, 0.05), Vector3.ZERO, Color.WHITE, 6)
	_drops = _many(g.build(), DROPS_MAX, true)
	for i in 6:
		_giblets.append(_many(Props.mesh("giblet:%d" % i), GIBLETS_EACH, false))

	_bury()


func _many(mesh: Mesh, count: int, colors: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 40, 120))
	_show(mm)
	return mm


func _show(mm: MultiMesh) -> void:
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func clear() -> void:
	_bits.clear()
	_next.fill(0)
	_next_drop = 0
	_next_giblet.fill(0)
	_bury()
	for list: Array in _on_carts.values():
		for node: Node3D in list:
			node.queue_free()
	_on_carts.clear()


## One of everything stays under the street. Something that is drawn for the first time makes the picture stutter,
## and that should not be at the first punch.
func _bury() -> void:
	var under := Transform3D(Basis.IDENTITY, Vector3(-8, -1.5, -7))
	for mm: MultiMesh in _layers + [_drops] + _giblets:
		if mm.use_colors:
			mm.set_instance_color(0, COLORS.blood)
		mm.set_instance_transform(0, under)
		mm.visible_instance_count = 1


## Paints one splat on a surface.
func splat(at: Vector3, normal: Vector3, color: Color, size: float) -> void:
	var wall := absf(normal.y) < 0.5
	var kind := 3 if wall and randf() < 0.65 else randi() % 3
	var i := _next[kind] % SPLATS_EACH
	_next[kind] += 1
	var up := Vector3.UP if wall else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var facing := Basis.looking_at(-normal, up)
	# A hair's breadth apart, so that overlapping splats do not flicker.
	var lift := (0.07 if normal.y > 0.5 and at.y < 0.05 else 0.012) + 0.00001 * i
	_layers[kind].set_instance_transform(i, Transform3D(facing * Basis.from_scale(Vector3(size, size * (1.5 if kind == 3 else 1.0), 1)), at + normal * lift))
	_layers[kind].set_instance_color(i, color.lightened(randf() * 0.12).darkened(randf() * 0.25))
	_layers[kind].visible_instance_count = mini(_next[kind], SPLATS_EACH)


func soak(at: Vector3, what: String) -> void:
	splat(Vector3(at.x, 0, at.z) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)), Vector3.UP, COLORS[what], randf_range(0.6, 1.2))


## Throws droplets that splat where they land.
func fling(at: Vector3, what: String, count: int, velocity: Vector3, spread: float) -> void:
	for i in count:
		var push := velocity * randf_range(0.6, 1.25) + Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)) * spread
		_throw(-1, at, push, COLORS[what], randf_range(0.18, 0.5))


## A whole person's worth.
func burst(at: Vector3) -> void:
	sfx.burst(at, Color(0.6, 0.04, 0.04), 40, 6.5, 0.5, 0.7, 7.0)
	sfx.burst(at, Color(0.85, 0.3, 0.25), 20, 4.0, 0.8, 0.45, 2.0)
	for i in 20:
		var a := TAU * i / 20.0 + randf() * 0.3
		var out := Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 8.5) + Vector3.UP * randf_range(2.5, 8.0)
		_throw([0, 0, 1, 2, 0, 3, 4, 5, 2, 0][i % 10], at + Vector3(randf_range(-0.2, 0.2), randf_range(-0.5, 0.5), randf_range(-0.2, 0.2)), out, COLORS.blood, randf_range(0.5, 1.1))
	for what: Array in [["blood", 34, 7.5], ["puke", 9, 5.0], ["poop", 9, 5.0]]:
		fling(at, what[0], what[1], Vector3.UP * 2.5, what[2])
	var floor_at := Vector3(at.x, 0, at.z)
	splat(floor_at, Vector3.UP, COLORS.blood, 3.4)
	for i in 7:
		splat(floor_at + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 2.4, Vector3.UP, COLORS[["blood", "blood", "blood", "puke", "poop"].pick_random()], randf_range(0.7, 1.9))


## Where the giant hot dog came down.
func sauce(at: Vector3) -> void:
	for what: String in ["ketchup", "mustard"]:
		fling(at + Vector3(0, 0.8, 0), what, 26, Vector3.UP * 4.0, 8.0)
		for i in 6:
			splat(Vector3(at.x, 0, at.z) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 3.5, Vector3.UP, COLORS[what], randf_range(1.2, 2.8))


## A giblet, or a drop when `which` is -1.
func _throw(which: int, at: Vector3, velocity: Vector3, color: Color, size: float) -> void:
	var solid := which >= 0
	var mm := _giblets[which] if solid else _drops
	var i := 0
	if solid:
		i = _next_giblet[which] % GIBLETS_EACH
		_next_giblet[which] += 1
	else:
		i = _next_drop % DROPS_MAX
		_next_drop += 1
		mm.set_instance_color(i, color.lightened(0.1))
	for k in _bits.size():  # its last user is still in the air
		if _bits[k].i == i and _bits[k].mm == mm:
			_bits.remove_at(k)
			break
	var b := {"mm": mm, "i": i, "at": at, "from": at, "turn": Vector3(randf() * TAU, randf() * TAU, 0), "scale": randf_range(0.9, 1.5) if solid else randf_range(0.6, 1.4), "v": velocity, "spin": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)), "color": color, "size": size, "solid": solid, "t": 0.0}
	_bits.append(b)
	_place(b)
	mm.visible_instance_count = mini(_next_giblet[which] if solid else _next_drop, mm.instance_count)


func _place(b: Dictionary) -> void:
	b.mm.set_instance_transform(b.i, Transform3D(Basis.from_euler(b.turn).scaled(Vector3.ONE * b.scale), b.at))


func _drop(k: int) -> void:
	var b := _bits[k]
	b.scale = 0.0001
	_place(b)
	_bits.remove_at(k)


func _physics_process(delta: float) -> void:
	if _bits.is_empty():
		return
	_tick += 1
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 1  # not players
	for k in range(_bits.size() - 1, -1, -1):
		var b := _bits[k]
		b.t += delta
		b.v.y -= 15.0 * delta
		b.at += b.v * delta
		b.turn += b.spin * delta
		if (b.i + _tick) % 2:  # looking where it goes is the slow part, so every other step
			_place(b)
			continue
		query.from = b.from
		query.to = b.at
		var struck := space.intersect_ray(query)
		if struck.is_empty():
			b.from = b.at
			_place(b)
			if b.t > 6.0:
				_drop(k)
			continue
		var normal: Vector3 = struck.normal
		var cart := (struck.collider as Node).get_parent() as Stall
		if cart:
			_stain_cart(cart, struck.position, normal, b.color, b.size)
		else:
			splat(struck.position, normal, b.color, b.size)
		if b.solid and b.v.length() > 1.6 and normal != Vector3.ZERO:
			# Bounce, slapping down another splat each time.
			b.at = struck.position + normal * 0.05
			b.from = b.at
			b.v = b.v.bounce(normal) * 0.38
			b.size *= 0.7
			_place(b)
			if randf() < 0.35:
				sfx.play("splat", b.at, -12.0, 4.0)
			continue
		if not b.solid or normal.y < 0.5 or cart:
			_drop(k)
			continue
		b.at = struck.position + Vector3(0, 0.09, 0)
		b.turn = Vector3(0, b.turn.y, 0)
		_place(b)
		_bits.remove_at(k)


## Carts move, so their stains are stuck to them.
func _stain_cart(cart: Stall, at: Vector3, normal: Vector3, color: Color, size: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * minf(size, 0.55)
	var node := MeshInstance3D.new()
	node.mesh = quad
	var m := Art.unique("splat%d" % (randi() % 4))
	m.set_shader_parameter("tint", color)
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cart.add_child(node)
	var up := Vector3.UP if absf(normal.y) < 0.5 else Vector3.FORWARD
	node.global_transform = Transform3D(Basis.looking_at(-normal, up), at + normal * randf_range(0.02, 0.03))
	if not _on_carts.has(cart):
		_on_carts[cart] = []
	_on_carts[cart].append(node)
	if _on_carts[cart].size() > CART_SPLATS:
		_on_carts[cart].pop_front().queue_free()
