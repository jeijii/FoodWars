class_name Town
extends Node3D
## A small town, 96 m across: nine blocks around a market plaza, a ring road, and houses all along the edge.
## Also owns the walking grid that bots and customers use, and the time of day.

const HALF := 48.0
const CELL := 0.5
const SQUARE := 24.0  # how much town is drawn in one go
const BINS: Array[Vector3] = [Vector3(-12.6, 0, -6), Vector3(12.6, 0, 6), Vector3(-4, 0, 17.8), Vector3(9.5, 0, -17.6),
	Vector3(-29.5, 0, -29.3), Vector3(28.4, 0, -28.5), Vector3(-28.4, 0, 31.4), Vector3(33.5, 0, 34.5), Vector3(-41.2, 0, -8), Vector3(41.4, 0, 12.5),
	Vector3(-17, 0, 41.5), Vector3(16, 0, -41.6), Vector3(0, 0, 30.4), Vector3(24, 0, 9.5), Vector3(-20, 0, 12.6), Vector3(-6, 0, -17.6)]
## The districts. Each one has its own appetite, see Rules.
const HOTSPOTS: Array[Dictionary] = [
	{"id": "plaza", "at": Vector3(0, 0, 6)}, {"id": "town_hall", "at": Vector3(0, 0, -23)}, {"id": "park", "at": Vector3(-29, 0, 0)},
	{"id": "petrol", "at": Vector3(25, 0, 0)}, {"id": "bazaar", "at": Vector3(0, 0, 30)}, {"id": "warehouse", "at": Vector3(30, 0, 35)},
	{"id": "flea_market", "at": Vector3(-23.5, 0, -23)}, {"id": "building_site", "at": Vector3(-23, 0, 24.5)}, {"id": "car_park", "at": Vector3(23, 0, -24.5)}]
const STARTS: Array[Vector3] = [Vector3(-23.5, 0, -22), Vector3(22.5, 0, -23), Vector3(-22.5, 0, 23.5), Vector3(30, 0, 36)]
const TRIFLES_SEEN := 24.0  # metres
const RICH_BIN := 27.0  # bins this far out have better leftovers in them
const EXITS: Array[Vector3] = [Vector3(-15, 0, -47), Vector3(15, 0, -47), Vector3(-15, 0, 47), Vector3(15, 0, 47), Vector3(-47, 0, -15), Vector3(-47, 0, 15), Vector3(47, 0, -15), Vector3(47, 0, 15)]
const TRUCK_ROUTE: Array[Vector3] = [Vector3(-44, 0, -44), Vector3(-15, 0, -44), Vector3(-15, 0, -15), Vector3(15, 0, -15), Vector3(15, 0, -44), Vector3(44, 0, -44),
	Vector3(44, 0, 15), Vector3(15, 0, 15), Vector3(15, 0, 44), Vector3(-15, 0, 44), Vector3(-15, 0, 15), Vector3(-44, 0, 15)]
const PLASTERS: Array[Color] = [Color(0.95, 0.82, 0.62), Color(0.88, 0.62, 0.46), Color(0.72, 0.77, 0.72), Color(1.0, 0.94, 0.8), Color(0.78, 0.7, 0.62), Color(0.93, 0.72, 0.52), Color(0.68, 0.74, 0.82)]

var grid := AStarGrid2D.new()
var footprints: Array[Rect2] = []  # for the map
var sun: DirectionalLight3D
var env: Environment
var sky: ShaderMaterial
var places := {}  # kind of thing -> where one stands, for the skin editor
var _warm := 5  # frames of night at the start, or the game stops to prepare it at the first dusk
var _streetscape := {}  # map square -> Geo
var _trifles := {}  # by where they are, see `_trifle`
var _hands: Array[MeshInstance3D] = []  # of the town hall clock: hour, minute, hour, minute...
var _lamps: Array[OmniLight3D] = []
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	_random.seed = 7
	var side := int(HALF * 2 / CELL)
	grid.region = Rect2i(0, 0, side, side)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = Vector2(-HALF + CELL / 2, -HALF + CELL / 2)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	_sky()
	_ground()
	_blocks()
	_edge()
	_plaza()
	_park()
	_petrol_station()
	_yard()
	_corners()
	_streets()
	for bin in BINS:
		_dumpster(bin)
	for square: Vector3i in _streetscape:
		var node := (_streetscape[square] as Geo).attach(self)
		if square.y == 0:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streetscape.clear()
	for spot: Vector2i in _trifles:
		var node := (_trifles[spot] as Geo).attach(self)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = TRIFLES_SEEN
	_trifles.clear()
	set_hour(Rules.START_HOUR)


## Nothing here moves, so neighbours share one mesh per square of the map.
func _stand(g: Geo, at := Vector3.ZERO, grime := 0.0, yaw := 0.0, glow := 0.0, shadow := true) -> void:
	var place := Transform3D(Basis(Vector3.UP, yaw), at)
	var box := place * g.bounds()
	if not places.has(g.asset):
		places[g.asset] = box
	var mid := box.get_center()
	var square := Vector3i(roundi(mid.x / SQUARE), int(shadow), roundi(mid.z / SQUARE))
	if not _streetscape.has(square):
		_streetscape[square] = Geo.new()
	(_streetscape[square] as Geo).merge(g, place, grime, glow)


## Small things with a lot of corners, like what is in the bins: only drawn when somebody is near enough to tell.
func _trifle(g: Geo, at := Vector3.ZERO) -> void:
	var mid := at + g.bounds().get_center()
	var spot := Vector2i(roundi(mid.x / 6.0), roundi(mid.z / 6.0))
	if not _trifles.has(spot):
		_trifles[spot] = Geo.new()
	(_trifles[spot] as Geo).merge(g, Transform3D(Basis.IDENTITY, at))


static func district(at: Vector3) -> int:
	var best := 0
	for i in HOTSPOTS.size():
		if at.distance_squared_to(HOTSPOTS[i].at) < at.distance_squared_to(HOTSPOTS[best].at):
			best = i
	return best


static func place_name(i: int) -> String:
	return Text.of("places." + HOTSPOTS[i].id)


static func rich_bin(i: int) -> bool:
	return Vector2(BINS[i].x, BINS[i].z).length() > RICH_BIN


# --- Walking -------------------------------------------------------------

func _cell(at: Vector3) -> Vector2i:
	var n := grid.region.size.x - 1
	return Vector2i(clampi(int((at.x + HALF) / CELL), 0, n), clampi(int((at.z + HALF) / CELL), 0, n))


func _center(cell: Vector2i) -> Vector3:
	var p := grid.get_point_position(cell)
	return Vector3(p.x, 0, p.y)


func is_free(at: Vector3) -> bool:
	return absf(at.x) < HALF - 0.6 and absf(at.z) < HALF - 0.6 and not grid.is_point_solid(_cell(at))


func nearest_free(at: Vector3) -> Vector3:
	var c := _cell(at)
	if not grid.is_point_solid(c):
		return Vector3(clampf(at.x, -HALF + 0.7, HALF - 0.7), 0, clampf(at.z, -HALF + 0.7, HALF - 0.7))
	for r in range(1, 24):
		var best := Vector3.INF
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var p := c + Vector2i(x, y)
				if grid.is_in_boundsv(p) and not grid.is_point_solid(p) and _center(p).distance_squared_to(at) < best.distance_squared_to(at):
					best = _center(p)
		if best != Vector3.INF:
			return best
	return Vector3.ZERO


