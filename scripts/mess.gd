class_name Mess
extends Node3D
## Bodily fluids and body parts. Flying bits leave a splat on whatever they hit, and splats stay for the whole match.
## Each peer makes its own mess, so nobody's puddles match exactly, and nothing here affects the rules.

const COLORS := {"blood": Color(0.62, 0.03, 0.03), "puke": Color(0.72, 0.78, 0.18), "poop": Color(0.36, 0.2, 0.08), "pee": Color(0.93, 0.8, 0.2)}
const SPLATS_EACH := 1500  # per picture; the oldest are painted over
const BITS_MAX := 260
const CART_SPLATS := 26

var sfx: Sfx
var _layers: Array[MultiMesh] = []
var _next: Array[int] = [0, 0, 0, 0]
var _bits: Array[Dictionary] = []  # {node, v, spin, color, size, solid, t}
var _resting: Array[Node3D] = []
var _on_carts := {}  # model node -> splat nodes
var _drop_meshes := {}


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
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func clear() -> void:
	for i in 4:
		_next[i] = 0
		_layers[i].visible_instance_count = 0
	for b in _bits:
		b.node.queue_free()
	_bits.clear()
	for node in _resting:
		node.queue_free()
	_resting.clear()
	for list: Array in _on_carts.values():
		for node: Node3D in list:
			node.queue_free()
	_on_carts.clear()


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
		_throw(_drop_mesh(what), at, push, COLORS[what], randf_range(0.18, 0.5), false)


## A whole person's worth.
func burst(at: Vector3) -> void:
	sfx.burst(at, Color(0.6, 0.04, 0.04), 40, 6.5, 0.5, 0.7, 7.0)
	sfx.burst(at, Color(0.85, 0.3, 0.25), 20, 4.0, 0.8, 0.45, 2.0)
	for i in 20:
		var a := TAU * i / 20.0 + randf() * 0.3
		var out := Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 8.5) + Vector3.UP * randf_range(2.5, 8.0)
		_throw(Props.mesh("giblet:%d" % [0, 0, 1, 2, 0, 3, 4, 5, 2, 0][i % 10]), at + Vector3(randf_range(-0.2, 0.2), randf_range(-0.5, 0.5), randf_range(-0.2, 0.2)), out, COLORS.blood, randf_range(0.5, 1.1), true)
	for what: Array in [["blood", 34, 7.5], ["puke", 9, 5.0], ["poop", 9, 5.0]]:
		fling(at, what[0], what[1], Vector3.UP * 2.5, what[2])
	var floor_at := Vector3(at.x, 0, at.z)
	splat(floor_at, Vector3.UP, COLORS.blood, 3.4)
	for i in 7:
		splat(floor_at + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 2.4, Vector3.UP, COLORS[["blood", "blood", "blood", "puke", "poop"].pick_random()], randf_range(0.7, 1.9))


func _drop_mesh(what: String) -> ArrayMesh:
	if not _drop_meshes.has(what):
		var g := Geo.new()
		g.ball("food", Vector3(0.05, 0.05, 0.05), Vector3.ZERO, COLORS[what].lightened(0.1), 6)
		_drop_meshes[what] = g.build()
	return _drop_meshes[what]


func _throw(mesh: Mesh, at: Vector3, velocity: Vector3, color: Color, size: float, solid: bool) -> void:
	if _bits.size() >= BITS_MAX:
		return
	var node := Geo.put(self, mesh, at)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3.ONE * (randf_range(0.9, 1.5) if solid else randf_range(0.6, 1.4))
	_bits.append({"node": node, "v": velocity, "spin": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)), "color": color, "size": size, "solid": solid, "t": 0.0})


func _physics_process(delta: float) -> void:
	if _bits.is_empty():
		return
	var space := get_world_3d().direct_space_state
	for i in range(_bits.size() - 1, -1, -1):
		var b := _bits[i]
		var node: Node3D = b.node
		b.t += delta
		b.v.y -= 15.0 * delta
		var next: Vector3 = node.position + b.v * delta
		var query := PhysicsRayQueryParameters3D.create(node.position, next)
		var struck := space.intersect_ray(query)
		if struck.is_empty() or struck.collider is Player:
			node.position = next
			node.rotation += b.spin * delta
			if b.t > 6.0:
				node.queue_free()
				_bits.remove_at(i)
			continue
		var normal: Vector3 = struck.normal
		var cart := (struck.collider as Node).get_parent() as Stall
		if cart:
			_stain_cart(cart, struck.position, normal, b.color, b.size)
		else:
			splat(struck.position, normal, b.color, b.size)
		if b.solid and b.v.length() > 1.6 and normal != Vector3.ZERO:
			# Bounce, slapping down another splat each time.
			node.position = struck.position + normal * 0.05
			b.v = b.v.bounce(normal) * 0.38
			b.size *= 0.7
			if randf() < 0.35:
				sfx.play("splat", node.position, -12.0, 0.3)
			continue
		_bits.remove_at(i)
		if not b.solid or normal.y < 0.5 or cart:
			node.queue_free()
			continue
		node.position = struck.position + Vector3(0, 0.09, 0)
		node.rotation = Vector3(0, node.rotation.y, 0)
		_resting.append(node)
		if _resting.size() > 220:
			_resting.pop_front().queue_free()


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
