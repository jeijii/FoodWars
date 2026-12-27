class_name Person
extends Node3D
## A jointed human, facing -Z with feet at the origin, animated in code.

const SKIN := {"pale": Color(1.0, 0.83, 0.69), "tan": Color(0.9, 0.67, 0.49), "olive": Color(0.81, 0.61, 0.43),
	"brown": Color(0.62, 0.42, 0.28), "dark": Color(0.43, 0.29, 0.2), "dead": Color(0.58, 0.69, 0.49)}
const CHARS: Array[Dictionary] = [
	{"head": "frank", "skin": "pale", "torso": "frank", "pants": "khaki", "sleeve": Color(0.78, 0.18, 0.15), "short": true, "hat": "paper", "bulk": 1.32},
	{"head": "noodle", "skin": "tan", "torso": "noodle", "pants": "black", "sleeve": Color(0.92, 0.9, 0.86), "short": true, "hat": "band", "bulk": 0.92},
	{"head": "naan", "skin": "brown", "torso": "naan", "pants": "brown", "sleeve": Color(0.28, 0.37, 0.55), "short": false, "hat": "", "bulk": 1.12},
	{"head": "fizz", "skin": "olive", "torso": "fizz", "pants": "denim", "sleeve": Color(0.81, 0.61, 0.43), "short": true, "hat": "cap", "bulk": 0.88},
]
const INSPECTOR := {"head": "inspector", "skin": "pale", "torso": "inspector", "pants": "black", "sleeve": Color(0.25, 0.26, 0.3), "short": false, "hat": "fedora", "bulk": 1.0}
const BOMBER := {"head": "bomber", "skin": "pale", "torso": "bomber", "pants": "black", "sleeve": Color(0.21, 0.19, 0.18), "short": false, "hat": "top", "bulk": 1.15}
const ZOMBIE := {"head": "zombie", "skin": "dead", "torso": "zombie", "pants": "brown", "sleeve": Color(0.42, 0.45, 0.33), "short": true, "hat": "", "bulk": 0.95}

enum { WALK, CARRY, PUSH, COOK, STUN, TIED, DEAD, VOMIT, ZOMBIE_WALK, SCARED, SQUAT, PEE, POO }

var pose := WALK
var speed := 0.0
var look_pitch := 0.0
var hand: Node3D
var _hips: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _phase := randf() * TAU
var _swing := 0.0
var _down := 0.0
var _crouch := 0.0
var _time := randf() * 10.0
var _blob: MeshInstance3D
var _parts_now := {}
var _undone := false
var _near := true

static var _meshes := {}


static func customer(id: int) -> Dictionary:
	var heads := [["a", "pale"], ["b", "dark"], ["c", "tan"], ["d", "pale"], ["e", "brown"], ["f", "olive"], ["g", "pale"]]
	var torsos := [["a", Color(0.36, 0.46, 0.57), false], ["b", Color(0.69, 0.25, 0.2), true], ["c", Color(0.85, 0.82, 0.76), true], ["d", Color(0.54, 0.49, 0.38), false],
		["e", Color(0.81, 0.67, 0.33), true], ["f", Color(0.34, 0.43, 0.29), false], ["g", Color(0.59, 0.36, 0.52), true], ["h", Color(0.89, 0.51, 0.16), false]]
	var h: Array = heads[id % heads.size()]
	var t: Array = torsos[(id * 5 + 2) % torsos.size()]
	return {"head": h[0], "skin": h[1], "torso": t[0], "sleeve": t[1], "short": t[2], "pants": ["denim", "khaki", "black", "brown"][(id * 3) % 4],
		"hat": ["", "", "", "cap", "", "sun"][id % 6], "bulk": 0.85 + 0.09 * ((id * 7) % 5)}


