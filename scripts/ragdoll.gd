class_name Ragdoll
extends Node3D
## One dead body: ten solid pieces held together by joints, or not held together any more.
## It tumbles until it lies still, or for as long as it is allowed to. After that it is only a picture and costs nothing.

enum { TORSO, HEAD, ARM_L, FOREARM_L, ARM_R, FOREARM_R, LEG_L, SHIN_L, LEG_R, SHIN_R, PIECES }
const GIB := 1  # in a set of cuts: nothing is left of the torso. The other bits are the pieces that came off
const PARENT: Array[int] = [-1, TORSO, TORSO, ARM_L, TORSO, ARM_R, TORSO, LEG_L, TORSO, LEG_R]
const MASS: Array[float] = [14.0, 3.5, 2.2, 1.6, 2.2, 1.6, 5.0, 3.2, 5.0, 3.2]
const THICK: Array[float] = [0.12, 0.1, 0.05, 0.042, 0.05, 0.042, 0.075, 0.055, 0.075, 0.055]
const STUMP: Array[float] = [0.0, 0.062, 0.07, 0.048, 0.07, 0.048, 0.098, 0.066, 0.098, 0.066]
const FASTEST := 17.0

var npc: Npc  # whose body this is, if it still matters to the rules
var cuts := 0
var age := 0.0
var moving := true
var left := INF  # seconds until it goes
var mess: Mess
var person: Person

var _rest: Array[Transform3D] = []
var _bodies: Array[RigidBody3D] = []
var _joints: Array[Joint3D] = []
var _was: Array[Transform3D] = []
var _now: Array[Transform3D] = []
var _stumps: Array[Array] = []  # [node, which piece it is on, where on it]
var _still := 0.0
var _bleeding := {}  # piece -> seconds
var _drip := 0.0
var _smeared := Vector3.INF
var _astray := Vector3.ZERO  # how far from where the host has it
var _sinking := 0.0


## Takes over from somebody who was standing there a moment ago.
func drop(from: Person, look: Dictionary, velocity: Vector3, cut: int) -> void:
	person = Person.new()
	add_child(person)
	person.build(look)
	person.go_limp()
	_rest = person.rest
	var standing := from.global_transform.orthonormalized()
	person.global_transform = standing
	var poses := from.piece_poses()
	for i in PIECES:
		_make_piece(i, standing)
	for i in range(1, PIECES):
		_joints.append(_make_joint(i, standing))
	# The joints remember a person standing up straight. Only then does everything move to where it really was.
	for i in PIECES:
		var place := (standing * poses[i]).orthonormalized()
		_bodies[i].global_transform = place
		_now.append(place)
	_was = _now.duplicate()
	push(velocity)
	cuts = cut & GIB  # first, or the torso would leave its cut ends hanging in the air
	for i in range(1, PIECES):
		if cut & (1 << i):
			sever(i, velocity)
	if cut & GIB:
		_bodies[TORSO].freeze = true
		person.lose_torso()
	_draw()


func _make_piece(i: int, standing: Transform3D) -> void:
	var body := RigidBody3D.new()
	body.collision_layer = 0  # nothing bumps into the dead, or notices them
	body.collision_mask = 1
	body.mass = MASS[i]
	body.linear_damp = 0.15
	body.angular_damp = 2.5
	body.physics_material_override = _skin()
	var solid := CollisionShape3D.new()
	var here := _rest[i].origin
	if i == TORSO:
		var box := BoxShape3D.new()
		var low := _rest[LEG_L].origin.y - 0.04
		var high := _rest[HEAD].origin.y - 0.05
		box.size = Vector3(maxf(_rest[ARM_R].origin.x - _rest[ARM_L].origin.x - 0.06, 0.2), high - low, 0.22)
		solid.shape = box
		solid.position = Vector3((_rest[ARM_R].origin.x + _rest[ARM_L].origin.x) / 2.0 - here.x, (low + high) / 2.0 - here.y, 0)
	elif i == HEAD:
		var ball := SphereShape3D.new()
		ball.radius = THICK[i]
		solid.shape = ball
		solid.position = Vector3(0, 0.13, 0)
	else:
		var to := Vector3(here.x, 0.03, here.z) if i in [SHIN_L, SHIN_R] else here + Vector3(0, -0.32, 0)
		if i + 1 < PIECES and PARENT[i + 1] == i:
			to = _rest[i + 1].origin
		var stick := CapsuleShape3D.new()
		stick.radius = THICK[i]
		stick.height = maxf(here.distance_to(to), THICK[i] * 2.0)
		solid.shape = stick
		solid.position = (to - here) / 2.0
		solid.basis = Basis(Quaternion(Vector3.DOWN, (to - here).normalized()))
	body.add_child(solid)
	add_child(body)
	body.global_transform = standing * _rest[i]
	_bodies.append(body)


