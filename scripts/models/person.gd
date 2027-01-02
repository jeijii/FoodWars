class_name Person
extends Node3D
## A jointed human, facing -Z with feet at the origin, animated in code.
## Players, the inspector and the bomber are built out of shapes. Customers are real models from assets/people
## (made by tools/make_assets/make_people.gd), whose bones follow the same joints.

const SKIN := {"pale": Color(1.0, 0.83, 0.69), "tan": Color(0.9, 0.67, 0.49), "olive": Color(0.81, 0.61, 0.43),
	"brown": Color(0.62, 0.42, 0.28), "dark": Color(0.43, 0.29, 0.2), "dead": Color(0.58, 0.69, 0.49)}
const CHARS: Array[Dictionary] = [
	{"head": "frank", "skin": "pale", "torso": "frank", "pants": "khaki", "sleeve": Color(0.78, 0.18, 0.15), "short": true, "hat": "paper", "bulk": 1.32},
	{"head": "noodle", "skin": "tan", "torso": "noodle", "pants": "black", "sleeve": Color(0.92, 0.9, 0.86), "short": true, "hat": "band", "bulk": 0.92},
	{"head": "naan", "skin": "brown", "torso": "naan", "pants": "brown", "sleeve": Color(0.28, 0.37, 0.55), "short": false, "hat": "", "bulk": 1.12},
	{"head": "tito", "skin": "olive", "torso": "tito", "pants": "denim", "sleeve": Color(0.1, 0.42, 0.24), "short": true, "hat": "cap", "bulk": 1.02},
]
const INSPECTOR := {"head": "inspector", "skin": "pale", "torso": "inspector", "pants": "black", "sleeve": Color(0.25, 0.26, 0.3), "short": false, "hat": "fedora", "bulk": 1.0}
const BOMBER := {"head": "bomber", "skin": "pale", "torso": "bomber", "pants": "black", "sleeve": Color(0.21, 0.19, 0.18), "short": false, "hat": "top", "bulk": 1.15}
const MEN := 17
const WOMEN := 19
const LOOKS := MEN + WOMEN
## The bones of a customer, in the order they are in the file. Legs are not attached to the hips, as on everyone else.
const BONES: Array[String] = ["hips", "chest", "head", "arm_l", "elbow_l", "arm_r", "elbow_r", "leg_l", "knee_l", "foot_l", "leg_r", "knee_r", "foot_r"]
## Which of those carries each piece of a Ragdoll.
const PIECE_BONES: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 10, 11]
const ROT := Color(0.78, 1.0, 0.62)  # the risen dead

enum { WALK, CARRY, PUSH, COOK, STUN, TIED, DEAD, VOMIT, ZOMBIE_WALK, SCARED, SQUAT, PEE, POO, DUCK, RANT, SCOLD, SPIT, SHRUG,
	TALK, LAUGH, WAVE, CHEER, DANCE, SIT, PHONE, FILM, PEER }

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
var _sat := 0.0
var _time := randf() * 10.0
var _blob: MeshInstance3D
var _parts_now := {}
var kick := 0.0  # how high the right foot is, for stamping and kicking
var _undone := false
var _near := true
var _no_torso := false
var _joints := PackedVector3Array()  # customers only: where the bones start
var _frame: Node3D  # customers only: holds the joints outside the scene, where nothing has to keep track of them
var rest: Array[Transform3D] = []  # the ten pieces of a Ragdoll, standing up straight
var _flesh: MeshInstance3D  # customers only
var _line := -1  # customers only: whose bones these are in the crowd

static var _meshes := {}
## Bones of every customer, sent to the graphics card in one go. Godot's own skeletons cost several times as much here.
const CROWD := 128
static var _crowd := PackedFloat32Array()
static var _crowd_picture: ImageTexture
static var _crowd_moved := false
static var _lines: Array[int] = []  # the free ones


## Which of the recorded people speaks for them, and how many semitones higher or lower.
const CHAR_VOICES: Array[Array] = [["m1", -2.5], ["m2", -0.5], ["m1", 0.5], ["m2", 2.0]]


static func voice(id: int) -> Array:
	id %= LOOKS
	return [("m" if id < MEN else "f") + str(1 + id % 2), (id * 7 % 9 - 4) * 0.5]


