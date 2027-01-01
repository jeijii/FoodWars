class_name Gore
extends Node3D
## Looks after the dead. The host decides who dies and what comes off; how they fall is up to each computer.
## How many there can be, and for how long, is in rules.gd.

var mess: Mess
var bodies: Array[Ragdoll] = []  # oldest first
var _tidy := 0.0


## Returns null when too many are falling at once. The caller then has them keel over the simple way.
func drop(from: Person, look: Dictionary, velocity: Vector3, cuts: int, npc: Npc = null) -> Ragdoll:
	_forget()
	if bodies.filter(func(b: Ragdoll) -> bool: return b.moving).size() >= Rules.RAGDOLLS_MAX:
		return null
	var body := Ragdoll.new()
	body.mess = mess
	body.npc = npc
	body.left = INF if npc else Rules.BODY_SECONDS
	add_child(body)
	body.drop(from, look, velocity, cuts)
	bodies.append(body)
	_make_room()
	return body


func _make_room() -> void:
	var lying := bodies.filter(func(b: Ragdoll) -> bool: return not b.gone())
	for i in lying.size() - Rules.BODIES_MAX:
		var oldest: Ragdoll = lying[i]
		if oldest.npc == null:
			oldest.vanish()
		elif multiplayer.is_server():
			oldest.npc.state = Npc.OFF


## Explosions do not respect the dead either.
func blast(at: Vector3, radius: float) -> void:
	_forget()
	var woken := bodies.filter(func(b: Ragdoll) -> bool: return b.moving).size()
	for body in bodies:
		if body.gone():
			continue
		var away := body.middle() - at
		away.y = 0.0
		if away.length() > radius or (not body.moving and woken >= Rules.RAGDOLLS_MAX):
			continue
		woken += int(not body.moving)
		body.hit(away.normalized() * 8.0 * (1.2 - away.length() / radius) + Vector3.UP * 7.0)
		for i in 2:
			body.sever(body.limb(), away.normalized() * 6.0)


func clear() -> void:
	_forget()
	for body in bodies:
		body.queue_free()
	bodies.clear()


## Drops the ones that have sunk into the ground.
func _forget() -> void:
	for i in range(bodies.size() - 1, -1, -1):
		if not is_instance_valid(bodies[i]):
			bodies.remove_at(i)


func _process(delta: float) -> void:
	_tidy -= delta
	if _tidy > 0.0:
		return
	_tidy = 0.25
	_forget()
	var falling := bodies.filter(func(b: Ragdoll) -> bool: return b.moving).size()
	for body in bodies:
		body.left -= 0.25
		if body.left <= 0.0:
			body.vanish()
		elif not body.gone():
			body.person.check_detail()
			if not body.moving and falling < Rules.RAGDOLLS_MAX and body.hangs():
				body.wake()
				falling += 1