static var _material: PhysicsMaterial
static func _skin() -> PhysicsMaterial:
	if _material == null:
		_material = PhysicsMaterial.new()
		_material.friction = 0.85
		_material.bounce = 0.12
	return _material


func _make_joint(i: int, standing: Transform3D) -> Joint3D:
	var joint: Joint3D
	if i in [FOREARM_L, FOREARM_R, SHIN_L, SHIN_R]:  # these bend one way only
		var hinge := HingeJoint3D.new()
		hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
		var arm := i in [FOREARM_L, FOREARM_R]
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -2.4 if arm else -0.05)
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, 0.05 if arm else 2.3)  # it counts the other way round
		hinge.basis = Basis(Vector3.UP, PI / 2)  # turns about its own Z, which has to be the person's X
		joint = hinge
	else:
		var cone := ConeTwistJoint3D.new()
		cone.swing_span = 0.65 if i == HEAD else (1.9 if i in [ARM_L, ARM_R] else 1.15)
		cone.twist_span = 0.5
		cone.basis = Basis(Vector3.FORWARD, PI / 2)  # its X runs along the limb
		joint = cone
	add_child(joint)
	joint.global_transform = standing * Transform3D(joint.basis, _rest[i].origin)
	joint.node_a = joint.get_path_to(_bodies[PARENT[i]])
	joint.node_b = joint.get_path_to(_bodies[i])
	return joint


## Sends every piece off, no two in quite the same way.
func push(velocity: Vector3) -> void:
	for i in PIECES:
		var wild := Vector3(randf_range(-1, 1), randf_range(-0.4, 1), randf_range(-1, 1))
		_bodies[i].linear_velocity = (velocity * randf_range(0.85, 1.1) + wild * (0.4 + velocity.length() * 0.06)).limit_length(FASTEST)
		_bodies[i].angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (0.6 + velocity.length() * 0.25)


## Off it comes, with everything that hangs on it.
func sever(i: int, velocity: Vector3) -> void:
	if i <= TORSO or i >= PIECES or cuts & (1 << i):
		return
	cuts |= 1 << i
	_joints[i - 1].queue_free()
	person.cut_off(cuts)
	var at := _bodies[i].global_position
	if not cuts & GIB:
		_add_stump(PARENT[i], _rest[i].origin - _rest[PARENT[i]].origin, STUMP[i], false)
	_add_stump(i, Vector3.ZERO, STUMP[i], true)
	_bodies[i].linear_velocity = (velocity * 0.8 + Vector3(randf_range(-2.5, 2.5), randf_range(2.0, 5.5), randf_range(-2.5, 2.5))).limit_length(FASTEST)
	_bodies[i].angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 9.0
	_bleeding[i] = randf_range(1.0, 1.8)
	_bleeding[PARENT[i]] = randf_range(1.6, 2.6)
	if mess:
		mess.fling(at, "blood", 5, velocity * 0.4 + Vector3.UP * 2.5, 2.4)


func _add_stump(piece: int, at: Vector3, size: float, upwards: bool) -> void:
	var node := Geo.put(self, Props.mesh("stump"))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up := at.normalized() if not upwards and at.length() > 0.01 else (Vector3.DOWN if piece == HEAD else Vector3.UP)
	_stumps.append([node, piece, Transform3D(Basis(Quaternion(Vector3.UP, up)).scaled(Vector3.ONE * size), at)])


## Something hit it, whether it was still moving or not.
func hit(velocity: Vector3) -> void:
	wake()
	push(velocity)


func wake() -> void:
	if moving:
		return
	moving = true
	_still = 0.0
	age = 0.0
	for i in PIECES:
		_bodies[i].process_mode = Node.PROCESS_MODE_INHERIT
		_bodies[i].freeze = i == TORSO and cuts & GIB
	set_physics_process(true)
	set_process(true)