func build(look: Dictionary) -> void:
	for child in get_children():
		child.free()
	for list: Array in [_arms, _elbows, _legs, _knees]:
		list.clear()
	var parts := _parts(look)
	_parts_now = parts
	_undone = false
	_near = true
	_hips = _joint(self, Vector3(0, 0.94, 0))
	Geo.put(_hips, parts.torso)
	_head = _joint(_hips, Vector3(0, 0.56, -0.01))
	Geo.put(_head, parts.head)
	var bulk: float = look.bulk
	for side: float in [-1.0, 1.0]:
		var arm := _joint(_hips, Vector3(side * (0.135 + 0.075 * bulk), 0.45, 0))
		Geo.put(arm, parts.upper_arm)
		var elbow := _joint(arm, Vector3(0, -0.29, 0))
		Geo.put(elbow, parts.lower_arm)
		_arms.append(arm)
		_elbows.append(elbow)
		var leg := _joint(self, Vector3(side * 0.095 * lerpf(1.0, bulk, 0.5), 0.92, 0))
		Geo.put(leg, parts.upper_leg)
		var knee := _joint(leg, Vector3(0, -0.44, 0))
		Geo.put(knee, parts.lower_leg)
		_legs.append(leg)
		_knees.append(knee)
	hand = _joint(_elbows[1], Vector3(0, -0.3, -0.02))
	var plane := QuadMesh.new()
	plane.size = Vector2(1.1, 1.1)
	plane.orientation = PlaneMesh.FACE_Y
	plane.material = Art.sprite("blob")
	_blob = Geo.put(self, plane, Vector3(0, 0.03, 0))
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = pos
	parent.add_child(node)
	return node


