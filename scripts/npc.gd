class_name Npc
extends Node3D
## Anyone on foot who is not a player: customers, the inspector, the bomber and the risen dead.
## The host walks them around; clients only draw what the snapshot says.

enum { CUSTOMER, INSPECTOR, BOMBER, ZOMBIE }
enum { OFF, WANDER, QUEUE, EAT, FLEE, SICK, DEAD, LEAVE, HUNT, STUN, COMPLAIN }
# What an unhappy customer does about it, and how long that takes.
enum { SPIT, THROW, STOMP, KICK, RANT, FUME, SHRUG }
const GRIPE_SECONDS: Array[float] = [2.6, 2.0, 2.7, 2.0, 3.0, 3.0, 1.7]
const GRIPE_DROP: Array[float] = [0.9, 1.0, 2.1, 9.0, 0.0, 9.0, 0.0]  # when the food leaves their hands, in seconds before the end. 9: they never got any
# What was wrong with it. The words for each are under [complaints] in text.cfg.
const GRIEVANCES: Array[String] = ["raw", "burnt", "bad", "wrong", "slow", "meh"]
enum { RAW, BURNT, BAD, WRONG, SLOW, MEH }
const REMARKS := 3  # for each
const DOES := {RAW: [SPIT, STOMP], BURNT: [SPIT, THROW], BAD: [STOMP, THROW], WRONG: [RANT, THROW, STOMP], SLOW: [KICK, FUME], MEH: [SHRUG]}
# What they do besides walking about, see Life.
enum { IDLE, TALK, LAUGH, WAVE, QUARREL, HIT, FLOORED, CHEER, DANCE, SIT, PHONE, FILM, PEER }
const SICK_SECONDS := 7.5
const SICK_PURGE := 6.0  # below this it comes out of both ends
const SICK_SWELL := 1.3
const EMOTES: Array[String] = ["", "happy", "meh", "angry", "sick", "scared", "talk", "music"]
enum { E_NONE, E_HAPPY, E_MEH, E_ANGRY, E_SICK, E_SCARED, E_TALK, E_MUSIC }

var index := 0
var kind := CUSTOMER
var state := OFF
var look := 0
var hp := 30.0
var stall := -1
var order := 0  # what they want on it. Once they are eating: whose food it is
var gripe := SPIT
var grievance := -1  # what there is to complain about, once they have tasted it
var aside := Vector3.INF  # where they go to eat, out of the way of the next one
var patience := 0.0
var emote := E_NONE
var timer := 0.0
var hunger := 0.0
var pause := 0.0
var buyer := true  # ever wants anything to eat. Host only
var scene := 0  # which one of Life they are in. Host only
var act := IDLE
var filth := 0
var spoiler := -1  # who ruined what they ate. Host only
var caught := false  # it from somebody else, instead of eating it. Host only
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
var _unseen := 0.0  # how long nobody has looked: people behind the camera do not move their arms and legs, and far away they do so less often
var _glide := Glide.new()
var _seen: Node3D  # everything there is to see, drawn between two steps

var _path := PackedVector3Array()
var _step := 0
var _goal := Vector3.INF
var _repath := 0.0
var _layout := 0  # how the carts stood when the way was found
var _person: Person
var _built := ""
var _icons: Array[Sprite3D] = []
var _bar: MeshInstance3D
var _bomb: MeshInstance3D
var _heap: MeshInstance3D
var _meal: MeshInstance3D
var _phone: MeshInstance3D
var _acted := IDLE
var _sign := -1  # which icons are over their head
var _meal_of := -1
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
	_meal = Geo.put(_seen, null, Vector3(0, 1.1, -0.42))
	_phone = Geo.put(_seen, Props.mesh("phone"))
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
	spoiler = -1
	caught = false
	owner_slot = -1
	grievance = -1
	aside = Vector3.INF
	fuse = -1.0
	timer = 0.0
	shove = Vector3.ZERO
	slow = 0.0
	shrugs = 0
	grudge = 0.0
	pause = 0.0
	buyer = true
	scene = 0
	act = IDLE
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
	if _layout != town.layout:  # somebody parked a cart: does the way still lead anywhere?
		_layout = town.layout
		var from := position
		for i in range(_step, _path.size()):
			if not town.line_clear(from, _path[i], true):
				_path.clear()
				break
			from = _path[i]
	if goal.distance_to(_goal) > 0.7 and _repath <= 0.0 or _path.is_empty():
		if town.searches <= 0:  # everybody goes home at the same moment; let them set off one after the other
			return false
		town.searches -= 1
		_goal = goal
		_repath = 0.6
		_path = town.path(position, goal, true) if not town.stroll_clear(position, goal, town.crowd) else PackedVector3Array([goal])
		_step = 0
		if _path.is_empty():
			return true
	if _step >= _path.size():  # as close as it gets
		return true
	var to := _path[_step] - position
	to.y = 0
	var last := _step == _path.size() - 1
	if to.length() < (0.18 if last else 0.35):
		_step += 1
		return last
	# Others may slow them down and send them round, but never stop them.
	var way := to.normalized()
	var held_back := -push.dot(way) - speed * 0.5
	if held_back > 0.0:
		push += way * held_back
	var next := position + way * minf(speed * delta, to.length()) + push * delta
	if town.is_free(next, true) or not town.is_free(position, true):
		position = next
	else:
		position += way * minf(speed * delta, to.length())
	face(to, delta)
	return last and to.length() < 0.45


