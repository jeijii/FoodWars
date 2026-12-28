class_name Viewmodel
extends Node3D
## First-person arms and whatever they are holding.

const LINKS := 5

var _right: Node3D
var _left: Node3D
var _tool: MeshInstance3D
var _crate: MeshInstance3D
var _links: Array[Node3D] = []
var _fan: Node3D
var _who := 0
var _swing := 0.0
var _ability := 0.0
var _poke := 0.0
var _sway := Vector2.ZERO
var _bend := Vector2.ZERO


func build(who: int) -> void:
	_who = who
	for child in get_children():
		child.free()
	_links.clear()
	var look: Dictionary = Person.CHARS[who]
	_right = _arm(look)
	_left = _arm(look)
	_left.scale.x = -1.0
	_tool = Geo.put(_right, null, Vector3(0, 0.02, -0.07))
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


func _arm(look: Dictionary) -> Node3D:
	var arm := Node3D.new()
	add_child(arm)
	var g := Geo.new()
	g.asset = "person_" + look.head
	g.crease = 1.0; g.boxy = 0.45
	var skin: Color = Person.SKIN[look.skin]
	var sleeve: Color = look.sleeve
	var fat := lerpf(1.0, look.bulk, 0.5)
	# Forearm runs back towards the elbow; fist at the origin with fingers wrapped round.
	g.loft("skin" if look.short else "cloth", [[0.04, 0.032 * fat, 0.03 * fat], [0.2, 0.046 * fat, 0.044 * fat], [0.95, 0.066 * fat, 0.064 * fat]], 8, Vector3.ZERO, skin if look.short else sleeve, Vector2.ONE, Vector3(PI / 2, 0, 0))
	g.box("skin", Vector3(0.082, 0.055, 0.1), Vector3(0, -0.002, 0.004), skin, 4.0, Vector3.ZERO, Vector2(0.82, 0.9))
	for i in 4:  # each finger curls over whatever is held: knuckle, then tip
		var z := -0.038 + 0.023 * i
		g.box("skin", Vector3(0.024, 0.05, 0.021), Vector3(-0.018, 0.024, z), skin, 4.0, Vector3(0, 0, PI / 2 - 0.25))
		g.box("skin", Vector3(0.022, 0.046, 0.0205), Vector3(-0.045, 0.006, z), skin.darkened(0.05), 4.0, Vector3(0, 0, 0.12))
	g.box("skin", Vector3(0.026, 0.075, 0.026), Vector3(-0.034, 0.036, -0.03), skin.lightened(0.03), 4.0, Vector3(PI / 2 - 0.1, -0.5, 0))
	g.attach(arm)
	return arm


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
	visible = p.state != Player.DEAD
	_swing = maxf(_swing - delta * 3.4, 0.0)
	_ability = maxf(_ability - delta * 2.2, 0.0)
	_poke = maxf(_poke - delta * 5.0, 0.0)
	var before := _sway
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-delta * 9.0))
	_bend = _bend.lerp((_sway - before) * 40.0 + _sway * 6.0 + Vector2(sin(bob) * 0.12 * amount, 0), 1.0 - exp(-delta * 7.0))
	var base := Vector3(-_sway.x + cos(bob) * 0.012 * amount, _sway.y - absf(sin(bob)) * 0.014 * amount, 0)
	var right := Vector3(0.27, -0.27, -0.5)
	var right_turn := Vector3(0.12, 0.16, 0)
	var left := Vector3(-0.34, -0.52, -0.4)
	var left_turn := Vector3(0.25, -0.25, 0)
	var carrying := p.carry > 0
	_crate.visible = carrying
	if carrying:
		_crate.mesh = Props.mesh("crate:%d" % p.carry)
		_crate.position = base + Vector3(0, -0.5, -0.62)
		right = Vector3(0.29, -0.36, -0.52); left = Vector3(-0.29, -0.36, -0.52)
		right_turn = Vector3(0.35, 0.2, 0.5); left_turn = Vector3(0.35, -0.2, -0.5)
	elif p.pushing:
		right = Vector3(0.34, -0.42, -0.62); left = Vector3(-0.34, -0.42, -0.62)
		right_turn = Vector3(0.3, 0, 0); left_turn = Vector3(0.3, 0, 0)
	elif p.state == Player.TIED:
		right = Vector3(0.07, -0.36 + sin(Time.get_ticks_msec() * 0.03) * 0.01, -0.45); left = Vector3(-0.07, -0.36, -0.45)
	elif not p.hold_kind.is_empty():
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
	_tool.mesh = Props.weapon(p.weapon) if p.weapon > 0 else Props.hand_tool(_who)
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
	if p.charge >= 0.0:
		if _who == Rules.FIZZ:
			right += Vector3(-0.1, 0.1 + sin(Time.get_ticks_msec() * 0.05) * 0.06 * (0.4 + 1.6 * Rules.fizz(p.charge)), 0)
	if _poke > 0.0:
		right += Vector3(-0.1, -0.03, -0.17) * sin(_poke * PI)
		right_turn.x -= 0.4 * sin(_poke * PI)
	var blend := 1.0 - exp(-delta * 22.0)
	_right.position = _right.position.lerp(base + right, blend)
	_left.position = _left.position.lerp(base + left, blend)
	_right.rotation = _right.rotation.lerp(right_turn, blend)
	_left.rotation = _left.rotation.lerp(left_turn, blend)