func line_clear(a: Vector3, b: Vector3) -> bool:
	var steps := int(a.distance_to(b) / 0.25) + 1
	for i in steps + 1:
		if grid.is_point_solid(_cell(a.lerp(b, float(i) / steps))):
			return false
	return true


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start := nearest_free(from)
	var goal := nearest_free(to)
	var cells := grid.get_id_path(_cell(start), _cell(goal), true)
	var out := PackedVector3Array()
	if cells.is_empty():
		return out
	# Cut the corners the grid put in: keep only the points where the straight line is blocked.
	var points: Array[Vector3] = []
	for c in cells:
		points.append(_center(c))
	points[-1] = goal
	var here := start
	var i := 0
	while i < points.size():
		var far := i
		var step := 16
		while step > 0:
			while far + step < points.size() and line_clear(here, points[far + step]):
				far += step
			step /= 2
		here = points[far]
		out.append(here)
		i = far + 1
	return out


## Marks a rectangle as unwalkable, with room for shoulders.
func _block(x0: float, z0: float, x1: float, z1: float, margin := 0.38) -> void:
	var a := _cell(Vector3(x0 - margin + CELL / 2, 0, z0 - margin + CELL / 2))
	var b := _cell(Vector3(x1 + margin - CELL / 2, 0, z1 + margin - CELL / 2))
	grid.fill_solid_region(Rect2i(a, b - a + Vector2i.ONE), true)


func _collider(size: Vector3, at: Vector3, yaw := 0.0, walk := true) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = yaw
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.add_child(shape)
	add_child(body)
	if walk and at.y - size.y / 2 < 1.6:
		var c := absf(cos(yaw))
		var s := absf(sin(yaw))
		var hx := (size.x * c + size.z * s) / 2
		var hz := (size.x * s + size.z * c) / 2
		_block(at.x - hx, at.z - hz, at.x + hx, at.z + hz)


# --- Time of day ---------------------------------------------------------

func _sky() -> void:
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 46.0
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.2
	add_child(sun)
	sky = ShaderMaterial.new()
	sky.shader = Art.shader(Art.SKY)
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


static func darkness(hour: float) -> float:
	return clampf(maxf(smoothstep(18.0, 20.0, hour), 1.0 - smoothstep(5.0, 6.5, hour)), 0.0, 1.0)


func set_hour(hour: float) -> void:
	for i in _hands.size():
		_hands[i].rotation.z = -TAU * (fmod(hour, 1.0) if i % 2 else hour / 12.0)
	_warm = maxi(_warm - 1, 0)
	if _warm > 0:
		hour = 0.0
	var night := darkness(hour)
	var golden := clampf(1.0 - absf(hour - 18.0) / 2.2, 0.0, 1.0) + clampf(1.0 - absf(hour - 6.3) / 1.6, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("night", night)
	var arc := (hour - 6.0) / 12.5 * PI if night < 0.99 else 1.1
	sun.rotation = Vector3(-clampf(sin(arc), 0.28, 0.92) * 1.15, lerpf(1.5, -1.0, clampf((hour - 6.0) / 12.5, 0.0, 1.0)) if night < 0.99 else 0.6, 0)
	sun.light_color = Color(1.0, 0.93, 0.78).lerp(Color(1.0, 0.6, 0.32), minf(golden, 1.0)).lerp(Color(0.5, 0.62, 1.0), night)
	sun.light_energy = lerpf(1.18, 0.3, night)
	env.ambient_light_color = Color(0.64, 0.69, 0.8).lerp(Color(0.68, 0.52, 0.5), minf(golden, 1.0) * 0.6).lerp(Color(0.34, 0.38, 0.58), night)
	env.ambient_light_energy = lerpf(0.76, 0.6, night)
	var horizon := Color(0.8, 0.82, 0.8).lerp(Color(0.96, 0.6, 0.34), minf(golden, 1.0)).lerp(Color(0.1, 0.12, 0.22), night)
	var top := Color(0.2, 0.42, 0.76).lerp(Color(0.32, 0.32, 0.55), minf(golden, 1.0)).lerp(Color(0.02, 0.03, 0.09), night)
	sky.set_shader_parameter("top", Vector3(top.r, top.g, top.b))
	sky.set_shader_parameter("horizon", Vector3(horizon.r, horizon.g, horizon.b))
	env.fog_light_color = horizon
	# One lamp at a time: working out what each of them shines on takes a moment, and all at once the game would hitch.
	var switched := false
	for lamp in _lamps:
		lamp.light_energy = night * 2.6
		if lamp.visible != (night > 0.02) and (_warm > 0 or not switched):
			lamp.visible = night > 0.02
			switched = true


func _lamp(at: Vector3, reach := 11.0, color := Color(1.0, 0.78, 0.52)) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.omni_range = reach
	light.omni_attenuation = 0.9
	light.light_color = color
	light.light_specular = 0.0
	add_child(light)
	_lamps.append(light)


# --- Ground --------------------------------------------------------------

func _floor(tex: String, x0: float, z0: float, x1: float, z1: float, y: float, tile: float, tint := Color.WHITE) -> void:
	var x := x0
	while x < x1 - 0.01:
		var nx := minf(x + 16.0, x1)
		var z := z0
		while z < z1 - 0.01:
			var nz := minf(z + 16.0, z1)
			var g := Geo.new()
			g.asset = "ground"
			var s := Vector2(nx - x, nz - z)
			g.quad(tex, Vector3(-s.x / 2, 0, s.y / 2), Vector3(s.x / 2, 0, s.y / 2), Vector3(s.x / 2, 0, -s.y / 2), Vector3(-s.x / 2, 0, -s.y / 2), tint, s * tile)
			_stand(g, Vector3((x + nx) / 2, y, (z + nz) / 2), 0.0, 0.0, 0.0, false)
			z = nz
		x = nx


func _ground() -> void:
	_collider(Vector3(HALF * 2 + 20, 1, HALF * 2 + 20), Vector3(0, -0.5, 0), 0.0, false)
	_floor("asphalt", -HALF, -HALF, HALF, HALF, 0.0, 0.25)
	var starts := [-40.0, -11.0, 19.0]
	var ends := [-19.0, 11.0, 40.0]
	for i in 3:
		for j in 3:
			_floor("sidewalk", starts[i] - 1.5, starts[j] - 1.5, ends[i] + 1.5, ends[j] + 1.5, 0.03, 0.5)
	_floor("cobble", -11, -11, 11, 11, 0.045, 0.55)
	_floor("paving", -11, -32, 11, -19, 0.045, 0.35)
	_floor("cobble", -11, 19, 11, 40, 0.045, 0.55, Color(1.0, 0.92, 0.84))
	_floor("grass", -40, -11, -19, 11, 0.045, 0.3)
	_floor("dirt", 19, 19, 40, 40, 0.045, 0.25)
	_floor("dirt", -40, -40, -19, -19, 0.045, 0.3)
	_floor("cobble", 19, -40, 40, -19, 0.045, 0.55)
	_floor("cobble", -40, 19, -19, 40, 0.045, 0.55)
	# Pavement along the ring road, and faded centre lines.
	for s: float in [-1.0, 1.0]:
		_floor("sidewalk", -HALF, minf(s * 46.2, s * HALF), HALF, maxf(s * 46.2, s * HALF), 0.03, 0.5)
		_floor("sidewalk", minf(s * 46.2, s * HALF), -46.2, maxf(s * 46.2, s * HALF), 46.2, 0.03, 0.5)
	var g := Geo.new()
	g.asset = "road_lines"
	for line: float in [-43.8, -15.0, 15.0, 43.8]:
		for i in 24:
			var t := -46.0 + 4.0 * i
			if absf(absf(t) - 15) < 4.5 or absf(absf(t) - 43.8) < 4.0:
				continue
			g.box("cloth", Vector3(0.14, 0.012, 1.7), Vector3(line, 0.006, t), Color(0.85, 0.8, 0.62))
			g.box("cloth", Vector3(1.7, 0.012, 0.14), Vector3(t, 0.006, line), Color(0.85, 0.8, 0.62))
	_stand(g, Vector3.ZERO, 0.0, 0.0, 0.0, false)


# --- Buildings -----------------------------------------------------------

func _building(x0: float, z0: float, x1: float, z1: float, floors: int, shops := 0.5) -> void:
	var r := _random
	var size := Vector3(x1 - x0, 3.4 + 2.9 * (floors - 1), z1 - z0)
	var mid := Vector3((x0 + x1) / 2, 0, (z0 + z1) / 2)
	var g := Geo.new()
	g.asset = "house"
	var tint: Color = PLASTERS[r.randi() % PLASTERS.size()]
	var wall: String = ["plaster", "plaster", "plaster_peeled", "plaster", "brick", "plaster", "stone"][r.randi() % 7]
	if wall in ["brick", "stone"]:
		tint = Color(1.0, 0.95, 0.9)
	var trim := tint.lightened(0.25)
	g.box(wall, size, Vector3(0, size.y / 2, 0), tint, 0.32)
	g.box("stone", Vector3(size.x + 0.12, 0.7, size.z + 0.12), Vector3(0, 0.35, 0), tint.darkened(0.3), 0.4)
	g.box("stone", Vector3(size.x + 0.16, 0.18, size.z + 0.16), Vector3(0, 3.3, 0), trim, 0.5)
	# Flat roof with a parapet, or low-pitched tiles.
	if r.randf() < 0.45 and minf(size.x, size.z) < 10.5:
		g.box("roof", Vector3(size.x + 0.9, 1.7, size.z + 0.9), Vector3(0, size.y + 0.85, 0), Color.WHITE, 0.45, Vector3.ZERO, Vector2(0.45, 0.12) if size.x > size.z else Vector2(0.12, 0.45))
		g.box("brick", Vector3(0.6, 1.6, 0.6), Vector3(size.x * 0.22, size.y + 1.3, size.z * 0.18), Color.WHITE, 0.8)
	else:
		for s: float in [-1.0, 1.0]:
			g.box(wall, Vector3(size.x + 0.2, 0.7, 0.25), Vector3(0, size.y + 0.3, s * size.z / 2), trim, 0.4)
			g.box(wall, Vector3(0.25, 0.7, size.z + 0.2), Vector3(s * size.x / 2, size.y + 0.3, 0), trim, 0.4)
		if r.randf() < 0.6:  # water tank
			var at := Vector3(r.randf_range(-0.25, 0.25) * size.x, size.y, r.randf_range(-0.25, 0.25) * size.z)
			g.cylinder("corrugated", 0.9, 1.6, at + Vector3(0, 1.4, 0), Color.WHITE, 10, -1.0, Vector3.ZERO, Vector2(4, 1))
			for i in 4:
				g.box("wood", Vector3(0.1, 0.7, 0.1), at + Vector3(0.6 if i % 2 else -0.6, 0.35, 0.6 if i / 2 else -0.6))
		if r.randf() < 0.7:  # aerial
			var at := Vector3(r.randf_range(-0.35, 0.35) * size.x, size.y + 1.5, r.randf_range(-0.35, 0.35) * size.z)
			g.box("metal", Vector3(0.05, 3.0, 0.05), at, Props.DARK)
			for i in 3:
				g.box("metal", Vector3(0.9 - 0.2 * i, 0.04, 0.04), at + Vector3(0, 0.8 + 0.25 * i, 0), Props.DARK)
	var shutter: String = ["window_green", "window_blue", "window_red"][r.randi() % 3]
	for turn in 4:
		var along := size.x if turn % 2 == 0 else size.z
		var out := size.z / 2 if turn % 2 == 0 else size.x / 2
		var face := Transform3D(Basis(Vector3.UP, turn * PI / 2), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, out))
		var normal := face.basis.z
		var world := mid + normal * (out + 1.0)
		if maxf(absf(world.x), absf(world.z)) > HALF:
			continue
		g.xf = face
		_facade(g, along, floors, shutter, trim, shops)
	g.xf = Transform3D.IDENTITY
	_stand(g, mid, 1.0)
	_collider(size, mid + Vector3(0, size.y / 2, 0))
	footprints.append(Rect2(x0, z0, x1 - x0, z1 - z0))