static func customer(id: int, risen := false) -> Dictionary:
	id %= LOOKS
	return {"head": "man_%02d" % (id + 1) if id < MEN else "woman_%02d" % (id - MEN + 1), "body": true, "risen": risen}


func build(look: Dictionary) -> void:
	for child in get_children():
		child.free()
	for list: Array in [_arms, _elbows, _legs, _knees]:
		list.clear()
	var parts := _parts(look)
	_parts_now = parts
	_undone = false
	_near = true
	_joints = PackedVector3Array()
	if _frame:
		_frame.free()
	_frame = Node3D.new() if look.has("body") else null
	var root: Node3D = _frame if _frame else self
	_hips = _joint(root, Vector3(0, 0.94, 0))
	var real: bool = look.has("body")
	if not real:
		Geo.put(_hips, parts.torso)
	_head = _joint(_hips, Vector3(0, 0.56, -0.01))
	if not real:
		Geo.put(_head, parts.head)
	var bulk: float = look.get("bulk", 1.0)
	for side: float in [-1.0, 1.0]:
		var arm := _joint(_hips, Vector3(side * (0.135 + 0.075 * bulk), 0.45, 0))
		var elbow := _joint(arm, Vector3(0, -0.29, 0))
		_arms.append(arm)
		_elbows.append(elbow)
		var leg := _joint(root, Vector3(side * 0.095 * lerpf(1.0, bulk, 0.5), 0.92, 0))
		var knee := _joint(leg, Vector3(0, -0.44, 0))
		_legs.append(leg)
		_knees.append(knee)
		if not real:  # first, before the next joint: see drop_trousers
			for pair: Array in [[arm, parts.upper_arm], [elbow, parts.lower_arm if side > 0.0 else parts.lower_arm_l], [leg, parts.upper_leg], [knee, parts.lower_leg]]:
				pair[0].move_child(Geo.put(pair[0], pair[1]), 0)
	if real:
		_flesh_out(parts.body)
	hand = _joint(_elbows[1], Vector3(0, -0.3, -0.02))
	var plane := QuadMesh.new()
	plane.size = Vector2(1.1, 1.1)
	plane.orientation = PlaneMesh.FACE_Y
	plane.material = Art.sprite("blob")
	_blob = Geo.put(self, plane, Vector3(0, 0.03, 0))
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rest.clear()
	if real:
		for bone in PIECE_BONES:
			rest.append(Transform3D(Basis.IDENTITY, _joints[bone]))
	else:
		for node in _pieces():
			var at := node.position
			var up := node.get_parent()
			while up != self:
				at += (up as Node3D).position
				up = up.get_parent()
			rest.append(Transform3D(Basis.IDENTITY, at))


func _pieces() -> Array[Node3D]:
	return [_hips, _head, _arms[0], _elbows[0], _arms[1], _elbows[1], _legs[0], _knees[0], _legs[1], _knees[1]]


## Where those pieces are right now, seen from the person.
func piece_poses() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if _joints:
		for bone in PIECE_BONES:
			out.append(_bone(bone))
	else:
		for node in _pieces():
			var at := node.transform
			var up := node.get_parent()
			while up != self:
				at = (up as Node3D).transform * at
				up = up.get_parent()
			out.append(at)
	return out


## From here on a Ragdoll decides where everything is.
func go_limp() -> void:
	_blob.visible = false
	if _flesh:
		_flesh.set_instance_shader_parameter("cut", 0.0)


## Puts all pieces somewhere in the world.
func lie(places: Array[Transform3D]) -> void:
	if not _joints:
		var nodes := _pieces()
		for i in nodes.size():
			nodes[i].global_transform = places[i]
		return
	# The whole model hangs on this node, so keep it close, and tell Godot how far the pieces have strayed.
	global_transform = Transform3D(Basis.IDENTITY, places[0].origin)
	var far := 0.0
	for i in places.size():
		var t := places[i]
		t.origin -= places[0].origin
		far = maxf(far, t.origin.length())
		if i == 0 and _no_torso:
			t.basis = Basis.from_scale(Vector3.ZERO)
		_send(PIECE_BONES[i], t)
		if i == 0:
			_send(0, t * Transform3D(Basis.IDENTITY, _joints[0] - _joints[1]))
		elif i == 7 or i == 9:
			var foot := PIECE_BONES[i] + 1
			_send(foot, t * Transform3D(Basis.IDENTITY, _joints[foot] - _joints[foot - 1]))
	_flesh.extra_cull_margin = far + 0.6
	_crowd_moved = true


