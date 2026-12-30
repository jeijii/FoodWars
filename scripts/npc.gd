class_name Npc
extends Node3D
## Anyone on foot who is not a player: customers, the inspector, the bomber and the risen dead.
## The host walks them around; clients only draw what the snapshot says.

enum { CUSTOMER, INSPECTOR, BOMBER, ZOMBIE }
enum { OFF, WANDER, QUEUE, EAT, FLEE, SICK, DEAD, LEAVE, HUNT, STUN }
const SICK_SECONDS := 7.5
const SICK_PURGE := 6.0  # below this it comes out of both ends
const SICK_SWELL := 1.3
const EMOTES: Array[String] = ["", "happy", "meh", "angry", "sick", "scared", "skull"]
enum { E_NONE, E_HAPPY, E_MEH, E_ANGRY, E_SICK, E_SCARED, E_SKULL }

var index := 0
var kind := CUSTOMER
var state := OFF
var look := 0
var hp := 30.0
var stall := -1
var order := 0
var patience := 0.0
var emote := E_NONE
var timer := 0.0
var hunger := 0.0
var pause := 0.0
var filth := 0
var poison := false  # ate something it should not have
var owner_slot := -1  # who served it last, or who raised it
var fuse := -1.0
var shove := Vector3.ZERO  # which way they were sent flying
var shrugs := 0  # punches they put up with so far
var grudge := 0.0  # seconds until those are forgotten
var slow := 0.0  # seconds left of being stuck in curry
var stairs := 0.0  # how far down the subway stairs, 0..1
var room := Vector3.ZERO  # which way to step aside for others
var way_out := 0  # which way home, see `doorway`
var net_position := Vector3.ZERO
var net_yaw := 0.0

var corpse: Ragdoll  # what became of it

var _pace := 0.0
var _unseen := 0.0  # how long nobody has looked: people behind the camera do not move their arms and legs
var _glide := Glide.new()
var _seen: Node3D  # everything there is to see, drawn between two steps

var _path := PackedVector3Array()
var _step := 0
var _goal := Vector3.INF
var _repath := 0.0
var _person: Person
var _built := ""
var _icons: Array[Sprite3D] = []
var _bar: MeshInstance3D
var _bomb: MeshInstance3D
var _heap: MeshInstance3D
var _last := Vector3.ZERO


func setup(i: int) -> void:
	index = i
	_seen = Node3D.new()
	add_child(_seen)
	_person = Person.new()
	_seen.add_child(_person)
	for k in 3:
		var s := Sprite3D.new()
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		s.pixel_size = 0.00425
		s.position.y = 2.2
		_seen.add_child(s)
		_icons.append(s)
	var g := Geo.new()
	g.box("grain", Vector3(0.7, 0.06, 0.02), Vector3.ZERO)
	_bar = g.attach(_seen, Vector3(0, 2.0, 0))
	_bar.set_surface_override_material(0, Art.unique("grain", 0.0, 0.8))
	_bomb = Geo.put(_seen, Props.mesh("bomb"), Vector3(0, 1.15, -0.42))
	_heap = Geo.put(_seen, Props.mesh("heap"))
	visible = false


func spawn(new_kind: int, at: Vector3, new_look: int) -> void:
	kind = new_kind
	look = new_look
	position = at
	net_position = at
	_last = at
	state = WANDER
	hp = [30.0, 70.0, 45.0, 55.0][kind]
	stall = -1
	order = randi() % 4
	emote = E_NONE
	poison = false
	owner_slot = -1
	fuse = -1.0
	timer = 0.0
	shove = Vector3.ZERO
	slow = 0.0
	shrugs = 0
	grudge = 0.0
	pause = 0.0
	hunger = randf_range(1.0, 10.0)
	stairs = 0.0
	way_out = randi() % 10
	stop()