## Is any of it up in the air? Carts and trucks drive off from under things.
func hangs() -> bool:
	var held := {}  # the piece everything else in a lump hangs on -> does something lie under it?
	var space := get_world_3d().direct_space_state
	for i in PIECES:
		if i == TORSO and cuts & GIB:
			continue
		var top := i
		while top != TORSO and not cuts & (1 << top):
			top = PARENT[top]
		if held.get(top, false):
			continue
		var at := (_now[i] * (_bodies[i].get_child(0) as Node3D).transform).origin
		held[top] = at.y < 0.45 or not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.1, 0), at + Vector3(0, -0.5, 0), 1)).is_empty()
	return held.values().has(false)


## Where the biggest part of it is.
func middle() -> Vector3:
	return _now[HEAD if cuts & GIB else TORSO].origin


func limb() -> int:
	var whole := range(1, PIECES).filter(func(i: int) -> bool: return not cuts & (1 << i))
	return whole.pick_random() if whole else -1


func _physics_process(delta: float) -> void:
	age += delta
	var fastest := 0.0
	for i in PIECES:
		_was[i] = _now[i]
		_now[i] = _bodies[i].global_transform
		if not _bodies[i].freeze:
			fastest = maxf(fastest, _bodies[i].linear_velocity.length_squared())
	_still = _still + delta if fastest < 0.09 else 0.0
	# Every computer lets it fall on its own, so nudge it to where the host has it.
	if npc and not multiplayer.is_server() and age > 0.4 and not cuts & GIB:
		var off := npc.net_position - middle()
		off.y = 0.0
		if off.length() > 0.6:
			_bodies[TORSO].apply_central_impulse(off.limit_length(2.0) * MASS[TORSO] * delta * 5.0)
	_bleed(delta)
	if _still > 0.35 or age > Rules.RAGDOLL_SECONDS or middle().y < -3.0:
		_lie_still()


func _bleed(delta: float) -> void:
	_drip -= delta
	if mess == null or _drip > 0.0:
		return
	_drip = 0.09
	for i: int in _bleeding.keys():
		_bleeding[i] -= 0.09
		if _bleeding[i] <= 0.0:
			_bleeding.erase(i)
		elif not (i == TORSO and cuts & GIB):
			mess.fling(_now[i].origin, "blood", 1, _now[i].basis.y * 2.0 + Vector3.UP * 1.5, 0.9)
	# A trail along the ground.
	var at := middle()
	if at.y < 0.45 and not cuts & GIB and (not _smeared.is_finite() or _smeared.distance_to(at) > 0.45):
		_smeared = at
		mess.splat(Vector3(at.x, 0, at.z), Vector3.UP, Mess.COLORS.blood, randf_range(0.45, 0.8))


## It has come to rest, or had its time. From here on it is scenery.
func _lie_still() -> void:
	moving = false
	for body in _bodies:
		body.freeze = true
		body.process_mode = Node.PROCESS_MODE_DISABLED  # takes it out of the physics world
	_was = _now.duplicate()
	_draw()
	set_physics_process(false)
	set_process(false)
	# It got stuck behind something here but not on the host: slide the rest of the way, or Lee would look in the wrong place.
	if npc and not multiplayer.is_server() and not cuts & GIB:
		var off := npc.net_position - middle()
		_astray = Vector3(off.x, minf(0.15 - middle().y, 0.0), off.z)
		if Vector2(off.x, off.z).length() > 0.6:
			set_process(true)
	if mess and middle().y < 0.6 and not cuts & GIB:
		mess.splat(Vector3(middle().x, 0, middle().z), Vector3.UP, Mess.COLORS.blood, randf_range(1.3, 1.9))


func _process(delta: float) -> void:
	if _sinking > 0.0:
		_sinking -= delta
		position.y -= delta * 0.5
		person.position.y -= delta * 0.5
		for s in _stumps:
			s[0].position.y -= delta * 0.5
		if _sinking <= 0.0:
			queue_free()
		return
	if not moving:
		var step := _astray.limit_length(delta * 3.0)
		_astray -= step
		for i in PIECES:
			_now[i].origin += step
		if _astray.length() < 0.01:
			set_process(false)
	_draw()


func _draw() -> void:
	var part := Engine.get_physics_interpolation_fraction() if moving else 1.0
	var places: Array[Transform3D] = []
	for i in PIECES:
		places.append(_was[i].interpolate_with(_now[i], part) if moving else _now[i])
	person.lie(places)
	for s in _stumps:
		s[0].global_transform = places[s[1]] * s[2]


## Into the ground with it.
func vanish() -> void:
	if _sinking > 0.0:
		return
	if moving:
		_lie_still()
	npc = null
	_sinking = 1.0
	set_process(true)


func gone() -> bool:
	return _sinking > 0.0