## The pieces that came off, as bits.
func cut_off(cuts: int) -> void:
	if _flesh:
		var bones := 0
		for i in range(1, PIECE_BONES.size()):
			if cuts & (1 << i):
				bones |= 1 << PIECE_BONES[i]
		_flesh.set_instance_shader_parameter("cut", float(bones))


func lose_torso() -> void:
	_no_torso = true
	if not _joints:
		(_hips.get_child(0) as MeshInstance3D).visible = false


func check_detail() -> void:
	var eye := get_viewport().get_camera_3d()
	if eye:
		set_detail(eye.global_position.distance_squared_to(_hips.global_position if _hips.is_inside_tree() else global_position) < (400.0 if _near else 324.0))


static func crowd() -> ImageTexture:
	if _crowd_picture == null:
		_crowd.resize(CROWD * BONES.size() * 12)
		_crowd_picture = ImageTexture.create_from_image(_crowd_image())
		_lines.assign(range(CROWD - 1, -1, -1))
		RenderingServer.frame_pre_draw.connect(func() -> void:
			if _crowd_moved:
				_crowd_moved = false
				_crowd_picture.update(_crowd_image()))
	return _crowd_picture


static func _crowd_image() -> Image:
	return Image.create_from_data(BONES.size() * 3, CROWD, false, Image.FORMAT_RGBAF, _crowd.to_byte_array())


func _flesh_out(mesh: Mesh) -> void:
	crowd()
	_joints = mesh.get_meta("joints")
	if _line < 0:
		if _lines.is_empty():
			push_warning("More customers than there is room for")
		else:
			_line = _lines.pop_back()
	var body := Geo.put(self, mesh)
	body.set_instance_shader_parameter("line", float(maxi(_line, 0)))
	body.extra_cull_margin = 0.6  # arms in the air
	_flesh = body
	_follow_joints()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _line >= 0:
			_lines.append(_line)
		if is_instance_valid(_frame):
			_frame.free()


## Bends the bones of a customer the way the joints are bent.
func _follow_joints() -> void:
	var size := _joints[0].y / 0.94
	var lean := _hips.basis
	var hips := Transform3D(Basis(Quaternion.IDENTITY.slerp(_hips.quaternion, 0.4)), _joints[0] + Vector3(0, (_hips.position.y - 0.94) * size, 0))  # the back bends, not just the hips
	var chest := Transform3D(lean, hips * (_joints[1] - _joints[0]))
	_send(0, hips)
	_send(1, chest)
	_send(2, chest * Transform3D(_head.basis, _joints[2] - _joints[1]))
	for i in 2:
		var arm := chest * Transform3D(_arms[i].basis, _joints[3 + i * 2] - _joints[1])
		_send(3 + i * 2, arm)
		_send(4 + i * 2, arm * Transform3D(_elbows[i].basis, _joints[4 + i * 2] - _joints[3 + i * 2]))
		var k := 7 + i * 3
		var leg := Transform3D(_legs[i].basis, _joints[k] + Vector3(0, (_legs[i].position.y - 0.92) * size, 0))
		var shin := leg * Transform3D(_knees[i].basis, _joints[k + 1] - _joints[k])
		_send(k, leg)
		_send(k + 1, shin)
		_send(k + 2, shin * Transform3D(Basis(Vector3.RIGHT, clampf(-_legs[i].rotation.x - _knees[i].rotation.x, -0.35, 0.65)), _joints[k + 2] - _joints[k + 1]))
	_crowd_moved = true


func _send(bone: int, t: Transform3D) -> void:
	var i := (maxi(_line, 0) * BONES.size() + bone) * 12
	var b := t.basis
	var o := t.origin - b * _joints[bone]
	_crowd[i] = b.x.x; _crowd[i + 1] = b.y.x; _crowd[i + 2] = b.z.x; _crowd[i + 3] = o.x
	_crowd[i + 4] = b.x.y; _crowd[i + 5] = b.y.y; _crowd[i + 6] = b.z.y; _crowd[i + 7] = o.y
	_crowd[i + 8] = b.x.z; _crowd[i + 9] = b.y.z; _crowd[i + 10] = b.z.z; _crowd[i + 11] = o.z