func _facade(g: Geo, along: float, floors: int, shutter: String, trim: Color, shops: float) -> void:
	var r := _random
	var bays := maxi(int(along / 2.9), 1)
	var step := along / bays
	for floor_index in range(1, floors):
		var y := 3.4 + 2.9 * (floor_index - 1) + 1.45
		for i in bays:
			var x := (i + 0.5) * step - along / 2
			if r.randf() < 0.1:
				continue
			g.box(shutter, Vector3(1.55, 1.6, 0.1), Vector3(x, y, 0.03), Color.WHITE, 0.0)
			g.box("stone", Vector3(1.7, 0.1, 0.24), Vector3(x, y - 0.84, 0.1), trim, 0.5)
			var extra := r.randf()
			if extra < 0.12:  # air conditioner
				g.box("metal", Vector3(0.75, 0.5, 0.4), Vector3(x + 0.3, y - 1.2, 0.24), Color(0.95, 0.95, 0.9), 1.0)
				g.cylinder("rubber", 0.18, 0.02, Vector3(x + 0.2, y - 1.2, 0.45), Color.WHITE, 8, -1.0, Vector3(PI / 2, 0, 0))
			elif extra < 0.24:  # balcony
				g.box("stone", Vector3(2.0, 0.12, 0.8), Vector3(x, y - 0.98, 0.42), trim, 0.5)
				for b in 9:
					g.box("metal", Vector3(0.03, 0.75, 0.03), Vector3(x - 0.94 + 0.235 * b, y - 0.55, 0.78), Props.DARK)
				g.box("metal", Vector3(2.0, 0.05, 0.05), Vector3(x, y - 0.16, 0.78), Props.DARK)
			elif extra < 0.34:  # washing
				g.box("cloth", Vector3(0.45, 0.6, 0.02), Vector3(x - 0.35, y - 1.2, 0.3), [Color(0.8, 0.3, 0.3), Color(0.4, 0.5, 0.8), Color(1, 1, 1)][r.randi() % 3])
				g.box("cloth", Vector3(0.4, 0.45, 0.02), Vector3(x + 0.25, y - 1.13, 0.3), [Color(0.95, 0.85, 0.4), Color(0.5, 0.7, 0.5), Color(1, 1, 1)][r.randi() % 3])
	var door := r.randi() % bays
	var shop_sign := false
	for i in bays:
		var x := (i + 0.5) * step - along / 2
		if i == door:
			g.box(["door_wood", "door_green"][r.randi() % 2], Vector3(1.15, 2.3, 0.1), Vector3(x, 1.15, 0.05), Color.WHITE, 0.0)
			g.box("stone", Vector3(1.4, 0.16, 0.45), Vector3(x, 0.08, 0.2), trim, 0.5)
			g.box("roof", Vector3(1.6, 0.08, 0.6), Vector3(x, 2.55, 0.3), Color.WHITE, 0.6, Vector3(0.3, 0, 0))
		elif r.randf() < shops:
			g.box("shopfront", Vector3(2.4, 2.3, 0.12), Vector3(x, 1.15, 0.05), Color.WHITE, 0.0)
			var cloth: Color = [Color(0.85, 0.3, 0.24), Color(0.3, 0.55, 0.4), Color(0.9, 0.7, 0.3), Color(0.35, 0.5, 0.75)][r.randi() % 4]
			g.box("stripes", Vector3(2.6, 0.05, 1.3), Vector3(x, 2.62, 0.62), cloth.lightened(0.2), 0.9, Vector3(0.32, 0, 0))
			g.box("stripes", Vector3(2.6, 0.22, 0.03), Vector3(x, 2.33, 1.23), cloth.lightened(0.2), 0.9)
			if not shop_sign:
				g.box("sign_shop%d" % (r.randi() % 6), Vector3(2.2, 0.5, 0.1), Vector3(x, 3.12, 0.1), Color.WHITE, 0.0)
				shop_sign = true
		elif r.randf() < 0.45:
			g.box("shutter", Vector3(2.0, 2.3, 0.08), Vector3(x, 1.15, 0.04), Color.WHITE, 0.0)
		elif r.randf() < 0.6:
			g.box(shutter, Vector3(1.5, 1.5, 0.1), Vector3(x, 1.75, 0.03), Color.WHITE, 0.0)
		else:
			for p in 2:
				g.box("poster%d" % (r.randi() % 4), Vector3(0.62, 0.9, 0.02), Vector3(x - 0.4 + 0.75 * p, 1.6 + r.randf_range(-0.1, 0.1), 0.02), Color.WHITE, 0.0, Vector3(0, 0, r.randf_range(-0.06, 0.06)))
	# Drainpipe down the corner.
	var tall := 3.4 + 2.9 * (floors - 1)
	g.cylinder("metal", 0.06, tall, Vector3(along / 2 - 0.25, tall / 2, 0.08), Color(0.6, 0.55, 0.5), 6)