func face(direction: Vector3, delta: float) -> void:
	if Vector2(direction.x, direction.z).length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-delta * 9.0))


## Acting out what they think of the food.
func _gesture() -> void:
	var served := timer > GRIPE_DROP[gripe]
	_person.pose = Person.CARRY if served else Person.WALK
	_person.kick = 0.0
	match gripe:
		SPIT:
			if timer < 1.9 and timer > 1.2:
				_person.pose = Person.SPIT
		THROW:
			if timer < 1.15 and timer > 1.0:
				_person.swing()
		STOMP:
			if timer < 1.9:
				_person.pose = Person.RANT
				_person.kick = absf(sin((1.9 - timer) * PI / 0.45))
		KICK:
			_person.pose = Person.RANT
			_person.kick = clampf(1.0 - absf(timer - 0.9) * 4.0, 0.0, 1.0)
		RANT: _person.pose = Person.SCOLD  # one hand still has the food
		FUME: _person.pose = Person.RANT
		SHRUG: _person.pose = Person.CARRY if timer > 1.2 else Person.SHRUG


func pack_into(out: PackedFloat32Array) -> void:
	if state == OFF:
		return
	# Small whole numbers are folded together to keep each update inside one network packet.
	out.append_array(PackedFloat32Array([index + kind * 64 + state * 256, look + order * 64 + emote * 256 + int(fuse >= 0.0) * 4096 + int(state == DEAD and poison) * 8192, position.x, position.z, rotation.y, patience if state == QUEUE else (timer if state == SICK else (gripe * 10 + clampf(timer, 0.0, 9.0) if state == COMPLAIN else stairs + (act * 10 if state == WANDER else 0)))]))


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
	timer = fmod(d[k + 5], 10.0) if state == COMPLAIN else d[k + 5]
	gripe = int(d[k + 5]) / 10 if state == COMPLAIN else SPIT
	stairs = fmod(d[k + 5], 10.0) if state in [WANDER, LEAVE] else 0.0
	act = int(d[k + 5]) / 10 if state == WANDER else IDLE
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
	var doing := act if state == WANDER and kind == CUSTOMER else IDLE
	if doing != _acted:
		_acted = doing
		if doing == HIT:
			_person.swing()
	_phone.visible = doing in [PHONE, FILM]
	if _phone.visible:
		_phone.position = Vector3(0.17, 1.6, -0.06) if doing == PHONE else Vector3(0, 1.45, -0.56)
		_phone.rotation = Vector3(0.2, PI / 2, 0) if doing == PHONE else Vector3(0, 0, PI / 2)
	match state:
		WANDER: _person.pose = [Person.WALK, Person.TALK, Person.LAUGH, Person.WAVE, Person.RANT, Person.WALK, Person.DEAD, Person.CHEER, Person.DANCE, Person.SIT, Person.PHONE, Person.FILM, Person.PEER][doing]
		DEAD: _person.pose = Person.DEAD
		SICK: _person.pose = Person.WALK if timer > SICK_PURGE else (Person.SQUAT if int(timer / 0.9) % 2 == 0 and timer > SICK_SWELL else Person.VOMIT)
		FLEE: _person.pose = Person.SCARED
		STUN: _person.pose = Person.STUN
		EAT: _person.pose = Person.CARRY
		COMPLAIN: _gesture()
	if kind == ZOMBIE and state != DEAD:
		_person.pose = Person.ZOMBIE_WALK
	if state != COMPLAIN:
		_person.kick = 0.0
	_meal.visible = kind == CUSTOMER and (state == EAT or state == COMPLAIN and timer > GRIPE_DROP[gripe])
	if _meal.visible and _meal_of != order:
		_meal_of = order
		_meal.mesh = Props.mesh("dish:%d" % order)
	_unseen += delta
	var eye := get_viewport().get_camera_3d()
	var away := eye.global_position.distance_squared_to(here.origin) if eye else 0.0
	var every := 1 if away < 400.0 else (2 if away < 1000.0 else 3)  # frames
	if away < 64.0 or (Engine.get_process_frames() + index) % every == 0 and not eye.is_position_behind(here.origin + Vector3.UP):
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
		_bar.global_rotation = Vector3(0, eye.global_rotation.y if eye else 0.0, 0)
		(_bar.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("tint", Color(0.9, 0.15, 0.1).lerp(Color(0.3, 0.85, 0.25), left))
	var now := 100 + server.who * 10 + order + 4 * int(emote == E_ANGRY) if waiting else emote
	if now != _sign:
		_sign = now
		_show_signs(server if waiting else null)
	_bomb.visible = fuse >= 0.0
	_bomb.scale = Vector3.ONE * (1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.03))


func _show_signs(server: Stall) -> void:
	var names: Array[String] = []
	if server:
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