func _bone(bone: int) -> Transform3D:
	var i := (maxi(_line, 0) * BONES.size() + bone) * 12
	var c := _crowd
	var b := Basis(Vector3(c[i], c[i + 4], c[i + 8]), Vector3(c[i + 1], c[i + 5], c[i + 9]), Vector3(c[i + 2], c[i + 6], c[i + 10]))
	return Transform3D(b, Vector3(c[i + 3], c[i + 7], c[i + 11]) + b * _joints[bone])


static func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = pos
	parent.add_child(node)
	return node


static func _parts(look: Dictionary) -> Dictionary:
	var key := str(look)
	if _meshes.has(key):
		return _meshes[key]
	if look.has("body"):
		_meshes[key] = {"body": _body(look)}
		return _meshes[key]
	var skin: Color = SKIN[look.skin]
	var b: float = look.bulk
	var belly := maxf(b - 1.0, 0.0)
	var pants: String = "pants_" + look.pants
	var who: String = "person_" + look.head
	var g := Geo.new()
	g.asset = who; g.crease = 1.0; g.boxy = 0.45
	g.loft("torso_" + look.torso, [[-0.1, 0.178 * b, 0.125 * b], [0.02, 0.17 * b + belly * 0.12, 0.12 * b + belly * 0.22, -belly * 0.12], [0.17, 0.165 * b + belly * 0.1, 0.12 * b + belly * 0.2, -belly * 0.12],
		[0.33, 0.2 * b, 0.135 * b, -0.01], [0.44, 0.2 * b, 0.118 * b], [0.5, 0.14 * b, 0.09 * b], [0.545, 0.06, 0.06]], 8)
	g.loft("skin", [[0.5, 0.062, 0.066], [0.62, 0.056, 0.062]], 8, Vector3.ZERO, skin.darkened(0.1))
	var torso := g.build()
	g = Geo.new()
	g.asset = who; g.crease = 1.0; g.boxy = 0.45
	# Chin, jaw, cheeks, brow, crown.
	g.loft("head_" + look.head, [[-0.005, 0.045, 0.05, -0.035], [0.03, 0.07, 0.085, -0.02], [0.1, 0.089, 0.108, -0.005], [0.17, 0.095, 0.112], [0.23, 0.09, 0.108, 0.004], [0.275, 0.062, 0.078, 0.008], [0.285, 0.04, 0.05, 0.008]], 12)
	g.loft("skin", [[-0.03, 0.004, 0.004, 0.004], [-0.022, 0.017, 0.015], [-0.006, 0.016, 0.018], [0.02, 0.009, 0.013, 0.006], [0.036, 0.006, 0.006, 0.01]], 5, Vector3(0, 0.118, -0.114), skin, Vector2(0.4, 0.4), Vector3(0.12, 0, 0))
	for s: float in [-1.0, 1.0]:
		g.box("skin", Vector3(0.018, 0.06, 0.036), Vector3(s * 0.1, 0.135, 0.005), skin.darkened(0.06), 4.0, Vector3(0, s * 0.35, 0), Vector2(1.0, 1.25))
	match look.hat:
		"paper":
			g.box("stripes", Vector3(0.19, 0.1, 0.27), Vector3(0, 0.3, 0), Color(1.0, 0.95, 0.9), 4.0, Vector3.ZERO, Vector2(0.55, 1.05))
			g.box("cloth", Vector3(0.2, 0.035, 0.28), Vector3(0, 0.25, 0), Color(0.8, 0.2, 0.16))
		"band":
			g.loft("cloth", [[0.185, 0.102, 0.12], [0.235, 0.1, 0.118]], 10, Vector3.ZERO, Color(0.78, 0.16, 0.14), Vector2(3, 1), Vector3.ZERO, false)
			g.box("cloth", Vector3(0.035, 0.16, 0.01), Vector3(0.02, 0.14, 0.135), Color(0.78, 0.16, 0.14), 2.0, Vector3(-0.3, 0, 0.2))
			g.box("cloth", Vector3(0.035, 0.13, 0.01), Vector3(-0.025, 0.15, 0.135), Color(0.7, 0.14, 0.12), 2.0, Vector3(-0.35, 0, -0.25))
		"cap":
			g.loft("cloth", [[0.2, 0.104, 0.122], [0.27, 0.092, 0.108], [0.31, 0.02, 0.02]], 10, Vector3.ZERO, Color(0.8, 0.14, 0.1))
			g.box("cloth", Vector3(0.15, 0.015, 0.12), Vector3(0, 0.21, 0.16), Color(1.0, 0.94, 0.84), 2.0, Vector3(-0.15, 0, 0))
		"fedora", "top":
			var tall := 0.1 if look.hat == "fedora" else 0.22
			g.cylinder("cloth", 0.19, 0.014, Vector3(0, 0.235, 0), Color(0.22, 0.2, 0.2), 10)
			g.cylinder("cloth", 0.108, tall, Vector3(0, 0.235 + tall / 2, 0), Color(0.24, 0.22, 0.22), 8, 0.098)
			g.cylinder("cloth", 0.111, 0.03, Vector3(0, 0.255, 0), Color(0.55, 0.12, 0.12), 10)
	var head := g.build()
	var sleeve: Color = look.sleeve
	var fat := lerpf(1.0, b, 0.6)
	g = Geo.new()
	g.asset = who; g.crease = 1.0; g.boxy = 0.45
	g.loft("cloth", [[-0.3, 0.044 * fat, 0.046 * fat], [-0.14, 0.054 * fat, 0.058 * fat], [-0.02, 0.061 * fat, 0.066 * fat], [0.03, 0.045 * fat, 0.052 * fat], [0.052, 0.012, 0.02]], 8, Vector3.ZERO, sleeve)
	var upper_arm := g.build()
	var forearms: Array[ArrayMesh] = []
	for side: float in [-1.0, 1.0]:
		g = Geo.new()
		g.asset = who; g.crease = 1.0; g.boxy = 0.45
		g.loft("skin" if look.short else "cloth", [[-0.215, 0.027 * fat, 0.031 * fat], [-0.08, 0.046 * fat, 0.046 * fat], [0.02, 0.043 * fat, 0.045 * fat]], 8, Vector3.ZERO, skin if look.short else sleeve.darkened(0.08))
		# The right hand is round whatever it holds, the left one hangs half open.
		g.xf = Transform3D(Hands.hung() * Basis.from_scale(Vector3(side, 1, 1)), Vector3(-0.012 * side, -0.3, -0.02))
		Hands.add(g, skin, Hands.FIST if side > 0.0 else Hands.CAN, 1.0, 0.0, false)
		forearms.append(g.build())
	g = Geo.new()
	g.asset = who; g.crease = 1.0; g.boxy = 0.45
	g.loft(pants, [[-0.46, 0.058, 0.062], [-0.2, 0.074 * fat, 0.08 * fat], [0.02, 0.084 * fat, 0.094 * fat]], 8)
	var upper_leg := g.build()
	g = Geo.new()
	g.asset = who; g.crease = 1.0; g.boxy = 0.45
	g.loft(pants, [[-0.42, 0.05, 0.056], [-0.16, 0.06, 0.068, 0.01], [0.02, 0.058, 0.062]], 8)
	g.loft("rubber", [[-0.475, 0.05, 0.13, -0.045], [-0.45, 0.054, 0.134, -0.045], [-0.425, 0.048, 0.115, -0.035], [-0.4, 0.045, 0.07, 0.0], [-0.36, 0.05, 0.056, 0.004]], 8, Vector3.ZERO, Color(1.35, 1.0, 0.85))
	g.box("grain", Vector3(0.1, 0.022, 0.26), Vector3(0, -0.473, -0.045), Color(0.12, 0.1, 0.1), 2.0)
	var lower_leg := g.build()
	var boot := [[-0.475, 0.05, 0.13, -0.045], [-0.45, 0.054, 0.134, -0.045], [-0.425, 0.048, 0.115, -0.035], [-0.4, 0.045, 0.07, 0.0], [-0.36, 0.05, 0.056, 0.004]]
	g = Geo.new()
	g.asset = who; g.crease = 1.0; g.boxy = 0.45
	g.loft("skin", [[-0.46, 0.05, 0.054], [-0.2, 0.066 * fat, 0.07 * fat], [0.02, 0.078 * fat, 0.088 * fat]], 8, Vector3.ZERO, skin)
	g.loft("boxers", [[-0.25, 0.094 * fat, 0.1 * fat], [-0.12, 0.09 * fat, 0.1 * fat], [0.0, 0.095 * fat, 0.108 * fat], [0.06, 0.08 * fat, 0.09 * fat]], 8, Vector3.ZERO, Color.WHITE, Vector2(2, 1))
	var bare_upper := g.build()
	g = Geo.new()
	g.asset = who; g.crease = 1.0; g.boxy = 0.45
	g.loft("skin", [[-0.42, 0.036, 0.04], [-0.16, 0.052, 0.06, 0.01], [0.02, 0.05, 0.054]], 8, Vector3.ZERO, skin)
	g.loft(pants, [[-0.43, 0.075, 0.09], [-0.4, 0.098, 0.115], [-0.36, 0.08, 0.095], [-0.32, 0.1, 0.112], [-0.28, 0.076, 0.085], [-0.265, 0.05, 0.055]], 8, Vector3.ZERO, Color.WHITE, Vector2(1, 0.4))
	g.loft("rubber", boot, 7, Vector3.ZERO, Color(1.35, 1.0, 0.85))
	var bare_lower := g.build()
	_meshes[key] = {"bare_upper": bare_upper, "bare_lower": bare_lower, "torso": torso, "head": head, "upper_arm": upper_arm, "lower_arm": forearms[1], "lower_arm_l": forearms[0], "upper_leg": upper_leg, "lower_leg": lower_leg}
	return _meshes[key]