func _blocks() -> void:
	# Residential corners, each cut up by alleys with a yard in the middle.
	_building(-40, -40, -31, -31, 2, 0.2); _building(-28, -40, -19, -30, 3, 0.4); _building(-40, -28, -32, -19, 3, 0.3);
	_building(19, -40, 29, -33, 2, 0.4); _building(32, -40, 40, -30, 3, 0.2); _building(30, -27, 40, -19, 2, 0.4)
	_building(-40, 19, -30, 27, 2, 0.4); _building(-40, 30, -33, 40, 3, 0.2); _building(-30, 33, -19, 40, 2, 0.4)
	# Bazaar: four shop rows with a covered cross between them.
	_building(-11, 19, -2.6, 28.6, 2, 0.95); _building(2.6, 19, 11, 28.6, 3, 0.95); _building(-11, 32.2, -2.6, 40, 3, 0.8); _building(2.6, 32.2, 11, 40, 2, 0.8)
	var g := Geo.new()
	g.asset = "bazaar"
	for z in range(20, 40, 3):
		var c: Color = [Color(0.85, 0.35, 0.28), Color(0.95, 0.75, 0.35), Color(0.35, 0.6, 0.6)][z % 3]
		g.box("cloth", Vector3(5.6, 0.03, 1.9), Vector3(0, 4.0 + 0.3 * (z % 2), z), c, 1.0, Vector3(0.06, 0, 0.05 if z % 2 else -0.05))
	for z: float in [19.2, 39.8]:
		g.box("stone", Vector3(5.4, 1.1, 0.7), Vector3(0, 4.6, z), Color(1.0, 0.9, 0.75), 0.4)
		g.box("sign_shop1", Vector3(3.0, 0.7, 0.8), Vector3(0, 4.6, z), Color.WHITE, 0.0)
	for z: float in [21.5, 26.0, 35.0, 38.0]:
		for x: float in [-2.2, 2.2]:
			_goods(g, Vector3(x, 0, z), 0.0)
	_stand(g)
	_lamp(Vector3(0, 3.4, 23.5), 9.0)
	_lamp(Vector3(0, 3.4, 36), 9.0)
	# Town hall with its clock tower.
	_building(-11, -40, 11, -32.5, 3, 0.0)
	g = Geo.new()
	g.asset = "town_hall"
	g.box("stone", Vector3(5, 13, 4), Vector3(0, 6.5, 0), Color(1.0, 0.93, 0.8), 0.35)
	g.box("stone", Vector3(5.6, 0.5, 4.6), Vector3(0, 13.2, 0), Color(1.0, 0.95, 0.85), 0.5)
	g.box("roof", Vector3(5.4, 3.4, 4.4), Vector3(0, 15.1, 0), Color(0.75, 0.85, 0.8), 0.5, Vector3.ZERO, Vector2(0.05, 0.05))
	g.box("door_wood", Vector3(2.2, 3.2, 0.12), Vector3(0, 1.6, 2.02), Color.WHITE, 0.0)
	for turn in 4:
		g.xf = Transform3D(Basis(Vector3.UP, turn * PI / 2), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 11, 2.0 if turn % 2 == 0 else 2.5))
		g.cylinder("cloth", 1.35, 0.12, Vector3(0, 0, 0.02), Color(1.0, 0.97, 0.86), 14, -1.0, Vector3(PI / 2, 0, 0))
		for i in 12:
			g.box("rubber", Vector3(0.08, 0.22, 0.02), Vector3(sin(i * TAU / 12), cos(i * TAU / 12), 0) * 1.15 + Vector3(0, 0, 0.09), Color.WHITE, 1.0, Vector3(0, 0, -i * TAU / 12))
		for long: bool in [false, true]:
			var hand := Geo.new()
			hand.asset = "town_hall"
			hand.box("rubber", Vector3(0.07, 1.05, 0.02) if long else Vector3(0.11, 0.72, 0.02), Vector3(0, 0.42 if long else 0.26, 0), Color.WHITE)
			var node := hand.attach(self)
			node.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, -30.5)) * g.xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.13 if long else 0.1))
			_hands.append(node)
	g.xf = Transform3D.IDENTITY
	_stand(g, Vector3(0, 0, -30.5), 1.0)
	_collider(Vector3(5, 13, 4), Vector3(0, 6.5, -30.5))
	for x: float in [-9.0, 9.0]:
		_planter(Vector3(x, 0, -21))
		_planter(Vector3(x, 0, -28))
		_bench(Vector3(x, 0, -24.5), PI / 2 * signf(x))


func _edge() -> void:
	for turn in 4:
		var t := Transform3D(Basis(Vector3.UP, turn * PI / 2), Vector3.ZERO)
		var x := -HALF
		while x < HALF - 1:
			var w := minf(_random.randf_range(9, 12.5), HALF - x)
			if HALF - x - w < 5:
				w = HALF - x
			var a := t * Vector3(x, 0, HALF)
			var b := t * Vector3(x + w, 0, HALF + 8)
			_building(minf(a.x, b.x), minf(a.z, b.z), maxf(a.x, b.x), maxf(a.z, b.z), _random.randi_range(2, 4), 0.35)
			x += w
		# Gates where the customers come and go.
		for side: float in [-15.0, 15.0]:
			var g := Geo.new()
			g.asset = "gate"
			g.box("rubber", Vector3(3.0, 3.1, 0.1), Vector3(side, 1.55, -0.12), Color(0.5, 0.45, 0.5), 0.5)
			for s: float in [-1.0, 1.0]:
				g.box("stone", Vector3(0.5, 3.4, 0.4), Vector3(side + s * 1.7, 1.7, -0.15), Color(1.0, 0.92, 0.78), 0.6)
			g.box("stone", Vector3(4.2, 0.6, 0.5), Vector3(side, 3.5, -0.15), Color(1.0, 0.92, 0.78), 0.6)
			_stand(g, t * Vector3(0, 0, HALF), 0.0, turn * PI / 2)
	# Hazy towers further out so the town does not just stop.
	var far := Geo.new()
	far.asset = "far_towers"
	for i in 26:
		var a := TAU * i / 26.0 + _random.randf_range(-0.08, 0.08)
		var h := _random.randf_range(12, 26)
		far.box("plaster", Vector3(_random.randf_range(7, 13), h, _random.randf_range(7, 13)), Vector3(cos(a), 0, sin(a)) * _random.randf_range(72, 95) + Vector3(0, h / 2, 0), PLASTERS[i % 7].darkened(0.15), 0.2, Vector3(0, a, 0))
	far.attach(self)
	places.far_towers = AABB(Vector3(-20, 0, -90), Vector3(40, 20, 20))


# --- Places --------------------------------------------------------------