## Two out of three take the subway, the rest walk off round a corner.
static func doorway(n: int) -> Vector3:
	if n < 7:
		var i := n % Town.SUBWAYS.size()
		return Town.SUBWAYS[i] - Town.SUBWAY_DOWN[i] * 0.8
	return Town.EXITS[(n * 7 + 1) % Town.EXITS.size()]


## Dies the hard way.
func fall(gore: Gore, push: Vector3, cuts: int) -> void:
	if corpse and is_instance_valid(corpse):
		corpse.vanish()
	_dress()
	corpse = gore.drop(_person, _look(), push, cuts, self if kind != BOMBER else null)
	if kind == BOMBER:
		corpse = null


func _look() -> Dictionary:
	return [Person.customer(look), Person.INSPECTOR, Person.BOMBER, Person.customer(look, true)][kind]


func _dress() -> void:
	var wanted := "%d/%d" % [kind, look]
	if wanted != _built:
		_built = wanted
		_person.build(_look())
		if kind == INSPECTOR:
			Geo.put(_person.hand, Props.mesh("clipboard"))


func alive() -> bool:
	return state != OFF and state != DEAD


func stop() -> void:
	_path.clear()
	_goal = Vector3.INF


## Host: walk towards a place. Returns true on arrival.
func walk(town: Town, goal: Vector3, speed: float, delta: float, push := Vector3.ZERO) -> bool:
	if slow > 0.0:
		speed *= Rules.CURRY_SLOW
	_repath -= delta
	if goal.distance_to(_goal) > 0.7 and _repath <= 0.0 or _path.is_empty():
		if town.searches <= 0:  # everybody goes home at the same moment; let them set off one after the other
			return false
		town.searches -= 1
		_goal = goal
		_repath = 0.6
		_path = town.path(position, goal) if not town.stroll_clear(position, goal) else PackedVector3Array([goal])
		_step = 0
		if _path.is_empty():
			return true
	if _step >= _path.size():
		return Vector2(goal.x - position.x, goal.z - position.z).length() < 0.5
	var to := _path[_step] - position
	to.y = 0
	if to.length() < 0.18:
		_step += 1
		return _step >= _path.size() and position.distance_to(goal) < 0.5
	var move := to.normalized() * minf(speed * delta, to.length()) + push * delta
	var next := position + move
	if town.is_free(next) or not town.is_free(position):
		position = next
	else:
		position += to.normalized() * minf(speed * delta, to.length())
	face(to, delta)
	return false


func face(direction: Vector3, delta: float) -> void:
	if Vector2(direction.x, direction.z).length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-delta * 9.0))


func pack_into(out: PackedFloat32Array) -> void:
	if state == OFF:
		return
	# Small whole numbers are folded together to keep each update inside one network packet.
	out.append_array(PackedFloat32Array([index + kind * 64 + state * 256, look + order * 64 + emote * 256 + int(fuse >= 0.0) * 4096 + int(state == DEAD and poison) * 8192, position.x, position.z, rotation.y, patience if state == QUEUE else (timer if state == SICK else stairs)]))


func unpack(d: PackedFloat32Array, k: int) -> void:
	var a := int(d[k])
	var b := int(d[k + 1])
	if state == OFF:
		position = Vector3(d[k + 2], 0, d[k + 3])
		_last = position
	kind = (a / 64) % 4
	state = a / 256
	look = b % 64
	order = (b / 64) % 4
	emote = (b / 256) % 16
	fuse = 1.0 if (b / 4096) % 2 == 1 else -1.0
	net_position = Vector3(d[k + 2], 0, d[k + 3])
	_pace = position.distance_to(net_position) * Player.CATCH_UP
	net_yaw = d[k + 4]
	patience = d[k + 5]
	timer = d[k + 5]
	stairs = d[k + 5] if state in [WANDER, LEAVE] else 0.0
	poison = a / 256 == DEAD and b >= 8192