## Dresses the bare mesh from the file in the shared material, the same way Geo does.
static func _body(look: Dictionary) -> ArrayMesh:
	var bare: ArrayMesh = load("res://assets/people/%s.res" % look.head)
	var arrays := bare.surface_get_arrays(0)
	var wears := "person_%s.body_%s" % [look.head, look.head]
	var colors := PackedColorArray()
	colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
	colors.fill(ROT if look.risen else Color.WHITE)
	arrays[Mesh.ARRAY_COLOR] = colors
	_split(arrays)
	colors = arrays[Mesh.ARRAY_COLOR]
	if Art.packed:
		var page := PackedVector2Array()
		page.resize(colors.size())
		page.fill(Vector2(Art.page(wears), 0))
		arrays[Mesh.ARRAY_TEX_UV2] = page
	# Godot must not bend these itself, so the bones travel as plain numbers.
	var bones := PackedFloat32Array()
	for bone: int in arrays[Mesh.ARRAY_BONES]:
		bones.append(bone)
	arrays[Mesh.ARRAY_CUSTOM0] = bones
	arrays[Mesh.ARRAY_CUSTOM1] = PackedFloat32Array(Array(arrays[Mesh.ARRAY_WEIGHTS]))
	arrays[Mesh.ARRAY_BONES] = null
	arrays[Mesh.ARRAY_WEIGHTS] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	mesh.surface_set_material(0, Art.everybody() if Art.packed else Art.body(wears))
	mesh.set_meta("joints", bare.get_meta("joints"))
	return mesh