func _plaza() -> void:
	var g := Geo.new()
	g.asset = "fountain"
	for side: float in [-1.0, 1.0]:
		g.box("stone", Vector3(4.4, 0.6, 0.35), Vector3(0, 0.3, side * 2.02), Color(1.0, 0.95, 0.85), 0.5)
		g.box("stone", Vector3(0.35, 0.6, 3.7), Vector3(side * 2.02, 0.3, 0), Color(1.0, 0.95, 0.85), 0.5)
	g.box("water", Vector3(3.7, 0.04, 3.7), Vector3(0, 0.46, 0), Color.WHITE, 0.4)
	g.box("stone", Vector3(0.7, 1.4, 0.7), Vector3(0, 0.7, 0), Color(1.0, 0.95, 0.85), 0.6, Vector3.ZERO, Vector2(0.7, 0.7))
	g.box("stone", Vector3(1.5, 0.22, 1.5), Vector3(0, 1.5, 0), Color(1.0, 0.95, 0.85), 0.6, Vector3.ZERO, Vector2(1.2, 1.2))
	g.box("water", Vector3(1.55, 0.02, 1.55), Vector3(0, 1.615, 0), Color.WHITE, 0.4)
	# The town's founder: a sausage on a plinth.
	g.loft("metal", [[1.6, 0.16, 0.16], [2.1, 0.12, 0.12]], 8, Vector3.ZERO, Color(0.7, 0.6, 0.35))
	g.loft("metal", [[2.05, 0.05, 0.05], [2.15, 0.2, 0.2], [3.0, 0.22, 0.22, 0.08], [3.35, 0.16, 0.16, 0.0], [3.45, 0.04, 0.04]], 9, Vector3.ZERO, Color(0.85, 0.7, 0.35))
	_stand(g)
	_collider(Vector3(4.2, 1.2, 4.2), Vector3(0, 0.6, 0))
	for x: float in [-10.0, 10.0]:
		for z: float in [-10.0, 10.0]:
			_lamp_post(Vector3(x, 0, z))
		_bench(Vector3(x, 0, 0), PI / 2 * signf(x))
	g = Geo.new()
	g.asset = "string_lights"
	for i in 4:  # strings of bulbs from the lamps to the fountain
		var from := Vector3(10 if i % 2 else -10, 3.9, 10 if i / 2 else -10)
		for k in 12:
			var u := (k + 0.5) / 12.0
			var at := from.lerp(Vector3(0, 3.6, 0), u) - Vector3(0, sin(u * PI) * 0.7, 0)
			g.box("grain", Vector3(0.05, 0.075, 0.05), at, [Color(1.4, 1.1, 0.6), Color(1.3, 0.8, 0.45)][k % 2], 1.0, Vector3.ZERO, Vector2(0.6, 0.6))
	_stand(g, Vector3.ZERO, 0.0, 0.0, 1.1, false)


func _park() -> void:
	_floor("dirt", -40, -1.4, -19, 1.4, 0.055, 0.3, Color(1.1, 1.05, 0.95))
	_floor("dirt", -30.8, -11, -28, 11, 0.06, 0.3, Color(1.1, 1.05, 0.95))
	for at: Vector3 in [Vector3(-37.5, 0, -8.5), Vector3(-33, 0, -7), Vector3(-37, 0, 8), Vector3(-22, 0, -8), Vector3(-25.5, 0, 8.8), Vector3(-21.5, 0, 6), Vector3(-37.8, 0, -3.5), Vector3(-25, 0, -4.2)]:
		_tree(at, _random.randf_range(0.85, 1.25))
	# Bandstand.
	var g := Geo.new()
	g.asset = "bandstand"
	g.cylinder("wood", 2.6, 0.04, Vector3(0, 0.08, 0), Color.WHITE, 8, -1.0, Vector3.ZERO, Vector2(4, 1))
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		g.cylinder("wood", 0.07, 2.8, Vector3(cos(a) * 2.4, 1.5, sin(a) * 2.4), Color(1.2, 1.2, 1.15), 6)
	g.loft("roof", [[2.9, 3.0, 3.0], [3.1, 2.8, 2.8], [4.2, 0.15, 0.15]], 8, Vector3.ZERO, Color(0.7, 0.9, 0.85), Vector2(6, 2))
	_stand(g, Vector3(-34, 0, 5.2))
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		_block(-34 + cos(a) * 2.4 - 0.1, 5.2 + sin(a) * 2.4 - 0.1, -34 + cos(a) * 2.4 + 0.1, 5.2 + sin(a) * 2.4 + 0.1, 0.2)
	g = Geo.new()
	g.asset = "pond"
	g.boxy = 0.7
	g.loft("stone", [[0, 2.4, 1.9], [0.25, 2.3, 1.8]], 8, Vector3.ZERO, Color(0.9, 0.9, 0.85), Vector2(6, 0.3))
	g.loft("water", [[0.26, 2.1, 1.6], [0.27, 2.1, 1.6]], 8)
	_stand(g, Vector3(-24.2, 0, 3.8))
	_collider(Vector3(3.8, 0.5, 3.0), Vector3(-24.2, 0.25, 3.8))
	for at: Vector3 in [Vector3(-27, 0, -2.2), Vector3(-32, 0, -2.2)]:
		_bench(at, 0.0)
	_lamp_post(Vector3(-27.3, 0, 1.9))
	_lamp_post(Vector3(-31.4, 0, -10))
	_lamp_post(Vector3(-38.5, 0, 2.0))


func _petrol_station() -> void:
	_building(33, -9, 40, 9, 1, 1.0)
	var g := Geo.new()
	g.asset = "petrol_station"
	g.box("metal", Vector3(9, 0.55, 8), Vector3(0, 4.3, 0), Color(0.95, 0.35, 0.25), 0.4)
	g.box("cloth", Vector3(9.06, 0.2, 8.06), Vector3(0, 4.3, 0), Color(1, 1, 0.95), 0.4)
	for z: float in [-2.4, 2.4]:
		g.cylinder("metal", 0.14, 4.1, Vector3(0, 2.05, z), Color(0.95, 0.95, 0.9), 8)
		g.box("stone", Vector3(1.0, 0.16, 2.2), Vector3(0, 0.08, z), Color.WHITE, 0.6)
		for s: float in [-0.7, 0.7]:
			g.box("metal", Vector3(0.6, 1.45, 0.45), Vector3(0, 0.85, z + s), Color(0.95, 0.4, 0.3), 1.0)
			g.box("rubber", Vector3(0.62, 0.35, 0.35), Vector3(0, 1.25, z + s), Color(2.0, 2.6, 2.2), 1.0)
		_collider(Vector3(0.9, 1.6, 2.1), Vector3(26, 0.8, z))
	_stand(g, Vector3(26, 0, 0))
	_lamp(Vector3(26, 3.7, 0), 12.0, Color(0.85, 0.95, 1.0))
	_car_at(Vector3(23, 0, -3.5), 0.1, 1); _car_at(Vector3(29.6, 0, 3.0), 3.2, 4)
	_crates(Vector3(31.5, 0, -10.2), 3)
	_lamp_post(Vector3(19.5, 0, 10.5)); _lamp_post(Vector3(20, 0, -10))


