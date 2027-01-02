class_name Viewmodel
extends Node3D
## First-person arms and whatever they are holding.

const LINKS := 5

var _right: MeshInstance3D
var _left: MeshInstance3D
var _tool: MeshInstance3D
var _crate: MeshInstance3D
var _links: Array[Node3D] = []
var _fan: Node3D
var _who := 0
var _arms := {}  # by pose
var _wrists := {}
var _swing := 0.0
var _ability := 0.0
var _poke := 0.0
var carving := false
var _sway := Vector2.ZERO
var _bend := Vector2.ZERO


func build(who: int) -> void:
	_who = who
	for child in get_children():
		child.free()
	_links.clear()
	_arms.clear()
	_right = _arm()
	_left = _arm()
	_left.scale.x = -1.0
	_tool = Geo.put(_right, null)
	_crate = Geo.put(self, null, Vector3(0, -0.52, -0.62))
	# The sausage and the noodle are chains of links that lag behind the hand.
	var parent: Node3D = _right
	for i in LINKS:
		var link := Node3D.new()
		link.position = Vector3(0, 0.02, -0.06) if i == 0 else Vector3(0, 0, -0.22 if who == Rules.FRANK else -0.25)
		parent.add_child(link)
		Geo.put(link, Props.mesh("bigsausage" if who == Rules.FRANK else "noodlelink"))
		_links.append(link)
		parent = link
	_fan = Props.noodle_fan(self, 0.55)
	for node in find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _arm() -> MeshInstance3D:
	return Geo.put(self, null)


## The arm with the hand in one of the poses in Hands.
func _grip(arm: MeshInstance3D, pose: int) -> void:
	var key := pose if arm == _right else pose + 100  # nobody wears two watches
	if not _arms.has(key):
		var look: Dictionary = Person.CHARS[_who]
		var g := Geo.new()
		g.asset = "person_" + look.head
		var fat := lerpf(1.0, look.bulk, 0.5)
		_wrists[pose] = Hands.add(g, Person.SKIN[look.skin], pose, fat, 0.9)
		var at: Vector3 = Vector3((Hands.CURLS[Hands.FIST if pose in [Hands.TOOL, Hands.PISTOL] else pose][0] as Vector2).x - 0.004, 0, 0.09)
		if not look.short:  # sleeve, with a turned-up cuff
			g.tube("cloth", [at + Vector3(0, 0, 0.9), at + Vector3(0, 0, 0.36), at + Vector3(0, 0, 0.13), at + Vector3(0, 0, 0.125), at + Vector3(0, 0, 0.07), at + Vector3(0, 0, 0.068)],
				[0.075 * fat, 0.066 * fat, 0.051 * fat, 0.057 * fat, 0.054 * fat, 0.036 * fat], 8, look.sleeve, Vector3.UP, Vector2(2, 3))
		match _who if arm == _right else -1:
			Rules.FRANK:  # his good watch
				_band(g, "metal", at, 0.035, 0.02, fat, Color(1.15, 0.85, 0.3))
				g.cylinder("metal", 0.02, 0.012, at + Vector3(0.028 * fat, 0.012, 0.045), Color(1.15, 0.85, 0.3), 8, 0.017, Vector3(0, 0, -PI / 2 + 0.3))
				g.cylinder("grain", 0.014, 0.0135, at + Vector3(0.0285 * fat, 0.0125, 0.045), Color(1.1, 1.1, 1.0), 8, -1.0, Vector3(0, 0, -PI / 2 + 0.3))
			Rules.LEE:
				_band(g, "cloth", at, 0.02, 0.05, fat, Color(0.78, 0.16, 0.14))
			Rules.TITO:
				_band(g, "cloth", at, 0.022, 0.014, fat, Color(0.86, 0.16, 0.12))
				_band(g, "cloth", at, 0.036, 0.014, fat, Color(1.0, 0.95, 0.85))
				_band(g, "cloth", at, 0.05, 0.014, fat, Color(0.1, 0.5, 0.28))
		_arms[key] = g.build()
	arm.mesh = _arms[key]


func _band(g: Geo, tex: String, at: Vector3, from: float, wide: float, fat: float, color: Color) -> void:
	var r := Vector2(0.0315, 0.0265) * fat
	g.tube(tex, [at + Vector3(0, 0, from + wide), at + Vector3(0, 0, from + wide * 0.85), at + Vector3(0, 0, from + wide * 0.15), at + Vector3(0, 0, from)], [r * 0.9, r * 1.04, r, r * 0.86], 8, color, Vector3.UP, Vector2(2, 0.3))


func sway(motion: Vector2) -> void:
	_sway = (_sway + motion * 0.0006).limit_length(0.07)


func swing(ability: bool) -> void:
	if ability:
		_ability = 1.0
	else:
		_swing = 1.0


func poke() -> void:
	_poke = 1.0