## So that limbs can come off: every triangle belongs to one bone, noted in the alpha of its corners.
## Corners that two bones share are doubled, or the skin would stretch from one to the other.
static func _split(arrays: Array) -> void:
	var bones: PackedInt32Array = PackedInt32Array(Array(arrays[Mesh.ARRAY_BONES]))
	var weights: PackedFloat32Array = PackedFloat32Array(Array(arrays[Mesh.ARRAY_WEIGHTS]))
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var main: PackedInt32Array = []  # the bone that holds each corner most
	for v in points.size():
		var best := v * 4
		for k in range(v * 4 + 1, v * 4 + 4):
			if weights[k] > weights[best]:
				best = k
		main.append(bones[best])
	var owner: PackedInt32Array = []
	owner.resize(points.size())
	owner.fill(-1)
	var doubles := {}
	for t in range(0, index.size(), 3):
		var a := main[index[t]]
		var b := main[index[t + 1]]
		var part := b if b == main[index[t + 2]] else a
		for k in range(t, t + 3):
			var v := index[k]
			if owner[v] < 0:
				owner[v] = part
				colors[v].a = part * 16.0 / 255.0
			elif owner[v] != part:
				var key := v * 16 + part
				if not doubles.has(key):
					doubles[key] = points.size()
					points.append(points[v])
					normals.append(normals[v])
					uvs.append(uvs[v])
					colors.append(Color(colors[v], part * 16.0 / 255.0))
					bones.append_array(bones.slice(v * 4, v * 4 + 4))
					weights.append_array(weights.slice(v * 4, v * 4 + 4))
				index[k] = doubles[key]
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights


## Far away people keep only their painted blob for a shadow.
func set_detail(near: bool) -> void:
	if near != _near:
		_near = near
		for node in find_children("*", "GeometryInstance3D", true, false):
			if node != _blob:
				(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Trousers round the ankles, or back up.
func drop_trousers(down: bool) -> void:
	if down == _undone or _joints:
		return
	_undone = down
	for i in 2:
		(_legs[i].get_child(0) as MeshInstance3D).mesh = _parts_now.bare_upper if down else _parts_now.upper_leg
		(_knees[i].get_child(0) as MeshInstance3D).mesh = _parts_now.bare_lower if down else _parts_now.lower_leg


func hips() -> Vector3:
	return _hips.global_position if _hips.is_inside_tree() else global_transform * _hips.position


func swing() -> void:
	_swing = 1.0


func animate(delta: float) -> void:
	if _hips == null:
		return
	var eye := get_viewport().get_camera_3d()
	if eye:
		set_detail(eye.global_position.distance_squared_to(global_position) < (400.0 if _near else 324.0))  # or the shadow would flicker at the limit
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
		DUCK:  # behind a parked car, hopefully
			arm_l = Vector3(0.5, 0, 0.1); arm_r = Vector3(0.6, 0, -0.1); elbow_l = 1.0; elbow_r = 1.0; lean = -0.45
		PEE:  # hands busy, hips forward, and a shake to finish (see Relief)
			arm_l = Vector3(-0.05, 0, 0.36); arm_r = Vector3(-0.05, 0, -0.36); elbow_l = 0.85; elbow_r = 0.85; lean = 0.13 + sin(_time * 1.7) * 0.03; twist = sin(_time * 2.3) * 0.12
		POO:
			var push := maxf(sin(_time * 3.4), 0.0)
			arm_l = Vector3(0.75, 0, 0.12); arm_r = Vector3(0.75, 0, -0.12); elbow_l = 1.35; elbow_r = 1.35; lean = -0.5 - 0.14 * push; tremble = 0.012 + 0.045 * push
		ZOMBIE_WALK:
			arm_l = Vector3(1.45 + sin(_time * 2.0) * 0.1, 0, 0); arm_r = Vector3(1.3 + cos(_time * 2.3) * 0.1, 0, 0); elbow_l = 0.1; elbow_r = 0.25; twist = s * 0.3
		RANT:  # a fist in the air
			arm_l = Vector3(0.4, 0, -0.5); arm_r = Vector3(2.3 + sin(_time * 15.0) * 0.4, 0, 0.1); elbow_l = 1.3; elbow_r = 0.8 + cos(_time * 15.0) * 0.3; lean = -0.16; twist = sin(_time * 7.0) * 0.12
		SCOLD:  # the food in one hand, pointing with the other
			arm_l = Vector3(0.75, 0, 0.12); arm_r = Vector3(1.35 + sin(_time * 12.0) * 0.28, 0, -0.1); elbow_l = 0.85; elbow_r = 0.35; lean = -0.2; twist = sin(_time * 6.0) * 0.1
		SPIT:
			arm_l = Vector3(0.75, 0, 0.12); arm_r = Vector3(0.75, 0, -0.12); elbow_l = 0.85; elbow_r = 0.85; lean = -0.45
		SHRUG:
			arm_l = Vector3(0.45, 0, -0.55); arm_r = Vector3(0.45, 0, 0.55); elbow_l = 1.35; elbow_r = 1.35
		TALK:  # with their hands
			arm_l = Vector3(0.55 + sin(_time * 3.1) * 0.25, 0, -0.2); arm_r = Vector3(0.8 + sin(_time * 4.7) * 0.35, 0, 0.2); elbow_l = 1.1; elbow_r = 1.1 + cos(_time * 5.3) * 0.4; twist = sin(_time * 2.1) * 0.08
		LAUGH:  # holding their belly
			arm_l = Vector3(0.45, 0, 0.3); arm_r = Vector3(0.45, 0, -0.3); elbow_l = 1.5; elbow_r = 1.5; lean = 0.12 + sin(_time * 17.0) * 0.07
		WAVE:
			arm_r = Vector3(2.7, 0, 0.35 + sin(_time * 11.0) * 0.35); elbow_r = 0.25
		CHEER:  # clapping
			var clap := absf(sin(_time * 8.0)) * 0.32
			arm_l = Vector3(1.05, 0, 0.3 - clap); arm_r = Vector3(1.05, 0, clap - 0.3); elbow_l = 0.95; elbow_r = 0.95
		DANCE:  # one move after the other
			var beat := _time * 7.0
			match int(_time / 2.7) % 3:
				0: arm_l = Vector3(2.5 + sin(beat) * 0.35, 0, -0.3); arm_r = Vector3(2.5 - sin(beat) * 0.35, 0, 0.3); elbow_l = 0.5; elbow_r = 0.5
				1: arm_l = Vector3(0.5, 0, -0.9 + sin(beat) * 0.5); arm_r = Vector3(0.5, 0, 0.9 + sin(beat) * 0.5); elbow_l = 0.9; elbow_r = 0.9
				2: arm_l = Vector3(0.3, 0, -0.5); arm_r = Vector3(1.5 + signf(sin(beat * 0.5)) * 1.0, 0, 0.25 * signf(sin(beat * 0.5))); elbow_l = 1.6; elbow_r = 0.2
			twist = sin(beat * 0.5) * 0.4; lean = sin(beat) * 0.07
		SIT:
			arm_l = Vector3(0.65, 0, 0.05); arm_r = Vector3(0.65, 0, -0.05); elbow_l = 0.75; elbow_r = 0.75
		PHONE:
			arm_r = Vector3(0.95, 0, 0.25); elbow_r = 2.25; arm_l = Vector3(0.25 + sin(_time * 1.3) * 0.2, 0, -0.1); elbow_l = 0.7
		FILM:
			arm_l = Vector3(1.2, 0, 0.18); arm_r = Vector3(1.2, 0, -0.18); elbow_l = 0.45; elbow_r = 0.45
		PEER:  # hands behind their back, nose to the glass
			arm_l = Vector3(-0.35, 0, 0.25); arm_r = Vector3(-0.35, 0, -0.25); elbow_l = 0.6; elbow_r = 0.6; lean = -0.22 + sin(_time * 0.9) * 0.08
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
	if kick > 0.0:
		_legs[1].rotation.x = lerpf(_legs[1].rotation.x, 1.1, kick)
		_knees[1].rotation.x = lerpf(_knees[1].rotation.x, -1.0, kick)
	_crouch = lerpf(_crouch, 1.0 if pose in [SQUAT, POO, DUCK] else 0.0, blend * 0.6)
	if _crouch > 0.01:
		for i in 2:
			_legs[i].rotation.x = lerpf(_legs[i].rotation.x, 1.15, _crouch)
			_knees[i].rotation.x = lerpf(_knees[i].rotation.x, -1.75, _crouch)
			_legs[i].position.y = 0.92 - 0.34 * _crouch
	_sat = lerpf(_sat, 1.0 if pose == SIT else 0.0, blend * 0.5)
	if _sat > 0.01:
		for i in 2:
			_legs[i].rotation.x = lerpf(_legs[i].rotation.x, 1.5, _sat)
			_knees[i].rotation.x = lerpf(_knees[i].rotation.x, -1.45, _sat)
			_legs[i].position.y = 0.92 - 0.37 * _sat
	var step := 0.0
	if pose == DANCE:
		step = sin(_time * 7.0)
		_legs[0].rotation.x = maxf(step, 0.0) * 0.7
		_legs[1].rotation.x = maxf(-step, 0.0) * 0.7
		_knees[0].rotation.x = -maxf(step, 0.0) * 1.1
		_knees[1].rotation.x = -maxf(-step, 0.0) * 1.1
	_hips.rotation.x = lerpf(_hips.rotation.x, lean, blend)
	_hips.rotation.y = twist
	_hips.rotation.z = sin(_time * 22.0) * tremble
	_hips.position.y = 0.94 + absf(s) * 0.035 * amount + sin(_time * 1.8) * 0.006 - 0.34 * _crouch - 0.37 * _sat + 0.04 * absf(step)
	_head.rotation.x = clampf(look_pitch * 0.6, -0.7, 0.7) - _hips.rotation.x * 0.6
	_head.rotation.y = sin(_time * 0.7) * 0.18 * (1.0 - amount) if pose not in [RANT, SCOLD, SHRUG] else sin(_time * 9.0) * 0.3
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
	if _joints:
		_follow_joints()