func _yard() -> void:
	# Open-ended warehouse you can run through.
	var g := Geo.new()
	g.asset = "warehouse"
	for wall: Array in [[21, 21, 40, 21.4], [21, 30.6, 27, 31], [32, 30.6, 40, 31], [39.6, 21.4, 40, 30.6]]:
		var s := Vector3(wall[2] - wall[0], 5, wall[3] - wall[1])
		var m := Vector3((wall[0] + wall[2]) / 2, 2.5, (wall[1] + wall[3]) / 2)
		g.box("corrugated", s, m, Color(0.85, 0.95, 1.0), 0.4)
		_collider(s, m)
		footprints.append(Rect2(wall[0], wall[1], s.x, s.z))
	g.box("corrugated", Vector3(19.6, 0.2, 5.4), Vector3(30.5, 5.75, 23.5), Color(0.9, 0.75, 0.65), 0.4, Vector3(-0.28, 0, 0))
	g.box("corrugated", Vector3(19.6, 0.2, 5.4), Vector3(30.5, 5.75, 28.5), Color(0.9, 0.75, 0.65), 0.4, Vector3(0.28, 0, 0))
	for x: float in [24.0, 30.0, 36.0]:
		g.box("metal", Vector3(0.15, 0.15, 9.4), Vector3(x, 4.95, 26), Props.DARK)
	for c: Array in [[22.5, 37.5, 0.0, Color(0.8, 0.4, 0.3)], [37.2, 36.5, PI / 2, Color(0.35, 0.55, 0.7)]]:
		var at := Vector3(c[0], 1.3, c[1])
		g.box("corrugated", Vector3(6, 2.6, 2.4), at, c[3], 0.5, Vector3(0, c[2], 0))
		_collider(Vector3(6, 2.6, 2.4), at, c[2])
	_stand(g, Vector3.ZERO, 0.8)
	_crates(Vector3(24, 0, 23), 5); _crates(Vector3(37, 0, 29), 4); _crates(Vector3(34, 0, 23.2), 3); _crates(Vector3(28.5, 0, 39), 4)
	_lamp(Vector3(30, 4.4, 26), 12.0); _lamp_post(Vector3(29, 0, 32.3))


func _streets() -> void:
	for spot: Array in [[18, -24, 0.0, 0], [-18, -30, 0.05, 1], [-12.2, 24, PI, 2], [41.5, -20, 0.0, 3], [-41.4, 26, PI, 4], [12.4, 35, PI, 0], [-26, -12.3, PI / 2, 2], [30, 17.7, PI / 2, 3], [-5, -41.4, PI / 2, 1], [6, 41.6, PI / 2, 4], [34, -12.4, 1.6, 0]]:
		_car_at(Vector3(spot[0], 0, spot[1]), spot[2], spot[3])
	for at: Vector3 in [Vector3(-12.2, 0, -17.5), Vector3(12.2, 0, 17.6), Vector3(-41.2, 0, -28), Vector3(41.2, 0, 28), Vector3(-28, 0, -41.3), Vector3(28, 0, 41.3), Vector3(41.2, 0, -30), Vector3(-41.2, 0, 30), Vector3(-30, 0, 41.2), Vector3(17.8, 0, -34)]:
		_lamp_post(at)
	_lamp(Vector3(-30, 3, -29), 8.0); _lamp(Vector3(29, 3, -30), 8.0); _lamp(Vector3(-30, 3, 30), 8.0)
	_crates(Vector3(-33, 0, -29.6), 2); _crates(Vector3(30.5, 0, -37), 3); _crates(Vector3(-32, 0, 36), 3)
	# Telegraph wires zigzagging over the streets.
	for x: float in [-15.0, 15.0]:
		for i in 6:
			var g := Geo.new()
			g.asset = "flags"
			var z := -36.0 + 13.0 * i
			g.box("rubber", Vector3(9, 0.03, 0.03), Vector3(x, 5.9, z), Color(0.7, 0.7, 0.7), 1.0, Vector3(0, 0.35 if i % 2 else -0.35, 0.03))
			for k in 7:
				g.box("cloth", Vector3(0.34, 0.4, 0.01), Vector3(x - 3.3 + 1.1 * k, 5.68, z - (k - 3) * 1.1 * (0.36 if i % 2 else -0.36)), [Color(0.9, 0.35, 0.3), Color(0.95, 0.8, 0.35), Color(0.35, 0.65, 0.6), Color(1, 1, 0.95)][k % 4], 2.0, Vector3(PI, 0.35 if i % 2 else -0.35, 0), Vector2(0.05, 1.0))
			_stand(g)


## Three corner blocks open up into squares of their own.
func _corners() -> void:
	# Flea market: junk on tables under tarpaulins.
	_floor("paving", -29, -28.5, -17.5, -17.5, 0.05, 0.35, Color(1.0, 0.95, 0.88))
	var g := Geo.new()
	g.asset = "flea_market"
	for t: Array in [[-28.2, -25.0, Color(0.85, 0.35, 0.28)], [-28.2, -20.8, Color(0.35, 0.55, 0.7)], [-21.0, -28.0, Color(0.95, 0.78, 0.35)]]:
		var at := Vector3(t[0], 0, t[1])
		var side := at.x < -25.0
		_goods(g, at, 0.0 if side else PI / 2)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				g.box("wood", Vector3(0.06, 2.3, 0.06), at + Vector3(x * (0.6 if side else 1.1), 1.15, z * (1.1 if side else 0.6)), Props.WOODY)
		g.box("cloth", Vector3(1.7 if side else 2.6, 0.04, 2.6 if side else 1.7), at + Vector3(0, 2.32, 0), t[2], 1.0, Vector3(0, 0, 0.14) if side else Vector3(0.14, 0, 0))
	g.box("sign_shop3", Vector3(3.0, 0.75, 0.08), Vector3(-20.0, 3.1, -18.2), Color.WHITE, 0.0)
	for x: float in [-21.4, -18.6]:
		g.box("metal", Vector3(0.1, 3.4, 0.1), Vector3(x, 1.7, -18.2), Props.DARK)
		_collider(Vector3(0.15, 3.4, 0.15), Vector3(x, 1.7, -18.2))
	_stand(g)
	_lamp_post(Vector3(-25.6, 0, -18.4))
	# Car park: painted bays, a ticket booth and a barrier nobody lowers.
	_floor("asphalt", 17.5, -31, 28.5, -17.5, 0.05, 0.3, Color(0.85, 0.85, 0.88))
	g = Geo.new()
	g.asset = "ticket_booth"
	for i in 5:
		g.box("cloth", Vector3(0.1, 0.012, 3.6), Vector3(18.6 + 2.4 * i, 0.06, -29.6), Color(0.95, 0.92, 0.8))
	g.box("metal", Vector3(1.3, 2.3, 1.3), Vector3(27.3, 1.15, -19.6), Color(0.9, 0.75, 0.3), 0.6)
	g.box("rubber", Vector3(1.34, 0.7, 0.9), Vector3(27.3, 1.6, -19.6), Color(2.0, 2.5, 2.9))
	g.box("metal", Vector3(1.6, 0.1, 1.6), Vector3(27.3, 2.35, -19.6), Props.DARK, 0.6)
	g.box("stripes", Vector3(0.12, 0.12, 3.2), Vector3(26.3, 2.2, -18.9), Color(1.0, 0.6, 0.5), 1.0, Vector3(-1.1, 0, 0))
	_stand(g, Vector3.ZERO, 0.6)
	_collider(Vector3(1.3, 2.3, 1.3), Vector3(27.3, 1.15, -19.6))
	_car_at(Vector3(19.8, 0, -29.7), 0.04, 2); _car_at(Vector3(24.6, 0, -29.6), PI - 0.05, 4)
	_lamp_post(Vector3(18.3, 0, -25.5))
	# Building site: scaffolding, a skip, blocks on pallets.
	_floor("dirt", -28, 17.5, -17.5, 31, 0.05, 0.3, Color(1.1, 1.0, 0.85))
	g = Geo.new()
	g.asset = "building_site"
	for level in 2:
		g.box("wood", Vector3(1.3, 0.06, 7.0), Vector3(-28.9, 2.1 + 2.1 * level, 23.5), Props.WOODY, 0.6)
		g.box("metal", Vector3(0.05, 0.05, 7.0), Vector3(-28.3, 3.1 + 2.1 * level, 23.5), Props.STEEL)
	for i in 4:
		for x: float in [-29.5, -28.3]:
			g.box("metal", Vector3(0.06, 5.6, 0.06), Vector3(x, 2.8, 20.1 + 2.27 * i), Props.STEEL)
	for p: Array in [[-19.6, 29.6, "brick", 0.9], [-21.6, 29.7, "stone", 0.6], [-26.6, 30.0, "brick", 0.5]]:
		g.box("wood", Vector3(1.4, 0.14, 1.1), Vector3(p[0], 0.07, p[1]), Props.WOODY)
		g.box(p[2], Vector3(1.25, p[3], 0.95), Vector3(p[0], 0.14 + p[3] / 2, p[1]), Color.WHITE, 0.9)
		_collider(Vector3(1.4, p[3] + 0.14, 1.1), Vector3(p[0], p[3] / 2 + 0.07, p[1]))
	g.box("stripes", Vector3(3.0, 0.3, 0.05), Vector3(-26.0, 0.9, 18.3), Color(1.0, 0.65, 0.45), 1.0)
	for x: float in [-27.2, -24.8]:
		g.box("wood", Vector3(0.08, 1.0, 0.4), Vector3(x, 0.5, 18.3), Props.WOODY)
	_stand(g, Vector3.ZERO, 0.6)
	_collider(Vector3(1.4, 5, 7.2), Vector3(-28.9, 2.5, 23.5))
	_collider(Vector3(3.0, 1.0, 0.4), Vector3(-26.0, 0.5, 18.3))
	_lamp_post(Vector3(-18.4, 0, 27.0))