func follow(delta: float) -> void:
	if position.distance_squared_to(net_position) > 64.0:
		position = net_position
	position = position.move_toward(net_position, _pace * delta)
	rotation.y = lerp_angle(rotation.y, net_yaw, 1.0 - exp(-delta * 14.0))


func refresh(delta: float, server: Stall, host_side := true) -> void:
	if corpse and (not is_instance_valid(corpse) or corpse.gone()):
		corpse = null
	if corpse and state != DEAD and (host_side or corpse.age > 0.7 or not corpse.moving):  # news of a death can overtake the last update
		corpse.vanish()
		corpse = null
	visible = state != OFF
	if not visible:
		return
	_dress()
	var here := _glide.between(position, rotation.y) if host_side else transform
	if stairs > 0.0:
		var way := Town.SUBWAY_DOWN[0 if here.origin.z < 0.0 else 1]
		here.origin += way * Town.STAIRS * stairs + Vector3.DOWN * 2.7 * maxf(stairs - 0.15, 0.0)
	_seen.transform = transform.affine_inverse() * here
	var moved := Vector2(here.origin.x - _last.x, here.origin.z - _last.z).length()
	_last = here.origin
	_person.speed = lerpf(_person.speed, minf(moved / maxf(delta, 0.001), 9.0), 1.0 - exp(-delta * 12.0))
	_person.pose = Person.WALK
	match state:
		DEAD: _person.pose = Person.DEAD
		SICK: _person.pose = Person.WALK if timer > SICK_PURGE else (Person.SQUAT if int(timer / 0.9) % 2 == 0 and timer > SICK_SWELL else Person.VOMIT)
		FLEE: _person.pose = Person.SCARED
		STUN: _person.pose = Person.STUN
		EAT: _person.pose = Person.CARRY
	if kind == ZOMBIE and state != DEAD:
		_person.pose = Person.ZOMBIE_WALK
	_unseen += delta
	var eye := get_viewport().get_camera_3d()
	if eye == null or not eye.is_position_behind(here.origin + Vector3.UP) or eye.global_position.distance_squared_to(here.origin) < 64.0:
		_person.animate(_unseen)
		_unseen = 0.0
	# Swell up before bursting. What is left afterwards is a heap, not a body.
	var swell := clampf(1.0 - timer / SICK_SWELL, 0.0, 1.0) if state == SICK else 0.0
	var wobble := swell * 0.09 * sin(Time.get_ticks_msec() * 0.05)
	_person.scale = Vector3(1.0 + swell * 0.75 + wobble, 1.0 + swell * 0.12 - wobble, 1.0 + swell * 0.75 + wobble)
	_person.visible = corpse == null and not (state == DEAD and poison)
	_heap.visible = state == DEAD and poison
	# Over the head: the order while queueing, otherwise a mood.
	var waiting := state == QUEUE and server != null
	_bar.visible = waiting and patience > 0.0
	if _bar.visible:
		var left := clampf(patience / Rules.PATIENCE_FIRST, 0.03, 1.0)
		_bar.scale.x = left
		_bar.global_rotation = Vector3(0, get_viewport().get_camera_3d().global_rotation.y if get_viewport().get_camera_3d() else 0.0, 0)
		(_bar.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("tint", Color(0.9, 0.15, 0.1).lerp(Color(0.3, 0.85, 0.25), left))
	var names: Array[String] = []
	if waiting:
		for k in 2:
			if order & (1 << k):
				names.append(Rules.CHARS[server.who].tops[k])
		if names.is_empty():
			names.append("plain")
		if emote == E_ANGRY:
			names.append("angry")
	elif emote != E_NONE:
		names.append(EMOTES[emote])
	for k in 3:
		_icons[k].visible = k < names.size()
		if k < names.size():
			_icons[k].texture = Art.tex("icon_" + names[k])
			_icons[k].offset.x = (k - (names.size() - 1) / 2.0) * 50.0
	_bomb.visible = fuse >= 0.0
	_bomb.scale = Vector3.ONE * (1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.03))

