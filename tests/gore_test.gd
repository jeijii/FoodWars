extends Node
## Ragdolls, lost limbs and how long the dead stay: godot --path . res://tests/gore_test.tscn -- <folder>

const SPOT := Vector3(20, 0, 2)  # in the road, clear of the parked cars

var game: Node
var me: Player
var out := ""


func _ready() -> void:
	seed(3)
	out = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else ""
	Online.wanted = false
	game = load("res://main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(game)
	await get_tree().create_timer(0.6).timeout
	game.start_solo(Rules.RAJ, 1, 1)
	game.bots.clear()
	game._car_timer = 9999.0
	game._truck_timer = 9999.0
	me = game.players[0]
	game.grab_mouse(false)
	await _wait(0.5)
	_empty()

	# One of each, side by side.
	var row: Array[Npc] = []
	for i in 6:
		row.append(_put(i, SPOT + Vector3(-3.0 + 1.2 * i, 0, -4.5), i * 5))
	_look()
	await _wait(0.4)
	await _shot("0_alive")
	var cuts: Array[int] = [0, 1 << Ragdoll.HEAD, 1 << Ragdoll.ARM_R | 1 << Ragdoll.SHIN_L, 1 << Ragdoll.LEG_R, 0, game._to_bits()]
	var push: Array[Vector3] = [Vector3(0, 1, -2), Vector3(0, 2, -4), Vector3(1, 3, -3), Vector3(0, 2, -4), Vector3(0, 5, -12), Vector3(0, 5, 0)]
	for i in 6:
		game.hurt_npc(row[i], 500.0, 1, i == 5, "hit", push[i], cuts[i])
	await _wait(0.25)
	await _shot("1_falling")
	await _wait(0.5)
	await _shot("2_down")
	var worst: Array[float] = [0, 0, 0, 0, 0, 0]
	var wrong: Array[float] = [0, 0, 0, 0, 0, 0]
	var loose := 0.0
	var bent := 0.0
	for step in 60:
		await get_tree().physics_frame
		for i in 6:
			worst[i] = maxf(worst[i], _apart(row[i].corpse))
			wrong[i] = maxf(wrong[i], _wrong_way(row[i].corpse))
			loose = maxf(loose, worst[i])
			bent = maxf(bent, wrong[i])
	_check("nothing is left hanging where a torso was (%d)" % _ghosts(row[5].corpse), _ghosts(row[5].corpse) == 0)
	_check("what is not cut stays together (%.0f cm)" % (loose * 100), loose < 0.09)
	_check("knees and elbows bend the right way (%.2f)" % bent, bent < 0.45)
	await _wait(4.0)
	await _shot("3_still")
	for i in 6:
		var b := row[i].corpse
		print("   ", i, " cuts ", b.cuts, " gap ", worst[i], " bend ", wrong[i])
		_check("body %d lies still on the ground (%.2f m up, %s)" % [i, b.middle().y, "moving" if b.moving else "still"], not b.moving and b.middle().y > -0.05 and (b.middle().y < 0.6 or i == 5))  # a head may end up on a car
	_check("cut off is cut off", row[1].corpse.cuts == cuts[1] and row[2].corpse.cuts == cuts[2])
	_check("the hard hit went furthest", row[4].corpse.middle().distance_to(SPOT + Vector3(1.8, 0, -4.5)) > row[0].corpse.middle().distance_to(SPOT + Vector3(-3.0, 0, -4.5)) + 1.0)
	_check("the rules know where the body rolled to", game.flat(row[4].position, row[4].corpse.middle()) < 0.3)

	# Even the dead are not safe.
	var had := row[0].corpse.cuts
	_check("a body can be hit", game._maul(row[0].position, 0.7, Vector3(0, 3, -2)))
	_check("and loses something", row[0].corpse.cuts != had and row[0].corpse.moving)
	game.gore.blast(row[3].position, 6.0)
	await _wait(0.3)
	await _shot("4_blast")

	# A limb that came down on a cart does not stay up there when the cart goes.
	var cart: Stall = game.stalls[1]
	cart.position = SPOT + Vector3(6, 0, -6)
	var bits: Ragdoll = row[5].corpse
	bits.wake()
	await get_tree().physics_frame
	await get_tree().physics_frame
	for i in range(1, Ragdoll.PIECES):
		bits._bodies[i].global_position = cart.position + Vector3(-0.8 + 0.16 * i, 1.6, 0)
		bits._bodies[i].linear_velocity = Vector3.ZERO
		bits._bodies[i].angular_velocity = Vector3.ZERO
	await _wait(3.0)
	var up := range(1, Ragdoll.PIECES).filter(func(i: int) -> bool: return bits._now[i].origin.y > 0.7).size()
	await _shot("8_on_cart")
	cart.position += Vector3(0, 0, 9)
	await _wait(4.0)
	await _shot("9_cart_gone")
	var hanging := range(1, Ragdoll.PIECES).filter(func(i: int) -> bool: return bits._now[i].origin.y > 0.5).size()
	_check("nothing floats when the cart is gone (%d were on it, %d still up)" % [up, hanging], up > 0 and hanging == 0)

	# Collected, or its time is up: it goes.
	var body := row[1].corpse
	row[1].state = Npc.OFF
	await _wait(1.6)
	_check("a collected body is gone", not is_instance_valid(body) and row[1].corpse == null)
	row[2].pause = 0.0
	row[2].timer = 0.05
	await _wait(1.6)
	_check("an old body is gone", row[2].corpse == null and row[2].state != Npc.DEAD)

	# A massacre stays within bounds.
	_empty()
	await _wait(1.5)
	for i in 30:
		_put(i, SPOT + Vector3(-4.0 + i % 8, 0, -3.0 - i / 8), i)
	await _wait(0.2)
	for i in 30:
		game.hurt_npc(game.npcs[i], 500.0, 1, false, "hit", Vector3(0, 4, -6))
	var most := 0
	for i in 20:
		await get_tree().physics_frame
		most = maxi(most, game.gore.bodies.filter(func(b: Ragdoll) -> bool: return b.moving).size())
	await _shot("5_massacre")
	_check("no more than %d tumble at once (%d)" % [Rules.RAGDOLLS_MAX, most], most == Rules.RAGDOLLS_MAX)
	await _wait(2.0)
	for i in 10:
		_put(30 + i, SPOT + Vector3(-4.0 + i % 8, 0, -8.0 - i / 8), i)
	for wave in 3:
		for i in range(30 + wave * 4, mini(34 + wave * 4, 40)):
			game.hurt_npc(game.npcs[i], 500.0, 1)
		await _wait(1.5)
	var lying: int = game.npcs.filter(func(n: Npc) -> bool: return n.state == Npc.DEAD).size()
	_check("no more than %d lie around (%d)" % [Rules.BODIES_MAX, lying], lying <= Rules.BODIES_MAX)

	# Every built character comes apart too, and you watch yourself go.
	_empty()
	await _wait(1.4)
	var rival: Player = game.players[1]
	for who in 4:
		game.gore.clear()
		rival.who = who
		rival.respawn(SPOT + Vector3(0, 0, -3.2))
		_look()
		await _wait(0.4)
		game.hurt(rival, 500.0, 0, Vector3(1, 3, -4), "hit", [1 << Ragdoll.ARM_L, 1 << Ragdoll.HEAD, 1 << Ragdoll.LEG_L, 0][who])
		await _wait(0.35)
		await _shot("6_player_%d" % who)
		_check("%s falls" % Text.who(who, "name"), rival.corpse != null and rival.corpse.moving and not rival._person.visible)
	await _wait(1.2)
	await _shot("6_player_still")
	game.hurt(me, 500.0, 1, Vector3(0, 5, -8), "hit", 1 << Ragdoll.HEAD)
	await _wait(0.9)
	await _shot("7_me")
	_check("the camera follows", me.camera.global_position.distance_to(me.corpse.middle()) < 5.0 and me.camera.global_position.distance_to(me.corpse.middle()) > 1.0)
	var mine := me.corpse
	await _wait(3.0)
	_check("back on your feet, and the body stays", me.state == Player.OK and is_instance_valid(mine) and me.corpse == null and me.camera.global_position.distance_to(me.eye()) < 0.5)
	get_tree().quit()


func _put(i: int, at: Vector3, look: int) -> Npc:
	var n: Npc = game.npcs[i]
	n.spawn(Npc.CUSTOMER, at, look)
	n.pause = 99.0
	n.hunger = 99.0
	n.rotation.y = PI
	return n


func _empty() -> void:
	for n: Npc in game.npcs:
		n.state = Npc.OFF


func _look() -> void:
	me.place(SPOT)
	me.hp = Rules.HP
	me.rotation.y = 0.0
	me.pitch = -0.2


## The widest gap in a joint that should be whole.
func _apart(b: Ragdoll) -> float:
	var worst := 0.0
	for i in range(1, Ragdoll.PIECES):
		if not b.cuts & (1 << i):
			var up := Ragdoll.PARENT[i]
			worst = maxf(worst, (b._now[up] * (b._rest[i].origin - b._rest[up].origin)).distance_to(b._now[i].origin))
	return worst


## Cut ends that belong to a torso that is no longer there.
func _ghosts(b: Ragdoll) -> int:
	return b._stumps.filter(func(s: Array) -> bool: return s[1] == Ragdoll.TORSO).size() if b.cuts & Ragdoll.GIB else 0


func _wrong_way(b: Ragdoll) -> float:
	var worst := 0.0
	for i: int in [Ragdoll.FOREARM_L, Ragdoll.FOREARM_R, Ragdoll.SHIN_L, Ragdoll.SHIN_R]:
		if not b.cuts & (1 << i):
			var bend := (b._now[Ragdoll.PARENT[i]].basis.inverse() * b._now[i].basis).get_euler().x
			var down := (b._now[Ragdoll.PARENT[i]].basis.inverse() * b._now[i].basis) * Vector3.DOWN
			bend = atan2(-down.z, -down.y)
			worst = maxf(worst, -bend if i in [Ragdoll.FOREARM_L, Ragdoll.FOREARM_R] else bend)
	return worst


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, ok: bool) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _shot(name: String) -> void:
	if out.is_empty():
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/g_%s.png" % [out, name])