static func _parts(look: Dictionary) -> Dictionary:
	var key := str(look)
	if _meshes.has(key):
		return _meshes[key]
	var skin: Color = SKIN[look.skin]
	var b: float = look.bulk
	var belly := maxf(b - 1.0, 0.0)
	var pants: String = "pants_" + look.pants
	var g := Geo.new()
	g.soft = true
	g.loft("torso_" + look.torso, [[-0.1, 0.178 * b, 0.125 * b], [0.02, 0.17 * b + belly * 0.12, 0.12 * b + belly * 0.22, -belly * 0.12], [0.17, 0.165 * b + belly * 0.1, 0.12 * b + belly * 0.2, -belly * 0.12],
		[0.33, 0.2 * b, 0.135 * b, -0.01], [0.44, 0.2 * b, 0.118 * b], [0.5, 0.14 * b, 0.09 * b], [0.545, 0.06, 0.06]], 10)
	g.loft("skin", [[0.5, 0.062, 0.066], [0.62, 0.056, 0.062]], 8, Vector3.ZERO, skin.darkened(0.1))
	var torso := g.build()
	g = Geo.new()
	g.soft = true
	# Chin, jaw, cheeks, brow, crown.
	g.loft("head_" + look.head, [[-0.005, 0.045, 0.05, -0.035], [0.03, 0.07, 0.085, -0.02], [0.1, 0.089, 0.108, -0.005], [0.17, 0.095, 0.112], [0.23, 0.09, 0.108, 0.004], [0.275, 0.062, 0.078, 0.008], [0.29, 0.01, 0.015, 0.008]], 10)
	g.loft("skin", [[-0.03, 0.004, 0.004, 0.004], [-0.022, 0.017, 0.015], [-0.006, 0.016, 0.018], [0.02, 0.009, 0.013, 0.006], [0.036, 0.006, 0.006, 0.01]], 5, Vector3(0, 0.118, -0.114), skin, Vector2(0.4, 0.4), Vector3(0.12, 0, 0))
	for s: float in [-1.0, 1.0]:
		g.ball("skin", Vector3(0.012, 0.031, 0.02), Vector3(s * 0.096, 0.135, 0.005), skin.darkened(0.06), 5)
	match look.hat:
		"paper":
			g.box("stripes", Vector3(0.19, 0.1, 0.27), Vector3(0, 0.3, 0), Color(1.0, 0.95, 0.9), 4.0, Vector3.ZERO, Vector2(0.55, 1.05))
			g.box("cloth", Vector3(0.2, 0.035, 0.28), Vector3(0, 0.25, 0), Color(0.8, 0.2, 0.16))
		"band":
			g.loft("cloth", [[0.185, 0.102, 0.12], [0.235, 0.1, 0.118]], 10, Vector3.ZERO, Color(0.78, 0.16, 0.14), Vector2(3, 1), Vector3.ZERO, false)
			g.box("cloth", Vector3(0.035, 0.16, 0.01), Vector3(0.02, 0.14, 0.135), Color(0.78, 0.16, 0.14), 2.0, Vector3(-0.3, 0, 0.2))
			g.box("cloth", Vector3(0.035, 0.13, 0.01), Vector3(-0.025, 0.15, 0.135), Color(0.7, 0.14, 0.12), 2.0, Vector3(-0.35, 0, -0.25))
		"cap":
			g.loft("cloth", [[0.2, 0.104, 0.122], [0.27, 0.092, 0.108], [0.31, 0.02, 0.02]], 10, Vector3.ZERO, Color(0.2, 0.4, 0.75))
			g.box("cloth", Vector3(0.15, 0.015, 0.12), Vector3(0, 0.21, 0.16), Color(0.9, 0.35, 0.2), 2.0, Vector3(-0.15, 0, 0))
		"fedora", "top":
			var tall := 0.1 if look.hat == "fedora" else 0.22
			g.cylinder("cloth", 0.19, 0.014, Vector3(0, 0.235, 0), Color(0.22, 0.2, 0.2), 10)
			g.cylinder("cloth", 0.108, tall, Vector3(0, 0.235 + tall / 2, 0), Color(0.24, 0.22, 0.22), 10, 0.098)
			g.cylinder("cloth", 0.111, 0.03, Vector3(0, 0.255, 0), Color(0.55, 0.12, 0.12), 10)
		"sun":
			g.cylinder("wood", 0.21, 0.012, Vector3(0, 0.225, 0), Color(1.25, 1.1, 0.75), 10)
			g.cylinder("wood", 0.105, 0.09, Vector3(0, 0.27, 0), Color(1.25, 1.1, 0.75), 10, 0.08)
	var head := g.build()
	var sleeve: Color = look.sleeve
	var fat := lerpf(1.0, b, 0.6)
	g = Geo.new()
	g.soft = true
	g.loft("cloth", [[-0.3, 0.044 * fat, 0.046 * fat], [-0.14, 0.054 * fat, 0.058 * fat], [-0.02, 0.061 * fat, 0.066 * fat], [0.03, 0.045 * fat, 0.052 * fat], [0.052, 0.012, 0.02]], 7, Vector3.ZERO, sleeve)
	var upper_arm := g.build()
	g = Geo.new()
	g.soft = true
	g.loft("skin" if look.short else "cloth", [[-0.24, 0.03 * fat, 0.032 * fat], [-0.08, 0.046 * fat, 0.046 * fat], [0.02, 0.043 * fat, 0.045 * fat]], 7, Vector3.ZERO, skin if look.short else sleeve.darkened(0.08))
	g.ball("skin", Vector3(0.022, 0.05, 0.04), Vector3(0, -0.275, 0), skin, 5)
	for i in 4:
		g.capsule("skin", 0.0105, 0.075, Vector3(0, -0.335 + 0.006 * absf(i - 1.4), -0.028 + 0.019 * i), skin, Vector3(0.06 * (i - 1.5), 0, 0.12))
	g.capsule("skin", 0.012, 0.06, Vector3(0, -0.285, -0.048), skin, Vector3(0.6, 0, 0))
	var lower_arm := g.build()
	g = Geo.new()
	g.soft = true
	g.loft(pants, [[-0.46, 0.058, 0.062], [-0.2, 0.074 * fat, 0.08 * fat], [0.02, 0.084 * fat, 0.094 * fat]], 7)
	var upper_leg := g.build()
	g = Geo.new()
	g.soft = true
	g.loft(pants, [[-0.42, 0.05, 0.056], [-0.16, 0.06, 0.068, 0.01], [0.02, 0.058, 0.062]], 7)
	g.loft("rubber", [[-0.475, 0.05, 0.13, -0.045], [-0.45, 0.054, 0.134, -0.045], [-0.425, 0.048, 0.115, -0.035], [-0.4, 0.045, 0.07, 0.0], [-0.36, 0.05, 0.056, 0.004]], 7, Vector3.ZERO, Color(1.35, 1.0, 0.85))
	g.box("grain", Vector3(0.1, 0.022, 0.26), Vector3(0, -0.473, -0.045), Color(0.12, 0.1, 0.1), 2.0)
	var lower_leg := g.build()
	var boot := [[-0.475, 0.05, 0.13, -0.045], [-0.45, 0.054, 0.134, -0.045], [-0.425, 0.048, 0.115, -0.035], [-0.4, 0.045, 0.07, 0.0], [-0.36, 0.05, 0.056, 0.004]]
	g = Geo.new()
	g.soft = true
	g.loft("skin", [[-0.46, 0.05, 0.054], [-0.2, 0.066 * fat, 0.07 * fat], [0.02, 0.078 * fat, 0.088 * fat]], 7, Vector3.ZERO, skin)
	g.loft("boxers", [[-0.25, 0.094 * fat, 0.1 * fat], [-0.12, 0.09 * fat, 0.1 * fat], [0.0, 0.095 * fat, 0.108 * fat], [0.06, 0.08 * fat, 0.09 * fat]], 7, Vector3.ZERO, Color.WHITE, Vector2(2, 1))
	var bare_upper := g.build()
	g = Geo.new()
	g.soft = true
	g.loft("skin", [[-0.42, 0.036, 0.04], [-0.16, 0.052, 0.06, 0.01], [0.02, 0.05, 0.054]], 7, Vector3.ZERO, skin)
	g.loft(pants, [[-0.43, 0.075, 0.09], [-0.4, 0.098, 0.115], [-0.36, 0.08, 0.095], [-0.32, 0.1, 0.112], [-0.28, 0.076, 0.085], [-0.265, 0.05, 0.055]], 8, Vector3.ZERO, Color.WHITE, Vector2(1, 0.4))
	g.loft("rubber", boot, 7, Vector3.ZERO, Color(1.35, 1.0, 0.85))
	var bare_lower := g.build()
	_meshes[key] = {"bare_upper": bare_upper, "bare_lower": bare_lower, "torso": torso, "head": head, "upper_arm": upper_arm, "lower_arm": lower_arm, "upper_leg": upper_leg, "lower_leg": lower_leg}
	return _meshes[key]


