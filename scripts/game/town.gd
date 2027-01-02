class_name Town
extends Node3D
## One long block in New York, 92 m from corner to corner: a two-way street with cars parked along both sides, wide
## pavements, shops and brownstones, alleys, and the subway. North is -Z. Also owns the walking grid that bots and
## customers use, the rubbish worth digging through, and the time of day.

const HALF_X := 56.0
const HALF_Z := 27.0
const CELL := 0.5
const KERB := 6.2  # where the road ends and the pavement starts
const FRONT := 12.5  # where the pavement ends and the houses start
const CORNER := 46.0  # where the houses end
const END := 15.6  # how far you can walk round the corner
const SQUARE := 24.0  # how much town is drawn in one go
const TRIFLES_SEEN := 26.0  # metres
const ROAD_COST := 4.0  # people would rather walk this much further than cross where they should not

## Where there can be food in the rubbish, and how many times it can be dug through when full. Which ones have something
## in them is up to the host. `yaw`: the front faces +Z at 0.
const BINS: Array[Dictionary] = [
	{"kind": "dumpster", "at": Vector3(-25.25, 0, -18.5), "yaw": PI / 2}, {"kind": "dumpster", "at": Vector3(-6, 0, -26.2), "yaw": 0.0},
	{"kind": "dumpster", "at": Vector3(16.25, 0, -19.5), "yaw": -PI / 2}, {"kind": "dumpster", "at": Vector3(17, 0, 26.2), "yaw": PI}, {"kind": "dumpster", "at": Vector3(-1.6, 0, 26.2), "yaw": PI},
	{"kind": "bags", "at": Vector3(-34, 0, -7.1), "yaw": 0.0}, {"kind": "bags", "at": Vector3(14.6, 0, -7.1), "yaw": 0.0}, {"kind": "bags", "at": Vector3(30, 0, -7.1), "yaw": 0.0},
	{"kind": "bags", "at": Vector3(-24, 0, 7.1), "yaw": PI}, {"kind": "bags", "at": Vector3(4.2, 0, 7.1), "yaw": PI}, {"kind": "bags", "at": Vector3(33, 0, 7.1), "yaw": PI},
	{"kind": "basket", "at": Vector3(-44.6, 0, -7.4), "yaw": 0.0}, {"kind": "basket", "at": Vector3(44.6, 0, -7.4), "yaw": 0.0}, {"kind": "basket", "at": Vector3(-44.6, 0, 7.4), "yaw": PI},
	{"kind": "basket", "at": Vector3(44.6, 0, 7.4), "yaw": PI}, {"kind": "basket", "at": Vector3(-3.4, 0, -7.2), "yaw": 0.0}, {"kind": "basket", "at": Vector3(-3.4, 0, 7.2), "yaw": PI},
	{"kind": "boxes", "at": Vector3(-8, 0, -11.85), "yaw": 0.0}, {"kind": "boxes", "at": Vector3(23, 0, -11.85), "yaw": 0.0}, {"kind": "boxes", "at": Vector3(-28, 0, 11.85), "yaw": PI}, {"kind": "boxes", "at": Vector3(39, 0, 11.85), "yaw": PI}]
const FULL := {"dumpster": 3, "bags": 2, "basket": 1, "boxes": 1}
const SOFT: Array[String] = ["bags", "boxes"]  # nothing is left standing of these when they are empty, so you can walk over them
const BIN_SIZE := {"dumpster": Vector3(1.7, 1.3, 1.05), "bags": Vector3(1.9, 0.7, 0.9), "basket": Vector3(0.62, 0.95, 0.62), "boxes": Vector3(1.5, 0.8, 0.7)}
## The districts. Each one has its own appetite, see Rules. West to east, the north side first.
const HOTSPOTS: Array[Dictionary] = [
	{"id": "laundromat", "at": Vector3(-30, 0, -9.4)}, {"id": "subway", "at": Vector3(0, 0, -9.4)}, {"id": "theater", "at": Vector3(30, 0, -9.4)},
	{"id": "pizza", "at": Vector3(-30, 0, 9.4)}, {"id": "deli", "at": Vector3(0, 0, 9.4)}, {"id": "pawn", "at": Vector3(30, 0, 9.4)}]
const STARTS: Array[Vector3] = [Vector3(-36, 0, 10.0), Vector3(36.5, 0, -10.0), Vector3(-17, 0, -10.0), Vector3(14.5, 0, 10.0)]
## The top step of each way down to the trains, and which way the stairs go down.
const SUBWAYS: Array[Vector3] = [Vector3(8.2, 0, -7.9), Vector3(-12.2, 0, 7.9)]
const SUBWAY_DOWN: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0)]
const STAIRS := 3.6
## Round the corners, through the builders' fence.
const EXITS: Array[Vector3] = [Vector3(-47.6, 0, -14.9), Vector3(47.6, 0, -14.9), Vector3(-47.6, 0, 14.9), Vector3(47.6, 0, 14.9)]
## Out of the way, where nobody looks unless they are looking.
const HIDEOUTS: Array[Vector3] = [Vector3(-25.4, 0, -15.2), Vector3(-25.3, 0, -26.2), Vector3(-15.5, 0, -26.3), Vector3(5.5, 0, -26.3), Vector3(13.6, 0, -23.2), Vector3(16.3, 0, -25.6),
	Vector3(-2.4, 0, 21.8), Vector3(8, 0, 26.2), Vector3(20.3, 0, 22), Vector3(12.6, 0, -7.0), Vector3(-16.6, 0, 7.0), Vector3(-54.6, 0, 11.5), Vector3(54.6, 0, -11.5), Vector3(-54.6, 0, -12.5), Vector3(54.6, 0, 12.5)]
## Cars left along the kerb: where, and what: 0-4 are cars, 5 a taxi, 6 a van. The rest of the kerb is free to cross.
const PARKED := [[[-40.5, 1], [-34.9, 6], [-28.5, 2], [-19.6, 5], [-14.0, 0], [-8.4, 3], [8.6, 4], [18.4, 6], [24.0, 2], [35.2, 1]],
	[[-39.4, 0], [-31.0, 4], [-20.0, 6], [-14.4, 1], [9.0, 2], [14.6, 0], [23.4, 3], [29.0, 6], [38.6, 4]]]  # north side, south side
const BRICKS: Array[Color] = [Color(1.0, 0.86, 0.8), Color(0.86, 0.66, 0.6), Color(1.0, 0.97, 0.9), Color(0.75, 0.62, 0.58), Color(1.05, 0.8, 0.66)]
const BROWN := Color(0.62, 0.44, 0.36)
const IRON := Color(0.2, 0.22, 0.21)
const SIGN_DELI := 0
const SIGN_PIZZA := 1
const SIGN_LAUNDRY := 2
const SIGN_PAWN := 3
const SIGN_BODEGA := 4
const SIGN_THEATER := 5

static var _lane: Curve3D

var grid := AStarGrid2D.new()
var crowd := AStarGrid2D.new()  # the same, less whatever is parked on it: this is what people on foot go by
var layout := 0  # goes up when something is parked or taken away
var _parked := {}  # what is parked -> the squares it takes up...
var _parked_at := {}  # ...and how it stands there
var footprints: Array[Rect2] = []  # for the map
var sun: DirectionalLight3D
var env: Environment
var sky: ShaderMaterial
var places := {}  # kind of thing -> where one stands, for the skin editor
var _warm := 5  # frames of night at the start, or the game stops to prepare it at the first dusk
var _streetscape := {}  # map square -> Geo
var _trifles := {}  # by where they are, see `_trifle`
var _lamps: Array[OmniLight3D] = []
var _random := RandomNumberGenerator.new()
var _heaps: Array[MeshInstance3D] = []  # what each bin looks like now...
var _scraps: Array[MeshInstance3D] = []  # ...and the small things in it
var _shown: Array[int] = []
var _bulk := {}  # the ones that come and go -> [what you bump into, which squares they take up]


func _ready() -> void:
	_random.seed = 7
	for map: AStarGrid2D in [grid, crowd]:
		map.region = Rect2i(0, 0, int(HALF_X * 2 / CELL), int(HALF_Z * 2 / CELL))
		map.cell_size = Vector2(CELL, CELL)
		map.offset = Vector2(-HALF_X + CELL / 2, -HALF_Z + CELL / 2)
		map.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		map.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		map.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		map.update()
	_sky()
	_ground()
	_houses()
	_alleys()
	_avenues()
	_subway(0)
	_subway(1)
	_street()
	for bin in BINS:
		_bin(bin)
	_close_off()
	_soft_bins()
	for y in grid.region.size.y:
		for x in grid.region.size.x:
			crowd.set_point_solid(Vector2i(x, y), grid.is_point_solid(Vector2i(x, y)))
			crowd.set_point_weight_scale(Vector2i(x, y), grid.get_point_weight_scale(Vector2i(x, y)))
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
func _trifle(g: Geo, at := Vector3.ZERO, yaw := 0.0) -> void:
	var mid := at + g.bounds().get_center()
	var spot := Vector2i(roundi(mid.x / 6.0), roundi(mid.z / 6.0))
	if not _trifles.has(spot):
		_trifles[spot] = Geo.new()
	(_trifles[spot] as Geo).merge(g, Transform3D(Basis(Vector3.UP, yaw), at))


static func district(at: Vector3) -> int:
	var best := 0
	for i in HOTSPOTS.size():
		if at.distance_squared_to(HOTSPOTS[i].at) < at.distance_squared_to(HOTSPOTS[best].at):
			best = i
	return best


static func place_name(i: int) -> String:
	return Text.of("places." + HOTSPOTS[i].id)