# --- Street furniture ----------------------------------------------------

func _lamp_post(at: Vector3) -> void:
	_stand(lamp_post_model(), at)
	_collider(Vector3(0.25, 4, 0.25), at + Vector3(0, 2, 0))
	_lamp(at + Vector3(0, 3.7, 0))
	if Geo.made("lamp_post"):
		return
	var g := Geo.new()
	g.asset = "lamp_post"
	g.box("grain", Vector3(0.2, 0.44, 0.2), Vector3(0, 3.98, 0), Color(1.3, 1.1, 0.75), 1.0, Vector3.ZERO, Vector2(1.3, 1.3))
	_stand(g, at, 0.0, 0.0, 0.8, false)


static func lamp_post_model() -> Geo:
	var g := Geo.made("lamp_post")
	if g:
		return g
	g = Geo.new()
	g.asset = "lamp_post"
	g.loft("metal", [[0, 0.16, 0.16], [0.35, 0.1, 0.1], [0.5, 0.06, 0.06], [3.7, 0.045, 0.045]], 8, Vector3.ZERO, Color(0.24, 0.3, 0.28))
	g.box("metal", Vector3(0.34, 0.06, 0.34), Vector3(0, 4.25, 0), Color(0.24, 0.3, 0.28), 1.0, Vector3.ZERO, Vector2(0.3, 0.3))
	g.box("metal", Vector3(0.26, 0.05, 0.26), Vector3(0, 3.74, 0), Color(0.24, 0.3, 0.28))
	return g


func _bench(at: Vector3, yaw: float) -> void:
	_stand(bench_model(), at, 0.0, yaw + PI)
	_collider(Vector3(1.7, 0.9, 0.6), at + Vector3(0, 0.45, 0), yaw)


static func bench_model() -> Geo:
	var g := Geo.made("bench")
	if g:
		return g
	g = Geo.new()
	g.asset = "bench"
	for i in 3:
		g.box("wood", Vector3(1.7, 0.05, 0.13), Vector3(0, 0.45, -0.16 + 0.16 * i), Color.WHITE)
		g.box("wood", Vector3(1.7, 0.12, 0.04), Vector3(0, 0.62 + 0.16 * i, 0.27), Color.WHITE)
	for x: float in [-0.7, 0.7]:
		g.box("metal", Vector3(0.06, 0.45, 0.45), Vector3(x, 0.22, 0.02), Props.DARK)
		g.box("metal", Vector3(0.06, 0.6, 0.05), Vector3(x, 0.72, 0.3), Props.DARK)
	return g


func _planter(at: Vector3) -> void:
	_stand(planter_model(), at)
	_collider(Vector3(1.3, 0.9, 1.3), at + Vector3(0, 0.45, 0))


static func planter_model() -> Geo:
	var g := Geo.made("planter")
	if g:
		return g
	g = Geo.new()
	g.asset = "planter"
	g.box("stone", Vector3(1.3, 0.6, 1.3), Vector3(0, 0.3, 0), Color(1.0, 0.95, 0.85), 0.7, Vector3.ZERO, Vector2(1.1, 1.1))
	g.box("dirt", Vector3(1.2, 0.04, 1.2), Vector3(0, 0.6, 0), Color(0.6, 0.5, 0.4))
	_leaves(g, Vector3(0, 0.55, 0), 9, 0.9)
	return g


static func _leaves(g: Geo, at: Vector3, count: int, long: float) -> void:
	for i in count:
		var old := g.xf
		g.xf = old * Transform3D(Basis(Vector3.UP, TAU * i / count + 0.3), at)
		var w := long * 0.24
		var a := Vector3(-w, 0, 0)
		var mid := Vector3(-w, long * (0.55 + 0.12 * (i % 3)), long * 0.45)
		var tip := Vector3(-w, long * (0.35 + 0.12 * (i % 3)), long * 1.05)
		var m := Vector3(2 * w, 0, 0)
		var c := Color(1.0, 1.1, 0.9).darkened(0.12 * (i % 3))
		for flip: bool in [false, true]:
			if flip:
				g.quad("leaf", a + m, a, mid, mid + m, c, Vector2(1, 0.5)); g.quad("leaf", mid + m, mid, tip, tip + m, c, Vector2(1, 0.5))
			else:
				g.quad("leaf", a, a + m, mid + m, mid, c, Vector2(1, 0.5)); g.quad("leaf", mid, mid + m, tip + m, tip, c, Vector2(1, 0.5))
		g.xf = old


func _tree(at: Vector3, s: float) -> void:
	_stand(tree_model(s), at, 0.0, at.x * 3.0)
	_collider(Vector3(0.45, 4, 0.45), at + Vector3(0, 2, 0))


static func tree_model(s: float) -> Geo:
	var made := Geo.made("tree")
	var g := Geo.new()
	g.asset = "tree"
	if made:
		g.xf = Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO)
		g.add_mesh("model_tree", load("res://assets/models/tree.res"))
		return g
	g.xf = Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO)
	g.loft("wood", [[0, 0.24, 0.24], [0.4, 0.17, 0.17], [2.2, 0.14, 0.14, 0.12], [4.0, 0.1, 0.1, 0.4]], 7, Vector3.ZERO, Color(0.75, 0.68, 0.6), Vector2(2, 3))
	_leaves(g, Vector3(0, 3.95, 0.4), 11, 2.1)
	_leaves(g, Vector3(0, 4.1, 0.4), 6, 1.3)
	return g


func _car_at(at: Vector3, yaw: float, color: int) -> void:
	_stand(Props.model("car:%d" % color), at, 0.0, yaw)
	_collider(Vector3(1.75, 1.35, 4.2), at + Vector3(0, 0.68, 0), yaw)


func _crates(at: Vector3, count: int) -> void:
	var g := Geo.new()
	g.asset = "street_crates"
	for i in count:
		var s := _random.randf_range(0.8, 1.15)
		var p := Vector3((i % 2) * 1.25, s / 2, (i / 2) * 1.2)
		g.box("crate", Vector3(s, s, s), p, Color(1, 0.95, 0.88).darkened(_random.randf() * 0.2), 0.0, Vector3(0, _random.randf_range(-0.2, 0.2), 0))
		if i == 0 and count > 2:
			g.box("crate", Vector3(0.7, 0.7, 0.7), p + Vector3(0.05, s / 2 + 0.35, 0), Color(1, 0.9, 0.8), 0.0, Vector3(0, 0.5, 0))
		_collider(Vector3(s, s * (1.6 if i == 0 and count > 2 else 1.0), s), at + p)
	_stand(g, at, 0.5)