func refresh(delta: float, p: Player, bob: float, amount: float) -> void:
	visible = p.state != Player.DEAD and not (p.rat and p.weapon == 0 and p.gadget == 0)
	_swing = maxf(_swing - delta * 3.4, 0.0)
	_ability = maxf(_ability - delta * 2.2, 0.0)
	_poke = maxf(_poke - delta * 5.0, 0.0)
	var before := _sway
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-delta * 9.0))
	_bend = _bend.lerp((_sway - before) * 40.0 + _sway * 6.0 + Vector2(sin(bob) * 0.12 * amount, 0), 1.0 - exp(-delta * 7.0))
	var base := Vector3(-_sway.x + cos(bob) * 0.012 * amount, _sway.y - absf(sin(bob)) * 0.014 * amount, 0)
	var right := Vector3(0.27, -0.27, -0.5)
	var right_turn := Vector3(0.12, 0.16, 0)
	var left := Vector3(-0.34, -0.56, -0.4)
	var left_turn := Vector3(0.25, -0.25, 0)
	var carrying := p.carry > 0
	var held := p.grip_now()
	var pose := Hands.grip(held)
	var pose_left := Hands.FIST
	_crate.visible = carrying
	if carrying:
		_crate.mesh = Props.mesh("crate:%d" % p.carry)
		_crate.position = base + Vector3(0, -0.5, -0.62)
		pose = Hands.OPEN; pose_left = Hands.OPEN  # flat against the sides
		right = Vector3(0.275, -0.255, -0.56); left = Vector3(-0.275, -0.255, -0.56)
		right_turn = Vector3(0.3, 0.12, 0.1); left_turn = Vector3(0.3, -0.12, -0.1)
	elif p.pushing:
		pose = Hands.FIST; pose_left = Hands.FIST  # palms down on the bar
		right = Vector3(0.3, -0.36, -0.62); left = Vector3(-0.3, -0.36, -0.62)
		right_turn = Vector3(0.3, 0.1, 1.45); left_turn = Vector3(0.3, -0.1, -1.45)
	elif p.state == Player.TIED:
		pose = Hands.FIST
		right = Vector3(0.07, -0.36 + sin(Time.get_ticks_msec() * 0.03) * 0.01, -0.45); left = Vector3(-0.07, -0.36, -0.45)
	elif not p.hold_kind.is_empty():
		pose_left = Hands.OPEN
		var t := Time.get_ticks_msec() * 0.014
		right = Vector3(0.16 + sin(t) * 0.05, -0.3 + cos(t) * 0.03, -0.55); left = Vector3(-0.16 - cos(t) * 0.05, -0.3 + sin(t) * 0.03, -0.55)
	var sausage := _who == Rules.FRANK and _ability > 0.0
	var whip := _who == Rules.LEE and _ability > 0.0
	for i in LINKS:
		_links[i].visible = sausage or whip
		if sausage:
			_links[i].rotation = Vector3(-0.1 - _bend.y + 0.55 * cos(_ability * 7.0) * 0.3, _bend.x + sin(_ability * PI * 2.0 - i * 0.5) * 0.38, 0)
		elif whip:
			_links[i].rotation = Vector3(sin(_ability * 8.0 - i * 0.9) * 0.35 * _ability, sin(_ability * 6.0 - i) * 0.25 * _ability, 0)
			_links[i].scale = Vector3(1, 1, 1.0 + 0.9 * sin(_ability * PI))
	_fan.visible = p.block > 0.0
	if _fan.visible:
		_fan.position = base + Vector3(0, -0.06, -0.85)
		_fan.rotation.z -= delta * 26.0
		right = Vector3(0.1, -0.2, -0.6)
	_tool.visible = not _fan.visible and not carrying and not p.pushing and not sausage and not whip and p.state == Player.OK
	_tool.mesh = p.held_mesh()
	if sausage or whip:
		pose = Hands.FIST
	_grip(_right, pose)
	_grip(_left, pose_left)
	_tool.transform = _wrists[pose] * Hands.hold(held)
	if p.weapon == Rules.W_MINE and pose == Hands.OPEN and not carrying:  # on the flat of the hand
		right_turn.z = -1.45
	if _swing > 0.0:
		var k := sin(_swing * PI)
		if p.weapon in [Rules.W_PISTOL, Rules.W_ROCKET]:
			right += Vector3(0, 0.03, 0.12) * _swing * _swing
			right_turn.x += 0.5 * _swing * _swing
		else:
			right += Vector3(-0.34 * k, 0.12 * k, -0.24 * k)
			right_turn += Vector3(-0.5 * k, 0.9 * k, 0.4 * k)
	if sausage and _ability > 0.0:
		var u := 1.0 - _ability
		right = Vector3(lerpf(0.55, -0.45, smoothstep(0.1, 0.75, u)), -0.16, -0.55)
		right_turn = Vector3(0.1, lerpf(-1.1, 1.2, smoothstep(0.1, 0.75, u)), 0)
	elif whip:
		right += Vector3(-0.12, 0.12, -0.2) * sin(_ability * PI)
	if p.shaking():
		right += Vector3(-0.1, 0.1 + sin(Time.get_ticks_msec() * 0.05) * 0.06 * (0.4 + 1.6 * Rules.shaken(p.charge)), 0)
	if carving:  # sawing away
		var t := Time.get_ticks_msec() * 0.022
		right += Vector3(-0.15, 0.03, -0.1 + 0.06 * sin(t))
		right_turn += Vector3(-0.1, 0.5, 0.35)
	if _poke > 0.0:
		right += Vector3(-0.1, -0.03, -0.17) * sin(_poke * PI)
		right_turn.x -= 0.4 * sin(_poke * PI)
	var blend := 1.0 - exp(-delta * 22.0)
	_right.position = _right.position.lerp(base + right, blend)
	_left.position = _left.position.lerp(base + left, blend)
	_right.rotation = _right.rotation.lerp(right_turn, blend)
	_left.rotation = _left.rotation.lerp(left_turn, blend)