## Which way a cart faces here: towards the road, with its owner against the houses.
static func facing(at: Vector3) -> float:
	return PI if at.z < 0.0 else 0.0


## Where a car is that has driven this far. Lane 0 goes east on the south side, lane 1 west on the north side. Both come
## round the corner at one end and leave round the corner at the other.
static func on_lane(lane: int, metres: float) -> Transform3D:
	var c := lane_curve()
	var at := c.sample_baked(metres)
	var ahead := c.sample_baked(minf(metres + 0.6, c.get_baked_length())) - c.sample_baked(minf(metres, c.get_baked_length() - 0.6))
	if lane == 1:
		at = -at
		ahead = -ahead
	return Transform3D(Basis(Vector3.UP, atan2(-ahead.x, -ahead.z)), at)


static func lane_curve() -> Curve3D:
	if _lane == null:
		_lane = Curve3D.new()
		_lane.add_point(Vector3(-52, 0, 60))
		for side: float in [-1.0, 1.0]:
			for i in 7:
				var a := PI / 2 * (i / 6.0 if side < 0.0 else 1.0 - i / 6.0)
				_lane.add_point(Vector3(side * (47.9 + 4.1 * cos(a)), 0, 6.0 - 4.1 * sin(a)))
		_lane.add_point(Vector3(52, 0, 60))
	return _lane


# --- Walking -------------------------------------------------------------

func _cell(at: Vector3) -> Vector2i:
	return Vector2i(clampi(int((at.x + HALF_X) / CELL), 0, grid.region.size.x - 1), clampi(int((at.z + HALF_Z) / CELL), 0, grid.region.size.y - 1))


func _center(cell: Vector2i) -> Vector3:
	var p := grid.get_point_position(cell)
	return Vector3(p.x, 0, p.y)


## With `on_foot`, parked carts and the truck are in the way as well.
func is_free(at: Vector3, on_foot := false) -> bool:
	return absf(at.x) < HALF_X - 0.6 and absf(at.z) < HALF_Z - 0.6 and not (crowd if on_foot else grid).is_point_solid(_cell(at))


## Something this big is parked here now, so people walk round it.
func park(what: Object, at: Vector3, yaw: float, half: Vector2) -> void:
	var stands := [at, yaw]
	if _parked_at.get(what) == stands:  # it has not moved
		return
	_parked_at[what] = stands
	var taken: Array[Vector2i] = []
	var middle := _cell(at)
	var far := ceili(half.length() / CELL) + 1
	for x in range(-far, far + 1):
		for y in range(-far, far + 1):
			var c := middle + Vector2i(x, y)
			if not grid.is_in_boundsv(c):  # half round the corner, off the edge of the map
				continue
			var d := (_center(c) - at).rotated(Vector3.UP, -yaw)
			if absf(d.x) < half.x and absf(d.z) < half.y:
				taken.append(c)
	if _parked.get(what) == taken:
		return
	unpark(what)
	_parked_at[what] = stands
	_parked[what] = taken
	layout += 1
	for c in taken:
		crowd.set_point_solid(c, true)


func unpark(what: Object) -> void:
	if not _parked.has(what):
		return
	var left: Array = _parked[what]
	_parked.erase(what)
	_parked_at.erase(what)
	layout += 1
	for c: Vector2i in left:
		crowd.set_point_solid(c, grid.is_point_solid(c) or _parked.values().any(func(t: Array) -> bool: return c in t))


## The same place, but not beyond the edge of the map.
static func inside(at: Vector3, margin := 0.7) -> Vector3:
	return Vector3(clampf(at.x, margin - HALF_X, HALF_X - margin), 0, clampf(at.z, margin - HALF_Z, HALF_Z - margin))


## Anywhere that can be reached.
func somewhere() -> Vector3:
	return nearest_free(Vector3(randf_range(-HALF_X, HALF_X), 0, randf_range(-HALF_Z, HALF_Z)))


static func on_road(at: Vector3) -> bool:
	return absf(at.z) < KERB and absf(at.x) < CORNER + 3.0 or absf(at.x) > CORNER + 3.0


func nearest_free(at: Vector3, on_foot := false) -> Vector3:
	var map := crowd if on_foot else grid
	var c := _cell(at)
	if not map.is_point_solid(c):
		return inside(at)
	for r in range(1, 24):
		var best := Vector3.INF
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var p := c + Vector2i(x, y)
				if map.is_in_boundsv(p) and not map.is_point_solid(p) and _center(p).distance_squared_to(at) < best.distance_squared_to(at):
					best = _center(p)
		if best != Vector3.INF:
			return best
	return Vector3.ZERO


func line_clear(a: Vector3, b: Vector3, on_foot := false) -> bool:
	var map := crowd if on_foot else grid
	var steps := int(a.distance_to(b) / 0.25) + 1
	for i in steps + 1:
		if map.is_point_solid(_cell(a.lerp(b, float(i) / steps))):
			return false
	return true


## Nothing in between, and it does not lead across the road where there is no crossing, unless you are on the road already.
func stroll_clear(a: Vector3, b: Vector3, map := grid) -> bool:
	var steps := int(a.distance_to(b) / 0.25) + 1
	var jaywalking := grid.get_point_weight_scale(_cell(a)) > 1.0
	for i in steps + 1:
		var cell := _cell(a.lerp(b, float(i) / steps))
		if map.is_point_solid(cell) or not jaywalking and grid.get_point_weight_scale(cell) > 1.0:
			return false
	return true


var searches := 0  # how many more customers may look for a way in this tick


func path(from: Vector3, to: Vector3, on_foot := false) -> PackedVector3Array:
	var map := crowd if on_foot else grid
	var start := nearest_free(from, on_foot)
	var goal := nearest_free(to, on_foot)
	var cells := map.get_id_path(_cell(start), _cell(goal), true)
	if on_foot and (cells.is_empty() or cells[-1] != _cell(goal)):  # walled in by carts: squeeze past
		return path(from, to)
	var out := PackedVector3Array()
	if cells.is_empty():
		return out
	# Cut the corners the grid put in: keep only the points where the straight line is blocked.
	var points: Array[Vector3] = []
	for k in cells.size():  # the corners are enough, with one now and then on a long straight
		if k == 0 or k == cells.size() - 1 or k % 12 == 0 or cells[k] - cells[k - 1] != cells[k + 1] - cells[k]:
			points.append(_center(cells[k]))
	points[-1] = goal
	var here := start
	var i := 0
	while i < points.size():
		var far := i
		var step := 16
		while step > 0:
			while far + step < points.size() and stroll_clear(here, points[far + step], map):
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


## Whatever cannot be walked to from the middle of the street does not count as free.
func _close_off() -> void:
	var size := grid.region.size
	var seen := PackedByteArray()
	seen.resize(size.x * size.y)
	var todo: Array[Vector2i] = [_cell(Vector3(0, 0, 9))]
	seen[todo[0].y * size.x + todo[0].x] = 1
	while todo:
		var c: Vector2i = todo.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + way
			if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y or seen[n.y * size.x + n.x] or grid.is_point_solid(n):
				continue
			seen[n.y * size.x + n.x] = 1
			todo.append(n)
	for y in size.y:
		for x in size.x:
			if not seen[y * size.x + x]:
				grid.set_point_solid(Vector2i(x, y), true)


func _collider(size: Vector3, at: Vector3, yaw := 0.0, walk := true) -> CollisionShape3D:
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
	return shape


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


## OpenGL adds the sun to the shade after gamma, which makes it much brighter. On a Mac (Metal) this makes up for it, so that
## the town looks the same everywhere.
static var OPENGL := RenderingServer.get_current_rendering_method() == "gl_compatibility"


static func darkness(hour: float) -> float:
	return clampf(maxf(smoothstep(18.0, 20.0, hour), 1.0 - smoothstep(5.0, 6.5, hour)), 0.0, 1.0)