## A trestle of fruit outside a shop.
func _goods(g: Geo, at: Vector3, yaw: float) -> void:
	var old := g.xf
	var was := g.asset
	g.asset = "fruit_stand"
	places.fruit_stand = AABB(at - Vector3(1, 0, 1), Vector3(2, 1.2, 2))
	g.xf = Transform3D(Basis(Vector3.UP, yaw), at)
	g.box("wood", Vector3(0.7, 0.7, 1.7), Vector3(0, 0.35, 0), Color(0.8, 0.8, 0.8))
	var fruit := Geo.new()
	fruit.asset = "fruit_stand"
	fruit.xf = g.xf
	for i in 3:
		g.box("crate", Vector3(0.66, 0.16, 0.52), Vector3(0, 0.77, -0.56 + 0.56 * i), Color.WHITE, 0.0)
		var sort: String = ["tomato", "orange", "apple", "bananas", "melon", "corn"][_random.randi() % 6]
		var z := -0.56 + 0.56 * i
		match sort:
			"melon":
				for k in 4:
					Food.add(fruit, sort, Vector3(-0.15 + 0.3 * (k % 2), 0.9, z - 0.11 + 0.22 * (k / 2)), Vector3(0, 1.4 + 0.3 * k, 0))
			"bananas":
				for k in 4:
					Food.add(fruit, sort, Vector3(-0.15 + 0.3 * (k % 2), 0.88, z - 0.11 + 0.21 * (k / 2)), Vector3(0.1, 0.4 * k - 0.6, 0), 1.2)
			"corn":
				for k in 6:
					Food.add(fruit, sort, Vector3(-0.02 + 0.04 * (k % 2), 0.88 + 0.03 * (k % 2), z - 0.2 + 0.08 * k), Vector3(0, PI / 2 + PI * (k % 2) + 0.1 * sin(k * 3.0), 0), 1.3)
			_:
				for k in 9:
					Food.add(fruit, sort, Vector3(-0.2 + 0.2 * (k % 3), 0.88 + 0.02 * (k % 2), z - 0.16 + 0.16 * (k / 3)), Vector3(0.3 * sin(k * 2.0), k, 0.3 * cos(k * 3.0)), 1.35)
	_trifle(fruit)
	g.xf = old
	g.asset = was
	_collider(Vector3(0.7, 0.9, 1.7), at + Vector3(0, 0.45, 0), yaw)


func _dumpster(at: Vector3) -> void:
	_stand(dumpster_model(), at)
	if not Geo.made("trash_bin"):
		_trifle(rubbish_model(), at)
	_collider(Vector3(1.7, 1.3, 1.05), at + Vector3(0, 0.65, 0))


static func dumpster_model() -> Geo:
	var g := Geo.made("trash_bin")
	if g:
		return g
	g = Geo.new()
	g.asset = "trash_bin"
	var c := Color(0.42, 0.62, 0.42)
	var edge := c.darkened(0.3)
	# An open steel box with somewhere to look: walls, rim, pockets for the lorry's forks, wheels and a lid hanging back.
	g.box("corrugated", Vector3(1.7, 0.96, 1.05), Vector3(0, 0.62, 0), c, 0.8, Vector3(PI, 0, 0), Vector2(0.92, 0.85))
	for z: float in [-0.52, 0.52]:
		g.box("metal", Vector3(1.8, 0.09, 0.08), Vector3(0, 1.12, z), edge)
		g.box("metal", Vector3(1.6, 0.06, 0.05), Vector3(0, 0.19, z * 0.87), edge)
	for x: float in [-0.86, 0.86]:
		g.box("metal", Vector3(0.08, 0.09, 1.0), Vector3(x, 1.12, 0), edge)
		g.box("metal", Vector3(0.1, 0.17, 0.62), Vector3(x * 1.02, 0.78, 0), edge)
		g.box("rubber", Vector3(0.102, 0.09, 0.625), Vector3(x * 1.02, 0.78, 0), Color(0.3, 0.3, 0.3))
		for z: float in [-0.34, 0.34]:
			g.cylinder("rubber", 0.075, 0.05, Vector3(x * 0.8, 0.075, z), Color.WHITE, 8, -1.0, Vector3(0, 0, PI / 2))
	for x: float in [-0.43, 0.43]:
		var lid := g.place(Vector3(x, 1.14, -0.54), Vector3(-0.28, 0, 0))
		g.box("corrugated", Vector3(0.83, 0.84, 0.04), Vector3(0, 0.42, 0), c.darkened(0.2), 0.8)
		g.box("metal", Vector3(0.83, 0.05, 0.07), Vector3(0, 0.83, 0.01), edge)
		g.box("metal", Vector3(0.24, 0.03, 0.05), Vector3(0, 0.7, 0.04), edge)
		g.xf = lid
	for s: float in [-1.0, 1.0]:
		g.box("sign_scraps", Vector3(1.0, 0.28, 0.02), Vector3(0, 0.66, s * 0.525), Color.WHITE, 0.0)
	# What everybody comes for. The heap is highest in the middle and spills over the front.
	g.boxy = 1.0
	g.crease = 1.0
	g.loft("trash", [[1.08, 0.81, 0.48], [1.14, 0.7, 0.4], [1.22, 0.38, 0.22], [1.25, 0.1, 0.06]], 8, Vector3.ZERO, Color.WHITE, Vector2(4, 0.7))
	g.boxy = 0.0
	g.crease = 0.6
	for i in 5:
		g.sack([Vector3(0.3, 0.26, 0.26), Vector3(0.27, 0.24, 0.24), Vector3(0.27, 0.22, 0.24), Vector3(0.24, 0.2, 0.22), Vector3(0.2, 0.18, 0.18)][i], [Vector3(-1.15, 0.26, 0.2), Vector3(1.18, 0.24, -0.1), Vector3(-0.5, 1.36, -0.16), Vector3(0.52, 1.33, -0.2), Vector3(-1.05, 0.2, -0.32)][i], [Color(0.75, 0.75, 0.82), Color(0.75, 0.75, 0.82), Color(0.75, 0.75, 0.82), Color(0.6, 0.95, 0.65), Color(0.6, 0.95, 0.65)][i], i * 1.3)
	return g


## What there is to find in one, and what fell out.
static func rubbish_model() -> Geo:
	var g := Geo.new()
	g.asset = "trash_bin"
	for it: Array in [["bones", -0.2, 1.3, 0.2, 0.4, 0.7, 1.3, 1.5], ["pizza", 0.32, 1.24, 0.24, 0.35, 0.3, -0.1, 1.5], ["peel", 0.06, 1.27, 0.3, 0.5, 0.2, 0.0, 1.4], ["tin", -0.42, 1.22, 0.3, 0.8, 0.5, 0.6, 1.4], ["bottle", 0.62, 1.22, 0.14, 0.9, 0.6, 0.3, 1.4], ["drumstick", 0.1, 1.31, 0.08, -0.4, 1.9, 0.0, 1.5], ["burger", -0.02, 1.33, -0.14, 0.5, 0.3, 0.3, 1.5],
		["carton", -0.68, 1.2, 0.14, 0.5, 0.4, 1.1, 1.5], ["rat", 0.42, 1.21, 0.4, 0.35, -2.2, 0.1, 1.4], ["bread", -0.24, 1.23, 0.36, -0.9, 0.2, 0.3, 1.4], ["egg", 0.66, 1.2, 0.34, 0.2, 0.9, 0.0, 1.5], ["core", 0.22, 1.25, 0.36, 0.9, 0.0, 0.8, 1.4],
		["peel", -0.55, 0.0, 0.68, 0.0, 0.8, 0.0, 1.4], ["bottle", 0.45, 0.045, 0.72, PI / 2, 0.0, 0.9, 1.4], ["tin", 0.9, 0.055, 0.5, PI / 2, 0.0, 0.4, 1.4]]:
		Food.add(g, it[0], Vector3(it[1], it[2], it[3]), Vector3(it[4], it[5], it[6]), it[7])
	return g