## Far away people keep only their painted blob for a shadow.
func set_detail(near: bool) -> void:
	if near != _near:
		_near = near
		for node in find_children("*", "GeometryInstance3D", true, false):
			if node != _blob:
				(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Trousers round the ankles, or back up.
func drop_trousers(down: bool) -> void:
	if down == _undone:
		return
	_undone = down
	for i in 2:
		(_legs[i].get_child(0) as MeshInstance3D).mesh = _parts_now.bare_upper if down else _parts_now.upper_leg
		(_knees[i].get_child(0) as MeshInstance3D).mesh = _parts_now.bare_lower if down else _parts_now.lower_leg


func hips() -> Vector3:
	return _hips.global_position


func swing() -> void:
	_swing = 1.0


func animate(delta: float) -> void:
	if _hips == null:
		return
	var eye := get_viewport().get_camera_3d()
	if eye:
		set_detail(eye.global_position.distance_squared_to(global_position) < 324.0)
	_time += delta
	_phase += delta * speed * 2.9
	_swing = maxf(_swing - delta * 3.2, 0.0)
	var amount := clampf(speed / 4.0, 0.0, 1.0)
	var s := sin(_phase)
	var arm_l := Vector3(s * 0.75 * amount, 0, -0.09)
	var arm_r := Vector3(-s * 0.75 * amount, 0, 0.09)
	var elbow_l := 0.18 + 0.5 * amount
	var elbow_r := elbow_l
	var lean := -0.1 * amount
	var twist := s * 0.12 * amount
	var tremble := 0.0
	match pose:
		CARRY:
			arm_l = Vector3(0.75, 0, 0.12); arm_r = Vector3(0.75, 0, -0.12); elbow_l = 0.85; elbow_r = 0.85; lean = 0.08; twist = 0.0
		PUSH:
			arm_l = Vector3(1.05, 0, 0); arm_r = Vector3(1.05, 0, 0); elbow_l = 0.35; elbow_r = 0.35; lean = -0.28; twist = 0.0
		COOK:
			arm_l = Vector3(0.7 + sin(_time * 5.0) * 0.12, 0, 0.1); arm_r = Vector3(0.75 + sin(_time * 7.0) * 0.18, 0, -0.1); elbow_l = 0.7; elbow_r = 0.75; lean = -0.12
		STUN:
			arm_l = Vector3(0.2, 0, -0.3); arm_r = Vector3(0.2, 0, 0.3); lean = -0.35; tremble = 0.12
		TIED:
			arm_l = Vector3(0, 0, 0.14); arm_r = Vector3(0, 0, -0.14); elbow_l = 0.1; elbow_r = 0.1; tremble = 0.08
		VOMIT:
			arm_l = Vector3(0.7, 0, 0.35); arm_r = Vector3(0.7, 0, -0.35); elbow_l = 1.4; elbow_r = 1.4; lean = -0.8 + sin(_time * 9.0) * 0.12
		SQUAT:
			arm_l = Vector3(0.9, 0, 0.3); arm_r = Vector3(0.9, 0, -0.3); elbow_l = 1.2; elbow_r = 1.2; lean = -0.55; tremble = 0.05
		PEE:  # hands busy, hips forward, and a shake to finish (see Relief)
			arm_l = Vector3(-0.05, 0, 0.36); arm_r = Vector3(-0.05, 0, -0.36); elbow_l = 0.85; elbow_r = 0.85; lean = 0.13 + sin(_time * 1.7) * 0.03; twist = sin(_time * 2.3) * 0.12
		POO:
			var push := maxf(sin(_time * 3.4), 0.0)
			arm_l = Vector3(0.75, 0, 0.12); arm_r = Vector3(0.75, 0, -0.12); elbow_l = 1.35; elbow_r = 1.35; lean = -0.5 - 0.14 * push; tremble = 0.012 + 0.045 * push
		ZOMBIE_WALK:
			arm_l = Vector3(1.45 + sin(_time * 2.0) * 0.1, 0, 0); arm_r = Vector3(1.3 + cos(_time * 2.3) * 0.1, 0, 0); elbow_l = 0.1; elbow_r = 0.25; twist = s * 0.3
		SCARED:
			arm_l = Vector3(2.7 + sin(_time * 14.0) * 0.3, 0, -0.25); arm_r = Vector3(2.7 + cos(_time * 14.0) * 0.3, 0, 0.25); elbow_l = 0.4; elbow_r = 0.4
	if _swing > 0.0 and pose != DEAD:
		var k := sin(_swing * PI)
		arm_r = Vector3(2.3 * _swing + 0.3, 0, -0.5 * k)
		elbow_r = 0.2 + 0.6 * _swing
		twist += 0.5 * k
	var blend := 1.0 - exp(-delta * 16.0)
	_arms[0].rotation = _arms[0].rotation.lerp(arm_l, blend)
	_arms[1].rotation = _arms[1].rotation.lerp(arm_r, blend)
	_elbows[0].rotation.x = lerpf(_elbows[0].rotation.x, elbow_l, blend)
	_elbows[1].rotation.x = lerpf(_elbows[1].rotation.x, elbow_r, blend)
	for i in 2:
		var side := s if i == 1 else -s
		_legs[i].rotation.x = side * 0.62 * amount
		_knees[i].rotation.x = -maxf(cos(_phase + (0.0 if i == 1 else PI)), 0.0) * 1.0 * amount - 0.04
	_crouch = lerpf(_crouch, 1.0 if pose in [SQUAT, POO] else 0.0, blend * 0.6)
	if _crouch > 0.01:
		for i in 2:
			_legs[i].rotation.x = lerpf(_legs[i].rotation.x, 1.15, _crouch)
			_knees[i].rotation.x = lerpf(_knees[i].rotation.x, -1.75, _crouch)
			_legs[i].position.y = 0.92 - 0.34 * _crouch
	_hips.rotation.x = lerpf(_hips.rotation.x, lean, blend)
	_hips.rotation.y = twist
	_hips.rotation.z = sin(_time * 22.0) * tremble
	_hips.position.y = 0.94 + absf(s) * 0.035 * amount + sin(_time * 1.8) * 0.006 - 0.34 * _crouch
	_head.rotation.x = clampf(look_pitch * 0.6, -0.7, 0.7) - _hips.rotation.x * 0.6
	_head.rotation.y = sin(_time * 0.7) * 0.18 * (1.0 - amount)
	# Falling over: tip the whole body backwards onto the ground.
	_down = move_toward(_down, 1.0 if pose == DEAD else 0.0, delta * (2.6 if pose == DEAD else 6.0))
	var fall := _down * _down
	rotation.x = fall * PI / 2 * 0.97
	position.y = fall * 0.13
	_blob.visible = _down < 0.05
	if pose == DEAD:
		_arms[0].rotation = Vector3(0.5, 0, -1.2 * fall)
		_arms[1].rotation = Vector3(-0.2, 0, 1.4 * fall)
		_legs[0].rotation.x = 0.25 * fall