func set_hour(hour: float) -> void:
	_warm = maxi(_warm - 1, 0)
	if _warm > 0:
		hour = 0.0
	var night := darkness(hour)
	var golden := clampf(1.0 - absf(hour - 18.0) / 2.2, 0.0, 1.0) + clampf(1.0 - absf(hour - 6.3) / 1.6, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("night", night)
	var arc := (hour - 6.0) / 12.5 * PI if night < 0.99 else 1.1
	sun.rotation = Vector3(-clampf(sin(arc), 0.28, 0.92) * 1.15, lerpf(1.5, -1.0, clampf((hour - 6.0) / 12.5, 0.0, 1.0)) if night < 0.99 else 0.6, 0)
	sun.light_color = Color(1.0, 0.93, 0.78).lerp(Color(1.0, 0.6, 0.32), minf(golden, 1.0)).lerp(Color(0.5, 0.62, 1.0), night)
	sun.light_energy = lerpf(1.18, 0.3, night) * (1.0 if OPENGL else 2.2)
	env.ambient_light_color = Color(0.64, 0.69, 0.8).lerp(Color(0.68, 0.52, 0.5), minf(golden, 1.0) * 0.6).lerp(Color(0.34, 0.38, 0.58), night)
	env.ambient_light_energy = lerpf(0.76, 0.6, night) * (1.0 if OPENGL else 0.85)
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
	_collider(Vector3(HALF_X * 2 + 60, 1, HALF_Z * 2 + 80), Vector3(0, -0.5, 0), 0.0, false)
	_floor("asphalt", -62, -KERB, 62, KERB, 0.0, 0.25)
	for s: float in [-1.0, 1.0]:
		var hole := SUBWAYS[0 if s < 0.0 else 1]
		var deep := hole + SUBWAY_DOWN[0 if s < 0.0 else 1] * STAIRS
		var z := absf(hole.z)
		for strip: Array in [[-49.0, KERB, 49.0, z - 0.75], [-49.0, z - 0.75, minf(hole.x, deep.x), z + 0.75], [maxf(hole.x, deep.x), z - 0.75, 49.0, z + 0.75], [-49.0, z + 0.75, 49.0, FRONT]]:
			_floor("sidewalk", strip[0], minf(s * strip[1], s * strip[3]), strip[2], maxf(s * strip[1], s * strip[3]), 0.03, 0.4)
		for e: float in [-1.0, 1.0]:  # the avenues at both ends
			_floor("asphalt", minf(e * 49, e * 57), minf(s * KERB, s * 62), maxf(e * 49, e * 57), maxf(s * KERB, s * 62), 0.0, 0.25)
			_floor("sidewalk", minf(e * CORNER, e * 49), minf(s * FRONT, s * 62), maxf(e * CORNER, e * 49), maxf(s * FRONT, s * 62), 0.03, 0.4)
			_floor("sidewalk", minf(e * 56, e * 60), minf(0, s * 62), maxf(e * 56, e * 60), maxf(0, s * 62), 0.03, 0.4)
		var kerb := Geo.new()
		kerb.asset = "ground"
		for x in range(-49, 49, 7):
			kerb.box("stone", Vector3(6.98, 0.12, 0.2), Vector3(x + 3.5, 0.0, s * KERB), Color(0.9, 0.9, 0.92), 0.4)
		_stand(kerb, Vector3.ZERO, 0.0, 0.0, 0.0, false)
	# Behind the houses.
	_floor("asphalt", -26, -27, 17, -22.5, 0.01, 0.3, Color(0.72, 0.7, 0.68))
	_floor("asphalt", -26, -22.5, -22, -FRONT, 0.01, 0.3, Color(0.72, 0.7, 0.68))
	_floor("asphalt", 13, -22.5, 17, -FRONT, 0.01, 0.3, Color(0.72, 0.7, 0.68))
	_floor("asphalt", 6, FRONT, 10, 21.5, 0.01, 0.3, Color(0.72, 0.7, 0.68))
	_floor("paving", -3, 21.5, 21, 27, 0.01, 0.35, Color(0.8, 0.78, 0.74))
	# Paint on the road.
	var g := Geo.new()
	g.asset = "road_lines"
	var white := Color(0.84, 0.83, 0.78)
	for x in range(-42, 42, 4):
		if absi(x + 2) < 4:
			continue
		for z: float in [-0.13, 0.13]:
			g.box("cloth", Vector3(4.0, 0.012, 0.1), Vector3(x + 2, 0.008, z), Color(0.86, 0.66, 0.2))
		for z: float in [-4.1, 4.1]:
			g.box("cloth", Vector3(3.0, 0.012, 0.09), Vector3(x + 2, 0.008, z), white)
	for x: float in [-45.2, 0.0, 45.2]:
		for i in 13:
			g.box("cloth", Vector3(3.0, 0.012, 0.46), Vector3(x, 0.008, -5.7 + 0.95 * i), white)
	for s: float in [-1.0, 1.0]:  # where the cars wait
		for x: float in [-2.6 * s, 42.8 * s]:
			g.box("cloth", Vector3(0.35, 0.012, 3.8), Vector3(x, 0.008, s * 2.1), white)
		for x: float in [-26.0, -6.5, 12.0, 31.0]:
			g.cylinder("metal", 0.42, 0.02, Vector3(x * s, 0.008, s * 2.2), Color(0.42, 0.4, 0.38), 12, -1.0, Vector3.ZERO, Vector2(6, 1))
	_stand(g, Vector3.ZERO, 0.0, 0.0, 0.0, false)
	grid.fill_weight_scale_region(Rect2i(_cell(Vector3(-HALF_X, 0, -KERB + 0.3)), Vector2i(grid.region.size.x, int((KERB - 0.3) * 2 / CELL))), ROAD_COST)
	for e: float in [-1.0, 1.0]:
		grid.fill_weight_scale_region(Rect2i(_cell(Vector3(minf(e * 49, e * 56), 0, -HALF_Z)), Vector2i(14, grid.region.size.y)), ROAD_COST)
	for x: float in [-45.2, 0.0, 45.2]:
		grid.fill_weight_scale_region(Rect2i(_cell(Vector3(x - 1.5, 0, -KERB)), Vector2i(6, int(KERB * 2 / CELL) + 1)), 1.0)


# --- Buildings -----------------------------------------------------------

## The west to east order is that of the street. `shops`: the sign over each shop; without any it is just a house.
func _houses() -> void:
	_house(-46, -35, -1, 14.5, 5, "tenement", [SIGN_LAUNDRY])
	_house(-35, -26, -1, 14.5, 4, "brownstone")
	_house(-22, -11, -1, 10, 5, "tenement", [SIGN_BODEGA, SIGN_PAWN])
	_house(-11, 2, -1, 10, 6, "loft", [SIGN_DELI, SIGN_LAUNDRY])
	_house(2, 13, -1, 10, 4, "tenement", [SIGN_PIZZA])
	_house(17, 28, -1, 14.5, 5, "loft", [SIGN_BODEGA])
	_house(28, 38, -1, 14.5, 3, "theater", [SIGN_THEATER])
	_house(38, 46, -1, 14.5, 5, "tenement", [SIGN_DELI])
	_house(-46, -36, 1, 14.5, 4, "tenement", [SIGN_PIZZA])
	_house(-36, -25, 1, 14.5, 6, "loft", [SIGN_BODEGA, SIGN_PIZZA])
	_house(-25, -14, 1, 14.5, 4, "brownstone")
	_house(-14, -3, 1, 14.5, 5, "tenement", [SIGN_LAUNDRY])
	_house(-3, 6, 1, 9, 4, "tenement", [SIGN_DELI])
	_house(10, 21, 1, 9, 6, "tenement", [SIGN_BODEGA, SIGN_DELI])
	_house(21, 33, 1, 14.5, 4, "brownstone")
	_house(33, 46, 1, 14.5, 5, "loft", [SIGN_PAWN, SIGN_PAWN])


func _house(x0: float, x1: float, side: int, deep: float, floors: int, style: String, shops: Array = []) -> void:
	var r := _random
	var wide := x1 - x0
	var tall := 3.8 + 3.1 * (floors - 1)
	var wall: String = {"tenement": "brick", "brownstone": "stone", "loft": "brick", "theater": "plaster"}[style]
	var tint: Color = {"brownstone": BROWN, "theater": Color(0.62, 0.32, 0.3), "loft": Color(1.05, 1.0, 0.92)}.get(style, BRICKS[r.randi() % BRICKS.size()])
	var trim: Color = {"brownstone": BROWN.lightened(0.1), "loft": Color(0.9, 0.86, 0.78)}.get(style, Color(0.86, 0.8, 0.7))
	var g := Geo.new()
	g.asset = "house"
	# The front is at z = 0 and faces +Z.
	g.box(wall, Vector3(wide - 0.04, tall, deep), Vector3(0, tall / 2, -deep / 2), tint, 0.55 if wall == "brick" else 0.35)
	g.box("stone", Vector3(wide, 0.55, 0.12), Vector3(0, 0.27, 0.02), trim.darkened(0.3), 0.4)
	# A heavy cornice on brackets, and a parapet round the rest of the roof.
	var top: Color = trim.darkened(0.25) if style != "tenement" else [Color(0.36, 0.42, 0.36), Color(0.45, 0.3, 0.24), Color(0.3, 0.32, 0.36)][r.randi() % 3]
	g.box("stone", Vector3(wide, 0.3, 0.75), Vector3(0, tall + 0.35, 0.3), top, 0.5)
	g.box("stone", Vector3(wide - 0.1, 0.55, 0.35), Vector3(0, tall - 0.05, 0.12), top.darkened(0.1), 0.5)
	for i in int(wide / 1.1):
		g.box("stone", Vector3(0.16, 0.5, 0.5), Vector3(-wide / 2 + 0.55 + 1.1 * i, tall - 0.02, 0.22), top, 0.5)
	for x: float in [-1.0, 1.0]:
		g.box(wall, Vector3(0.25, 0.7, deep), Vector3(x * (wide / 2 - 0.13), tall + 0.35, -deep / 2), tint, 0.4)
	if r.randf() < 0.7 and floors > 3:
		_water_tank(g, Vector3(r.randf_range(-0.25, 0.25) * wide, tall, -deep * 0.45))
	var bays := maxi(int(wide / 2.7), 2)
	var step := wide / bays
	var busy := -1 if style != "tenement" else r.randi_range(0, bays - 2)  # where the fire escape is, between two bays
	for storey in range(1, floors):
		var y := 3.8 + 3.1 * (storey - 1)
		if style == "loft":
			g.box("stone", Vector3(wide, 0.16, 0.14), Vector3(0, y + 0.1, 0.05), trim, 0.5)
		for i in bays:
			if style == "theater" and storey == 1:
				continue
			var x := (i + 0.5) * step - wide / 2
			_window(g, Vector3(x, y + 1.6, 0), Vector2(1.95, 2.0) if style == "loft" else Vector2(1.2, 1.9), trim)
			if style != "theater" and r.randf() < 0.16 and i != busy and i != busy + 1:  # air conditioner
				g.box("metal", Vector3(0.72, 0.46, 0.5), Vector3(x, y + 0.86, 0.25), Color(0.86, 0.86, 0.82), 1.0)
				g.box("shutter", Vector3(0.6, 0.34, 0.02), Vector3(x, y + 0.86, 0.505), Color(0.7, 0.7, 0.7), 0.0)
		if busy >= 0:
			_fire_escape(g, Vector3((busy + 1) * step - wide / 2, y + 0.55, 0), step + 1.5, storey, storey == floors - 1)
	if deep < 12:  # there is an alley behind it
		for storey in range(0, floors):
			for i in bays:
				if r.randf() < 0.6:
					var old := g.place(Vector3((i + 0.5) * step - wide / 2, 3.8 + 3.1 * (storey - 1) + 1.6, -deep), Vector3(0, PI, 0))
					_window(g, Vector3.ZERO, Vector2(1.1, 1.6), trim.darkened(0.2))
					g.xf = old
	match style:
		"brownstone": _stoops(g, wide, trim, x0, side)
		"theater": _marquee(g, wide)
		_: _shops(g, wide, bays, shops, trim)
	var mid := Vector3((x0 + x1) / 2, 0, side * FRONT)
	_stand(g, mid, 0.7, 0.0 if side < 0 else PI)
	_collider(Vector3(wide, tall, deep), mid + Vector3(0, tall / 2, side * deep / 2))
	footprints.append(Rect2(x0, minf(side * FRONT, side * (FRONT + deep)), wide, deep))


func _window(g: Geo, at: Vector3, size: Vector2, trim: Color) -> void:
	g.box("window_sash", Vector3(size.x, size.y, 0.06), at + Vector3(0, 0, 0.01), Color.WHITE, 0.0)
	g.box("stone", Vector3(size.x + 0.25, 0.24, 0.14), at + Vector3(0, size.y / 2 + 0.1, 0.05), trim, 0.6)
	g.box("stone", Vector3(size.x + 0.2, 0.11, 0.24), at + Vector3(0, -size.y / 2 - 0.05, 0.08), trim, 0.6)


## A landing outside the windows, a rail around it and a ladder to the one below.
func _fire_escape(g: Geo, at: Vector3, wide: float, storey: int, last: bool) -> void:
	g.box("metal", Vector3(wide, 0.05, 1.05), at + Vector3(0, 0, 0.55), IRON, 2.0)
	for y: float in [0.5, 0.95]:
		g.box("metal", Vector3(wide, 0.04, 0.04), at + Vector3(0, y, 1.05), IRON)
		for x: float in [-1.0, 1.0]:
			g.box("metal", Vector3(0.04, 0.04, 1.05), at + Vector3(x * wide / 2, y, 0.55), IRON)
	for i in 7:
		g.box("metal", Vector3(0.03, 0.95, 0.03), at + Vector3(-wide / 2 + wide * i / 6.0, 0.48, 1.05), IRON)
	for x: float in [-1.0, 1.0]:  # what holds it up
		g.box("metal", Vector3(0.05, 0.05, 1.25), at + Vector3(x * wide * 0.4, -0.35, 0.5), IRON, 1.0, Vector3(-0.65, 0, 0))
	if last:
		return
	var way := 1.0 if storey % 2 else -1.0
	for z: float in [0.42, 0.86]:
		g.box("metal", Vector3(0.05, 3.5, 0.05), at + Vector3(0, 1.55, z), IRON, 1.0, Vector3(0, 0, way * 0.48))
	for i in 9:
		var u := (i + 0.5) / 9.0 - 0.5
		g.box("metal", Vector3(0.2, 0.03, 0.44), at + Vector3(-way * sin(0.48) * 3.5 * u, 1.55 + cos(0.48) * 3.5 * u, 0.64), IRON)


func _water_tank(g: Geo, at: Vector3) -> void:
	for i in 4:
		g.box("metal", Vector3(0.12, 2.2, 0.12), at + Vector3(0.9 if i % 2 else -0.9, 1.1, 0.9 if i / 2 else -0.9), IRON)
	g.box("wood", Vector3(2.4, 0.12, 2.4), at + Vector3(0, 2.2, 0), Props.WOODY)
	g.cylinder("wood", 1.25, 2.5, at + Vector3(0, 3.5, 0), Color(0.8, 0.68, 0.56), 12, 1.15, Vector3.ZERO, Vector2(8, 1))
	g.loft("roof", [[4.75, 1.4, 1.4], [5.7, 0.05, 0.05]], 12, at, Color(0.6, 0.55, 0.5), Vector2(6, 1))


## Shop windows with an awning and a sign, and the front door of whoever lives upstairs.
func _shops(g: Geo, wide: float, bays: int, shops: Array, trim: Color) -> void:
	var r := _random
	var step := wide / bays
	var door := r.randi_range(0, bays - 1)
	g.box("stone", Vector3(wide, 0.24, 0.3), Vector3(0, 3.78, 0.12), trim, 0.5)
	var each := ceili(float(bays) / maxi(shops.size(), 1))
	for i in bays:
		var x := (i + 0.5) * step - wide / 2
		if i == door:
			g.box("stone", Vector3(1.7, 2.75, 0.16), Vector3(x, 1.37, 0.02), trim.darkened(0.1), 0.6)
			g.box(["door_wood", "door_green"][r.randi() % 2], Vector3(1.15, 2.35, 0.1), Vector3(x, 1.18, 0.09), Color.WHITE, 0.0)
			g.box("stone", Vector3(1.6, 0.1, 0.4), Vector3(x, 0.05, 0.25), trim, 0.5)
			continue
		if r.randf() < 0.12:
			g.box("shutter", Vector3(step - 0.35, 2.7, 0.1), Vector3(x, 1.38, 0.05), Color.WHITE, 0.0)
		else:
			g.box("shopfront", Vector3(step - 0.3, 2.7, 0.12), Vector3(x, 1.38, 0.05), Color.WHITE, 0.0)
		for s: float in [-1.0, 1.0]:
			g.box("metal", Vector3(0.12, 2.75, 0.18), Vector3(x + s * (step - 0.2) / 2, 1.38, 0.06), IRON)
	for k in shops.size():  # one sign and one awning over the bays that belong to it
		var first := k * each
		var last := mini(first + each, bays)
		var long := (last - first) * step - 0.4
		var x := (first + last) / 2.0 * step - wide / 2
		var cloth: Color = [Color(0.8, 0.22, 0.18), Color(0.85, 0.24, 0.2), Color(0.25, 0.42, 0.72), Color(0.85, 0.65, 0.2), Color(0.25, 0.52, 0.35), Color.WHITE][shops[k]]
		g.box("sign_shop%d" % shops[k], Vector3(minf(long, 4.2), 0.7, 0.14), Vector3(x, 3.26, 0.2), Color.WHITE, 0.0)
		g.box("stripes", Vector3(long, 0.05, 1.25), Vector3(x, 2.66, 0.66), cloth.lightened(0.2), 0.9, Vector3(0.3, 0, 0))
		g.box("stripes", Vector3(long, 0.24, 0.03), Vector3(x, 2.36, 1.26), cloth.lightened(0.2), 0.9)
	if r.randf() < 0.8:
		g.box("poster%d" % (r.randi() % 4), Vector3(0.44, 0.66, 0.02), Vector3((door + 0.5) * step - wide / 2 + 1.1, 1.6, 0.03), Color.WHITE, 0.0)


## The steps up to a brownstone. Good to sit on, and to hide behind.
func _stoops(g: Geo, wide: float, trim: Color, x0: float, side: int) -> void:
	for half: float in [-1.0, 1.0]:
		var x := half * wide / 4 + 0.7
		for i in 5:
			g.box("stone", Vector3(1.5, 0.24 * (i + 1), 0.36), Vector3(x, 0.12 * (i + 1), 1.7 - 0.36 * i), trim, 0.6)
		g.box("stone", Vector3(1.9, 2.9, 0.2), Vector3(x, 2.6, 0.02), trim, 0.6)
		g.box("stone", Vector3(2.2, 0.3, 0.5), Vector3(x, 4.1, 0.16), trim, 0.6)
		g.box(["door_wood", "door_green"][_random.randi() % 2], Vector3(1.2, 2.4, 0.1), Vector3(x, 2.4, 0.12), Color.WHITE, 0.0)
		for s: float in [-0.82, 0.82]:
			g.box("metal", Vector3(0.05, 0.05, 2.1), Vector3(x + s, 1.62, 0.95), IRON, 1.0, Vector3(0.6, 0, 0))
			for i in 4:
				g.box("metal", Vector3(0.035, 0.9, 0.035), Vector3(x + s, 0.55 + 0.3 * i, 1.75 - 0.45 * i), IRON)
			g.box("metal", Vector3(0.12, 1.25, 0.12), Vector3(x + s, 0.62, 1.85), IRON)
		_window(g, Vector3(x - 2.0, 2.4, 0), Vector2(1.2, 1.9), trim)
		_window(g, Vector3(x - 2.0, 0.75, 0), Vector2(1.1, 0.6), trim)
		var at := Vector3(x0 + wide / 2 + (x if side < 0 else -x), 0.6, side * (FRONT - 0.95))
		_collider(Vector3(1.75, 1.2, 1.9), at)


## The theater: a canopy with light bulbs all round, and doors underneath.
func _marquee(g: Geo, wide: float) -> void:
	for i in 3:
		g.box("door_wood", Vector3(1.3, 2.4, 0.1), Vector3(-1.7 + 1.7 * i, 1.2, 0.05), Color(1.0, 0.6, 0.5), 0.0)
	for x: float in [-1.0, 1.0]:
		for k in 2:
			g.box("poster%d" % (k + int(x > 0) * 2), Vector3(0.75, 1.1, 0.04), Vector3(x * (3.1 + 0.95 * k), 1.55, 0.05), Color.WHITE, 0.0)
	g.box("metal", Vector3(wide * 0.78, 1.0, 1.9), Vector3(0, 3.75, 0.95), Color(0.5, 0.14, 0.16), 0.5)
	g.box("sign_shop5", Vector3(wide * 0.6, 0.86, 0.06), Vector3(0, 3.76, 1.92), Color.WHITE, 0.0)
	g.box("sign_shop5", Vector3(4.8, 1.0, 0.35), Vector3(wide / 6, 6.9, 0.3), Color.WHITE, 0.0, Vector3(0, 0, PI / 2))
	var lights := Geo.new()
	lights.asset = "house"
	for i in 22:
		var x := -wide * 0.39 + wide * 0.78 * i / 21.0
		for y: float in [3.28, 4.22]:
			lights.box("grain", Vector3(0.09, 0.09, 0.09), Vector3(x, y, 1.95), Color(1.4, 1.1, 0.6))
	_stand(lights, Vector3(33, 0, -FRONT), 0.0, 0.0, 1.0, false)
	_lamp(Vector3(33, 3.0, -FRONT + 2.2), 9.0, Color(1.0, 0.8, 0.5))


## What stands behind the alleys, and the builders' fences that keep everybody on the block.
func _alleys() -> void:
	for w: Array in [[-26.0, 17.0, -1.0, 5], [-3.0, 21.0, 1.0, 4]]:
		var wide: float = w[1] - w[0]
		var tall: float = 3.1 * w[3]
		var g := Geo.new()
		g.asset = "house"
		g.box("brick", Vector3(wide + 0.2, tall, 3), Vector3(0, tall / 2, -1.5), BRICKS[3], 0.55)
		for storey: int in w[3]:
			for i in int(wide / 3.2):
				if _random.randf() < 0.55:
					_window(g, Vector3(-wide / 2 + 1.6 + 3.2 * i, 1.7 + 3.1 * storey, 0), Vector2(1.1, 1.6), Color(0.6, 0.56, 0.5))
		for i in 3:  # pipes
			g.cylinder("metal", 0.07, tall, Vector3(-wide * 0.4 + wide * 0.37 * i, tall / 2, 0.1), Color(0.5, 0.42, 0.36), 6)
		var at := Vector3((w[0] + w[1]) / 2, 0, w[2] * HALF_Z)
		_stand(g, at, 0.9, 0.0 if w[2] < 0.0 else PI)
		_collider(Vector3(wide, tall, 3), at + Vector3(0, tall / 2, w[2] * 1.5), 0.0, false)
	_lamp(Vector3(-24, 4.2, -21), 9.0, Color(1.0, 0.7, 0.4)); _lamp(Vector3(-4, 4.2, -25), 11.0, Color(1.0, 0.7, 0.4)); _lamp(Vector3(15, 4.2, -21), 9.0, Color(1.0, 0.7, 0.4)); _lamp(Vector3(9, 4.2, 23), 12.0, Color(1.0, 0.7, 0.4))
	_crates(Vector3(-12, 0, -26.1), 3); _crates(Vector3(-15.3, 0, -23.6), 1); _crates(Vector3(2.6, 0, -26.1), 2); _crates(Vector3(4, 0, 26), 3); _crates(Vector3(19.2, 0, 23.4), 2)
	# Washing lines across the yard.
	var g := Geo.new()
	g.asset = "washing"
	for line in 2:
		var x := 2.0 + 10.5 * line
		g.box("rubber", Vector3(0.02, 0.02, 5.6), Vector3(x, 4.4 + line, 24.2), Color(0.8, 0.8, 0.8))
		for i in 5:
			g.box("cloth", Vector3(0.02, 0.7 + 0.2 * (i % 2), 0.6), Vector3(x, 4.0 + line - 0.1 * (i % 2), 22.2 + i), [Color(0.8, 0.3, 0.3), Color(0.4, 0.5, 0.8), Color(1, 1, 1), Color(0.95, 0.85, 0.4)][(i + line) % 4])
	_stand(g)


## Both ends of the block: the avenue the traffic comes from, a fence along it, and the city going on behind that.
func _avenues() -> void:
	for e: float in [-1.0, 1.0]:
		var fence := Geo.new()
		fence.asset = "fence"
		for i in 13:  # plywood, with posters on it
			var z := -14.4 + 2.4 * i
			fence.box("wood", Vector3(0.08, 2.4, 2.36), Vector3(e * 55.75, 1.2, z), Color(0.55, 0.72, 0.62).darkened(0.08 * (i % 3)), 0.5)
			if i % 3 != 1:
				for k in 2:
					fence.box("poster%d" % ((i + k) % 4), Vector3(0.02, 1.0, 0.68), Vector3(e * 55.69, 1.45, z - 0.5 + 0.8 * k), Color.WHITE, 0.0)
		for s: float in [-1.0, 1.0]:
			fence.box("rubber", Vector3(2.0, 2.4, 0.1), Vector3(e * 47.6, 1.2, s * (END + 0.12)), Color(0.35, 0.33, 0.35), 0.5)  # a way through
			for x: float in [46.3, 48.85]:
				fence.box("wood", Vector3(0.62, 3.0, 0.12), Vector3(e * x, 1.5, s * (END + 0.05)), Color(0.5, 0.66, 0.58), 0.5)
			fence.box("stripes", Vector3(3.2, 0.5, 0.1), Vector3(e * 47.55, 2.7, s * (END + 0.02)), Color(1.0, 0.6, 0.35), 0.8)
			for x: float in [49.7, 54.6]:  # sawhorses beside the lane
				fence.box("stripes", Vector3(1.3, 0.24, 0.05), Vector3(e * x, 0.95, s * END), Color(1.0, 0.6, 0.35), 1.0)
				for k: float in [-0.5, 0.5]:
					fence.box("wood", Vector3(0.07, 1.0, 0.45), Vector3(e * x + k, 0.5, s * END), Props.WOODY)
			_collider(Vector3(12, 6, 0.3), Vector3(e * 51, 3, s * (END + 0.2)))
			# The elevated railway, out of whose shadow the cars come.
			fence.box("metal", Vector3(18, 1.3, 7), Vector3(e * 52, 6.2, s * 59), Color(0.3, 0.36, 0.33), 0.5)
			fence.box("rubber", Vector3(18, 6, 0.2), Vector3(e * 52, 3, s * 61.5), Color(0.15, 0.15, 0.16), 0.5)
			for x: float in [46.6, 57.2]:
				fence.box("metal", Vector3(0.5, 6, 0.5), Vector3(e * x, 3, s * 56.5), Color(0.3, 0.36, 0.33))
			_backdrop(Vector3(e * CORNER, 0, s * 44.5), 35, 10, 12.0 + 4.0 * _random.randi_range(0, 3), -PI / 2 * -e)
		_stand(fence, Vector3.ZERO, 0.5)
		_collider(Vector3(0.3, 6, END * 2 + 1), Vector3(e * 55.8, 3, 0))
		for i in 7:
			_backdrop(Vector3(e * 59.5, 0, -51.0 + 17.0 * i), 17, 12, 14.0 + 3.1 * _random.randi_range(0, 5), PI / 2 * -e)
	# Skyscrapers.
	var far := Geo.new()
	far.asset = "far_towers"
	for i in 34:
		var a := TAU * i / 34.0 + _random.randf_range(-0.06, 0.06)
		var h := _random.randf_range(26, 66)
		var at := Vector3(cos(a) * _random.randf_range(88, 120), 0, sin(a) * _random.randf_range(58, 100))
		var w := _random.randf_range(11, 19)
		far.box("window_tower", Vector3(w, h, w * 0.9), at + Vector3(0, h / 2, 0), PLAIN[i % PLAIN.size()], 0.045)
		if i % 3 == 0:
			far.box("window_tower", Vector3(w * 0.6, 12, w * 0.55), at + Vector3(0, h + 6, 0), PLAIN[i % PLAIN.size()], 0.045)
	for e: float in [-1.0, 1.0]:  # one at each end of the street that everybody knows from somewhere
		for part: Array in [[20.0, 44.0], [14.0, 66.0], [9.0, 80.0], [4.0, 88.0], [1.0, 104.0]]:
			far.box("window_tower" if part[0] > 5.0 else "metal", Vector3(part[0], part[1], part[0]), Vector3(e * 112, part[1] / 2, e * 7), Color(0.95, 0.9, 0.82), 0.045)
	far.attach(self)
	places.far_towers = AABB(Vector3(80, 0, -20), Vector3(40, 60, 40))


const PLAIN: Array[Color] = [Color(1.0, 0.92, 0.82), Color(0.8, 0.7, 0.62), Color(0.85, 0.9, 0.95), Color(0.95, 0.8, 0.68), Color(0.72, 0.74, 0.78)]


## A house nobody will ever get close to: a wall of windows over a row of shops. `at` is the middle of the front.
func _backdrop(at: Vector3, wide: float, deep: float, tall: float, yaw: float) -> void:
	var g := Geo.new()
	g.asset = "house"
	var tint := BRICKS[_random.randi() % BRICKS.size()]
	g.box("brick", Vector3(wide - 0.05, tall, deep), Vector3(0, tall / 2, -deep / 2), tint, 0.55)
	var across := roundi(wide / 3.0)
	var up := roundi((tall - 4.0) / 3.1)
	for y in up:
		for x in across:
			g.box("window_sash", Vector3(1.3, 1.9, 0.05), Vector3(-wide / 2 + (x + 0.5) * wide / across, 5.6 + 3.1 * y, 0.02), Color.WHITE, 0.0)
	for x in across:
		g.box("shopfront" if (x + across) % 4 else "shutter", Vector3(wide / across - 0.3, 2.7, 0.08), Vector3(-wide / 2 + (x + 0.5) * wide / across, 1.4, 0.03), Color.WHITE, 0.0)
	g.box("sign_shop%d" % (_random.randi() % 5), Vector3(4.0, 0.75, 0.12), Vector3(0, 3.3, 0.1), Color.WHITE, 0.0)
	g.box("stone", Vector3(wide, 0.35, 0.6), Vector3(0, tall + 0.1, 0.2), tint.darkened(0.45), 0.5)
	_stand(g, at, 0.7, yaw, 0.0, false)


# --- The street ----------------------------------------------------------

func _subway(i: int) -> void:
	var green := Color(0.2, 0.42, 0.3)
	var g := Geo.new()
	g.asset = "subway"
	# The stairs go down towards +X.
	for k in 9:
		g.box("stone", Vector3(STAIRS / 9.0, 0.3, 1.5), Vector3(STAIRS / 9.0 * (k + 0.5), -0.15 - 0.3 * k, 0), Color(0.62, 0.62, 0.6).darkened(0.09 * k), 0.8)
	for s: float in [-1.0, 1.0]:
		g.box("paving", Vector3(STAIRS, 3.0, 0.08), Vector3(STAIRS / 2, -1.5, s * 0.78), Color(0.55, 0.56, 0.54), 1.2)
	g.box("rubber", Vector3(0.08, 3.0, 1.6), Vector3(STAIRS + 0.02, -1.5, 0), Color(0.1, 0.1, 0.1))
	for s: float in [-1.0, 1.0]:
		g.box("stone", Vector3(STAIRS + 0.1, 0.16, 0.14), Vector3(STAIRS / 2, 0.08, s * 0.82), Color(0.7, 0.7, 0.7), 0.6)
		for y: float in [0.3, 1.12]:
			g.box("metal", Vector3(STAIRS, 0.06, 0.06), Vector3(STAIRS / 2, y, s * 0.82), green)
		for k in 15:
			g.box("metal", Vector3(0.03, 0.95, 0.03), Vector3(STAIRS * k / 14.0, 0.62, s * 0.82), green)
		g.box("metal", Vector3(0.12, 2.5, 0.12), Vector3(0, 1.25, s * 0.82), green)
		g.box("sign_subway", Vector3(2.4, 0.6, 0.05), Vector3(STAIRS / 2, 0.76, s * 0.88), Color.WHITE, 0.0)
	for y: float in [0.3, 1.12]:
		g.box("metal", Vector3(0.06, 0.06, 1.64), Vector3(STAIRS, y, 0), green)
	for k in 7:
		g.box("metal", Vector3(0.03, 0.95, 0.03), Vector3(STAIRS, 0.62, -0.8 + 0.267 * k), green)
	g.box("sign_subway", Vector3(0.06, 0.42, 1.68), Vector3(0, 2.3, 0), Color.WHITE, 0.0)
	var globes := Geo.new()
	globes.asset = "subway"
	for s: float in [-1.0, 1.0]:
		globes.loft("grain", [[2.5, 0.06, 0.06], [2.58, 0.15, 0.15], [2.72, 0.19, 0.19], [2.86, 0.14, 0.14], [2.94, 0.03, 0.03]], 8, Vector3(0, 0, s * 0.82), Color(0.5, 1.25, 0.65))
	var yaw := 0.0 if SUBWAY_DOWN[i].x > 0.0 else PI
	_stand(g, SUBWAYS[i], 0.3, yaw)
	_stand(globes, SUBWAYS[i], 0.0, yaw, 1.0, false)
	_collider(Vector3(STAIRS, 1.2, 1.7), SUBWAYS[i] + SUBWAY_DOWN[i] * STAIRS / 2 + Vector3(0, 0.6, 0))
	_lamp(SUBWAYS[i] + Vector3(0, 2.9, 0), 7.0, Color(0.7, 1.0, 0.75))


func _street() -> void:
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		for car: Array in PARKED[side]:
			_car_at(Vector3(car[0], 0, s * 5.15), PI / 2 * -s + _random.randf_range(-0.03, 0.03), car[1])
	for at: Vector3 in [Vector3(-38, 0, -6.9), Vector3(-19, 0, -6.9), Vector3(4.4, 0, -6.9), Vector3(20.5, 0, -6.9), Vector3(39.5, 0, -6.9),
			Vector3(-29.5, 0, 6.9), Vector3(-7.2, 0, 6.9), Vector3(11.5, 0, 6.9), Vector3(28, 0, 6.9), Vector3(43, 0, 6.9)]:
		_lamp_post(at)
	for at: Vector3 in [Vector3(-30, 0, -7.0), Vector3(-10.8, 0, -7.0), Vector3(25.5, 0, -7.0), Vector3(-19.3, 0, 7.0), Vector3(19.6, 0, 7.0), Vector3(25.2, 0, 7.0), Vector3(36.6, 0, 7.0)]:
		_tree(at, _random.randf_range(0.85, 1.1))
	for at: Vector3 in [Vector3(-23.6, 0, -6.9), Vector3(-41.5, 0, 6.9), Vector3(17, 0, 6.9)]:
		_stand(hydrant_model(), at)
		_collider(Vector3(0.4, 0.8, 0.4), at + Vector3(0, 0.4, 0))
	for spot: Array in [[Vector3(-41.8, 0, -7.0), 0.0], [Vector3(34.4, 0, -7.0), 0.0], [Vector3(-9.2, 0, 7.05), PI]]:
		_stand(news_model(), spot[0], 0.4, spot[1])
		_collider(Vector3(1.2, 1.1, 0.5), spot[0] + Vector3(0, 0.55, 0))
	for spot: Array in [[Vector3(-14.4, 0, -7.0), 0.0], [Vector3(40.9, 0, 7.0), PI]]:
		_stand(mailbox_model(), spot[0], 0.4, spot[1])
		_collider(Vector3(0.6, 1.3, 0.6), spot[0] + Vector3(0, 0.65, 0))
	_bench(Vector3(-42.5, 0, -11.7), PI); _bench(Vector3(2.8, 0, 11.8), 0.0); _bench(Vector3(42.5, 0, 11.8), 0.0)
	_planter(Vector3(29.4, 0, -11.6)); _planter(Vector3(36.8, 0, -11.6))
	var g := Geo.new()
	_goods(g, Vector3(-20.6, 0, -11.9), PI / 2); _goods(g, Vector3(18.6, 0, 11.9), PI / 2)
	_stand(g)
	# Traffic lights and street names on the corners.
	for e: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			_stand(signal_model(), Vector3(e * 47.8, 0, s * 7.0), 0.3, PI if s > 0.0 else 0.0)
			_collider(Vector3(0.25, 4, 0.25), Vector3(e * 47.8, 2, s * 7.0))


static func hydrant_model() -> Geo:
	var g := Geo.new()
	g.asset = "hydrant"
	var red := Color(0.78, 0.2, 0.14)
	g.loft("metal", [[0, 0.17, 0.17], [0.08, 0.17, 0.17], [0.09, 0.12, 0.12], [0.5, 0.11, 0.11], [0.52, 0.15, 0.15], [0.58, 0.15, 0.15], [0.68, 0.1, 0.1], [0.74, 0.04, 0.04], [0.8, 0.035, 0.035]], 8, Vector3.ZERO, red)
	g.cylinder("metal", 0.06, 0.4, Vector3(0, 0.42, 0), Color(0.85, 0.82, 0.7), 6, -1.0, Vector3(0, 0, PI / 2))
	g.cylinder("metal", 0.075, 0.12, Vector3(0, 0.38, 0.14), Color(0.85, 0.82, 0.7), 6, -1.0, Vector3(PI / 2, 0, 0))
	return g


static func news_model() -> Geo:
	var g := Geo.new()
	g.asset = "news_boxes"
	for i in 2:
		var x := -0.3 + 0.6 * i
		var c: Color = [Color(0.2, 0.36, 0.7), Color(0.85, 0.62, 0.14)][i]
		g.box("metal", Vector3(0.5, 0.7, 0.42), Vector3(x, 0.72, 0), c, 1.0)
		g.box("metal", Vector3(0.52, 0.12, 0.3), Vector3(x, 1.1, -0.04), c.darkened(0.2), 1.0, Vector3.ZERO, Vector2(1, 0.6))
		g.box("cloth", Vector3(0.4, 0.42, 0.02), Vector3(x, 0.8, 0.215), Color(0.95, 0.93, 0.86))
		for k in 5:
			g.box("rubber", Vector3(0.3 if k else 0.36, 0.05 if k == 0 else 0.018, 0.005), Vector3(x, 0.95 - 0.06 * k, 0.228), Color.WHITE)
		for a: float in [-0.18, 0.18]:
			g.box("metal", Vector3(0.05, 0.4, 0.3), Vector3(x + a, 0.2, 0), IRON)
	return g


static func mailbox_model() -> Geo:
	var g := Geo.new()
	g.asset = "mailbox"
	var blue := Color(0.16, 0.28, 0.6)
	g.box("metal", Vector3(0.54, 0.75, 0.52), Vector3(0, 0.6, 0), blue)
	g.cylinder("metal", 0.26, 0.54, Vector3(0, 0.98, 0), blue, 12, -1.0, Vector3(0, 0, PI / 2))
	g.box("metal", Vector3(0.4, 0.05, 0.05), Vector3(0, 1.05, 0.25), Color(0.8, 0.82, 0.86))
	g.box("cloth", Vector3(0.3, 0.2, 0.01), Vector3(0, 0.72, 0.265), Color(0.95, 0.95, 0.95))
	for x: float in [-0.22, 0.22]:
		for z: float in [-0.2, 0.2]:
			g.box("metal", Vector3(0.06, 0.24, 0.06), Vector3(x, 0.12, z), IRON)
	return g


## A pole with an arm over the road, and the name of the street.
static func signal_model() -> Geo:
	var g := Geo.new()
	g.asset = "traffic_light"
	var steel := Color(0.4, 0.44, 0.42)
	g.loft("metal", [[0, 0.16, 0.16], [0.3, 0.09, 0.09], [5.2, 0.06, 0.06]], 8, Vector3.ZERO, steel)
	g.box("metal", Vector3(0.08, 0.08, 4.4), Vector3(0, 5.0, 2.1), steel)
	for at: Vector3 in [Vector3(0, 4.55, 4.0), Vector3(0, 2.9, 0.22)]:
		g.box("metal", Vector3(0.3, 0.9, 0.3), at, Color(0.85, 0.65, 0.15))
		for x: float in [-1.0, 1.0]:
			for k in 3:
				g.cylinder("grain", 0.09, 0.04, at + Vector3(x * 0.16, 0.28 - 0.28 * k, 0), [Color(0.35, 0.05, 0.04), Color(0.4, 0.3, 0.05), Color(0.25, 1.2, 0.5)][k], 8, -1.0, Vector3(0, 0, PI / 2))
	g.box("sign_street", Vector3(1.5, 0.34, 0.03), Vector3(0.85, 3.7, 0), Color.WHITE, 0.0)
	return g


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
	g.box("dirt", Vector3(1.1, 0.04, 1.1), Vector3(0, 0.03, 0), Color(0.6, 0.5, 0.4), 0.8)
	g.loft("wood", [[0, 0.17, 0.17], [0.4, 0.12, 0.12], [2.4, 0.1, 0.1, 0.05], [3.4, 0.07, 0.07, 0.1]], 7, Vector3.ZERO, Color(0.62, 0.56, 0.5), Vector2(2, 3))
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		g.tube("wood", [Vector3(0, 2.3 + 0.15 * i, 0), Vector3(cos(a) * 0.5, 3.1, sin(a) * 0.5), Vector3(cos(a) * 0.95, 3.7, sin(a) * 0.95)], [0.06, 0.045, 0.02], 5, Color(0.62, 0.56, 0.5))
	g.crease = 0.3
	for clump: Array in [[0.0, 4.6, 0.0, 1.15], [0.95, 4.0, 0.35, 0.85], [-0.8, 4.1, 0.6, 0.9], [-0.35, 3.9, -0.95, 0.85], [0.6, 4.3, -0.7, 0.8]]:
		var c := Color(0.72, 0.95, 0.5).darkened(0.04 * (int(clump[3] * 20) % 4))
		var r: float = clump[3]
		g.loft("grass", [[-0.62 * r, 0.35 * r, 0.4 * r], [-0.3 * r, 0.95 * r, 0.85 * r, 0.05], [0.2 * r, 0.9 * r, 1.0 * r, -0.05], [0.6 * r, 0.6 * r, 0.55 * r], [0.82 * r, 0.12 * r, 0.12 * r]], 7, Vector3(clump[0], clump[1], clump[2]), c, Vector2(3, 2), Vector3(0, r * 7.0, 0.1))
	return g


func _car_at(at: Vector3, yaw: float, kind: int) -> void:
	_stand(Props.model("car:%d" % kind), at, 0.0, yaw)
	var size := car_size(kind)
	_collider(size, at + Vector3(0, size.y / 2, 0), yaw)


static func car_size(kind: int) -> Vector3:
	return Vector3(1.95, 2.3, 4.9) if kind == 6 else Vector3(1.75, 1.4, 4.2)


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


# --- Rubbish -------------------------------------------------------------

func _bin(bin: Dictionary) -> void:
	var size: Vector3 = BIN_SIZE[bin.kind]
	var shape := _collider(size, bin.at + Vector3(0, size.y / 2, 0), bin.yaw, bin.kind not in SOFT)
	if bin.kind in SOFT:
		shape.disabled = true
		_bulk[_shown.size()] = [shape, []]
	for list: Array in [_heaps, _scraps]:
		var node := MeshInstance3D.new()
		node.position = bin.at
		node.rotation.y = bin.yaw
		add_child(node)
		list.append(node)
	_scraps[-1].visibility_range_end = TRIFLES_SEEN
	_scraps[-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shown.append(-1)
	for left in FULL[bin.kind] + 1:  # now, rather than when somebody has dug in it
		_bin_meshes(bin.kind, left)
	places[{"dumpster": "trash_bin"}.get(bin.kind, "trash_" + bin.kind)] = AABB(bin.at - Vector3(1.2, 0, 1.2), Vector3(2.4, 1.6, 2.4))
	show_bin(_shown.size() - 1, 0)


## Works out which squares each heap of bags or boxes takes up when it is there, with any gap behind it that nobody could get into.
func _soft_bins() -> void:
	var was := PackedByteArray()
	var size := grid.region.size
	for y in size.y:
		for x in size.x:
			was.append(int(grid.is_point_solid(Vector2i(x, y))))
	for i: int in _bulk:
		var half: Vector3 = BIN_SIZE[BINS[i].kind] / 2
		_block(BINS[i].at.x - half.x, BINS[i].at.z - half.z, BINS[i].at.x + half.x, BINS[i].at.z + half.z)
	_close_off()
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			if was[y * size.x + x] or not grid.is_point_solid(c):
				continue
			grid.set_point_solid(c, false)  # they are all empty to begin with
			var nearest := -1
			for i: int in _bulk:
				if nearest < 0 or _center(c).distance_squared_to(BINS[i].at) < _center(c).distance_squared_to(BINS[nearest].at):
					nearest = i
			_bulk[nearest][1].append(c)


## A heap of bags or boxes is in the way for as long as it is there, and not a moment longer.
func _stand_in_the_way(i: int, there: bool) -> void:
	var shape: CollisionShape3D = _bulk[i][0]
	if shape.disabled != there:
		return
	shape.set_deferred("disabled", not there)
	for c: Vector2i in _bulk[i][1]:
		grid.set_point_solid(c, there)
		crowd.set_point_solid(c, there or _parked.values().any(func(t: Array) -> bool: return c in t))
	layout += 1


static var _models := {}  # what every kind looks like when so much is left


## So much is left in it, and everybody can see that.
func show_bin(i: int, left: int) -> void:
	if _shown[i] == left:
		return
	_shown[i] = left
	var kind: String = BINS[i].kind
	var models := _bin_meshes(kind, left)
	if _bulk.has(i):
		_stand_in_the_way(i, left > 0)
	_heaps[i].mesh = models[0]
	_scraps[i].mesh = models[1]


static func _bin_meshes(kind: String, left: int) -> Array:
	var key := "%s%d" % [kind, left]
	if not _models.has(key):
		var heap := bin_model(kind, left)
		var bits := rubbish_model(kind, left)
		_models[key] = [heap.build(0.4), null if bits.is_empty() else bits.build()]
	return _models[key]


static func bin_model(kind: String, left: int) -> Geo:
	match kind:
		"dumpster": return dumpster_model(left)
		"bags": return _bags(left)
		"basket": return _basket(left)
	return _boxes(left)


static func dumpster_model(left := 3) -> Geo:
	var g := Geo.made("trash_bin")
	if g:
		return g
	g = Geo.new()
	g.asset = "trash_bin"
	var c := Color(0.42, 0.62, 0.42)
	var edge := c.darkened(0.3)
	# An open steel box with somewhere to look: walls, rim, pockets for the lorry's forks, wheels and two lids.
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
	for x: float in [-0.43, 0.43]:  # thrown open when there is something in it, shut when there is not
		var lid := g.place(Vector3(x, 1.14, -0.54), Vector3(-0.28 if left > 0 else PI / 2 - 0.02, 0, 0))
		g.box("corrugated", Vector3(0.83, 1.04 if left == 0 else 0.84, 0.04), Vector3(0, 0.52 if left == 0 else 0.42, 0), c.darkened(0.2), 0.8)
		g.box("metal", Vector3(0.83, 0.05, 0.07), Vector3(0, 1.02 if left == 0 else 0.83, 0.01), edge)
		g.box("metal", Vector3(0.24, 0.03, 0.05), Vector3(0, 0.7, -0.04 if left == 0 else 0.04), edge)
		g.xf = lid
	for s: float in [-1.0, 1.0]:
		g.box("sign_scraps", Vector3(1.0, 0.28, 0.02), Vector3(0, 0.66, s * 0.525), Color.WHITE, 0.0)
	if left == 0:
		return g
	# What everybody comes for. A full one spills over the front.
	g.boxy = 1.0
	g.crease = 1.0
	var up: float = [0.0, -0.3, -0.12, 0.0][left]
	g.loft("trash", [[1.08 + up, 0.81, 0.48], [1.14 + up, 0.7, 0.4], [1.22 + up, 0.38, 0.22], [1.25 + up, 0.1, 0.06]], 8, Vector3.ZERO, Color.WHITE, Vector2(4, 0.7))
	g.boxy = 0.0
	g.crease = 0.6
	var sacks := [[Vector3(0.27, 0.22, 0.24), Vector3(-0.5, 1.36, -0.16), Color(0.75, 0.75, 0.82)], [Vector3(0.24, 0.2, 0.22), Vector3(0.52, 1.33, -0.2), Color(0.6, 0.95, 0.65)],
		[Vector3(0.3, 0.26, 0.26), Vector3(-0.62, 0.26, 0.78), Color(0.75, 0.75, 0.82)], [Vector3(0.27, 0.24, 0.24), Vector3(0.62, 0.24, 0.76), Color(0.75, 0.75, 0.82)]]
	for i in [0, 1, 2, 4][left]:
		g.sack(sacks[i][0], sacks[i][1] + Vector3(0, up if i < 2 else 0.0, 0), sacks[i][2], i * 1.3)
	return g


## Black bags on the kerb, waiting for a lorry that comes tomorrow.
static func _bags(left: int) -> Geo:
	var g := Geo.new()
	g.asset = "trash_bags"
	var black := Color(1.7, 1.75, 1.95)
	if left == 0:  # picked clean: two empty ones and what nobody wanted
		for x: float in [-0.45, 0.4]:
			g.loft("rubber", [[0, 0.4, 0.3], [0.05, 0.34, 0.24], [0.09, 0.16, 0.12]], 8, Vector3(x, 0.02, 0.06 * signf(x)), black, Vector2(3, 1), Vector3(0, x * 3.0, 0))
		g.box("crate", Vector3(0.6, 0.03, 0.45), Vector3(0.05, 0.05, -0.2), Color(1, 0.92, 0.8), 0.0, Vector3(0.03, 0.5, 0.02))
		return g
	var all := [[0.36, -0.55, 0.3, 0.05], [0.34, 0.12, 0.29, 0.12], [0.33, 0.66, 0.27, -0.02], [0.3, -0.18, 0.27, -0.28], [0.32, -0.24, 0.72, -0.02], [0.29, 0.36, 0.68, -0.06], [0.25, 0.04, 1.02, -0.04], [0.24, -0.8, 0.22, -0.3]]
	for i in ([3, 8][left - 1] as int):
		var b: Array = all[i]
		g.sack(Vector3(b[0], b[0] * 0.86, b[0] * 0.9), Vector3(b[1], b[2], b[3]), Color(1.0, 1.0, 1.0) if i == 5 else black, i * 1.7)
	return g


## The wire basket on every corner.
static func _basket(left: int) -> Geo:
	var g := Geo.new()
	g.asset = "trash_basket"
	var green := Color(0.24, 0.4, 0.3)
	for ring: Array in [[0.04, 0.23], [0.45, 0.265], [0.88, 0.31]]:
		g.cylinder("metal", ring[1], 0.05, Vector3(0, ring[0], 0), green, 12)
	for i in 16:
		var a := TAU * i / 16.0
		g.box("metal", Vector3(0.025, 0.88, 0.02), Vector3(cos(a) * 0.27, 0.46, sin(a) * 0.27), green, 1.0, Vector3(0, -a + PI / 2, 0))
	g.box("sign_scraps", Vector3(0.36, 0.16, 0.02), Vector3(0, 0.62, 0.3), Color.WHITE, 0.0)
	g.loft("rubber", [[0.08, 0.2, 0.2], [0.9, 0.27, 0.27], [0.93, 0.3, 0.3]], 10, Vector3.ZERO, Color(0.8, 0.82, 0.86) if left > 0 else Color(0.5, 0.5, 0.55), Vector2(3, 2))
	if left > 0:
		g.boxy = 0.5
		g.loft("trash", [[0.93, 0.29, 0.29], [1.05, 0.25, 0.25], [1.14, 0.1, 0.1]], 8, Vector3.ZERO, Color.WHITE, Vector2(2, 0.5))
	else:
		g.cylinder("rubber", 0.27, 0.01, Vector3(0, 0.94, 0), Color(0.12, 0.12, 0.12), 10)
	return g


## What a shop puts outside at closing time. Flat when there is nothing in them any more.
static func _boxes(left: int) -> Geo:
	var g := Geo.new()
	g.asset = "trash_boxes"
	var card := Color(1.0, 0.86, 0.66)
	if left == 0:
		for i in 4:
			g.box("cloth", Vector3(1.0 - 0.1 * i, 0.035, 0.6), Vector3(-0.1 + 0.08 * i, 0.03 + 0.04 * i, 0.02), Color(0.74, 0.58, 0.4).darkened(0.05 * i), 0.8, Vector3(0, 0.12 * i - 0.2, 0))
		return g
	for b: Array in [[Vector3(0.66, 0.5, 0.5), Vector3(-0.4, 0.25, 0), 0.08], [Vector3(0.56, 0.42, 0.48), Vector3(0.36, 0.21, 0.02), -0.15], [Vector3(0.46, 0.36, 0.4), Vector3(-0.3, 0.68, -0.03), 0.3]]:
		var old := g.place(b[1], Vector3(0, b[2], 0))
		var s: Vector3 = b[0]
		g.box("cloth", s, Vector3.ZERO, Color(0.74, 0.58, 0.4), 0.8)
		g.box("trash", Vector3(s.x * 0.9, 0.02, s.z * 0.9), Vector3(0, s.y / 2 + 0.005, 0), card)
		for x: float in [-1.0, 1.0]:  # the flaps
			g.box("cloth", Vector3(0.2, 0.015, s.z), Vector3(x * (s.x / 2 + 0.08), s.y / 2 + 0.03, 0), Color(0.8, 0.64, 0.45), 0.8, Vector3(0, 0, x * 0.5))
		g.box("cloth", Vector3(s.x + 0.004, 0.06, s.z + 0.004), Vector3(0, 0.02, 0), Color(0.86, 0.76, 0.56), 0.8)
		g.xf = old
	return g


## What there is to find in one, and what fell out.
static func rubbish_model(kind := "dumpster", left := 3) -> Geo:
	var g := Geo.new()
	g.asset = "trash_bin"
	if left == 0 or kind == "dumpster" and Geo.made("trash_bin"):
		if kind == "bags":
			Food.add(g, "bones", Vector3(0.1, 0.06, 0.25), Vector3(0, 0.7, 1.4), 1.3)
			Food.add(g, "peel", Vector3(-0.7, 0.03, 0.1), Vector3.ZERO, 1.3)
		return g
	match kind:
		"dumpster":
			var up: float = [0.0, -0.3, -0.12, 0.0][left]
			var some := 0
			for it: Array in [["bones", -0.2, 1.3, 0.2, 0.4, 0.7, 1.3, 1.5], ["pizza", 0.32, 1.24, 0.24, 0.35, 0.3, -0.1, 1.5], ["peel", 0.06, 1.27, 0.3, 0.5, 0.2, 0.0, 1.4], ["drumstick", 0.1, 1.31, 0.08, -0.4, 1.9, 0.0, 1.5], ["burger", -0.02, 1.33, -0.14, 0.5, 0.3, 0.3, 1.5],
				["rat", 0.42, 1.21, 0.4, 0.35, -2.2, 0.1, 1.4], ["tin", -0.42, 1.22, 0.3, 0.8, 0.5, 0.6, 1.4], ["bottle", 0.62, 1.22, 0.14, 0.9, 0.6, 0.3, 1.4], ["carton", -0.68, 1.2, 0.14, 0.5, 0.4, 1.1, 1.5], ["bread", -0.24, 1.23, 0.36, -0.9, 0.2, 0.3, 1.4], ["egg", 0.66, 1.2, 0.34, 0.2, 0.9, 0.0, 1.5], ["core", 0.22, 1.25, 0.36, 0.9, 0.0, 0.8, 1.4],
				["peel", -0.15, 0.0, 0.76, 0.0, 0.8, 0.0, 1.4], ["bottle", 0.2, 0.045, 0.82, PI / 2, 0.0, 0.9, 1.4], ["tin", 0.96, 0.055, 0.5, PI / 2, 0.0, 0.4, 1.4]]:
				some += 1
				if some <= [0, 4, 8, 15][left]:
					Food.add(g, it[0], Vector3(it[1], it[2] + (up if it[2] > 0.5 else 0.0), it[3]), Vector3(it[4], it[5], it[6]), it[7])
		"bags":
			var list := [["pizza", -0.1, 0.5, 0.34, 0.9, 0.3, 0.0], ["bones", 0.62, 0.06, 0.42, 0.0, 0.5, 1.4], ["peel", 0.2, 0.03, 0.46, 0.0, 1.0, 0.0], ["fish", -0.55, 0.56, 0.24, 0.5, 0.4, 1.3], ["bread", 0.4, 0.56, 0.22, 0.6, 0.2, 0.2], ["rat", -0.95, 0.03, 0.3, 0.0, 2.4, 0.0], ["tin", 0.9, 0.05, 0.1, PI / 2, 0.0, 0.5]]
			for i in (3 if left == 1 else 7):
				var it: Array = list[i]
				Food.add(g, it[0], Vector3(it[1], it[2], it[3]), Vector3(it[4], it[5], it[6]), 1.4)
		"basket":
			for it: Array in [["pizza", 0.06, 1.12, 0.1, 0.5, 0.3, 0.0], ["bottle", -0.14, 1.12, -0.02, 0.5, 0.0, 0.4], ["core", 0.02, 1.16, -0.1, 0.4, 0.0, 0.6], ["burger", -0.08, 1.1, 0.14, 0.5, 0.2, 0.2], ["carton", 0.3, 0.06, 0.28, 0.0, 0.6, 1.5]]:
				Food.add(g, it[0], Vector3(it[1], it[2], it[3]), Vector3(it[4], it[5], it[6]), 1.3)
		"boxes":
			for it: Array in [["tomato", -0.5, 0.53, 0.1], ["tomato", -0.32, 0.53, 0.14], ["lettuce", 0.3, 0.45, 0.08], ["corn", 0.46, 0.46, 0.02], ["carrot", 0.36, 0.46, 0.16], ["orange", -0.36, 0.89, 0.06], ["egg", -0.24, 0.89, -0.02], ["bananas", -0.3, 0.9, -0.1], ["fish", -0.4, 0.56, -0.1]]:
				Food.add(g, it[0], Vector3(it[1], it[2], it[3]), Vector3(0.2, it[1] * 9.0, 0.3), 1.4)
	return g
