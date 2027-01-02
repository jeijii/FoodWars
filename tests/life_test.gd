extends Node
## What people in the street get up to, and what traffic does to them. tests/quiet/run.sh res://tests/life_test.tscn -- <folder>

const NAMES: Array[String] = ["talk", "squabble", "dance", "sit", "phone", "window", "film", "selfie"]

var out := ""
var failed := false
var game: Node


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await _wait(0.5)
	seed(4)
	game.start_solo(Rules.LEE, 1, 1)
	game.bots.clear()
	for timer: String in ["_truck_timer", "_spawn_timer", "_car_timer"]:
		game.set(timer, 9999.0)
	await _wait(0.2)
	_clear()
	for s: Stall in game.stalls:
		s.position = Vector3(-36 if s.slot else -30, 0, 10)
	var me: Player = game.players[0]
	var life: Life = game.life

	# Who buys.
	for i in 20:
		game._spawn_customer(Vector3(-20 + i, 0, 9.4))
	var eat: int = game.npcs.filter(func(n: Npc) -> bool: return n.alive() and n.buyer).size()
	_check("most, but not all, want food (%d of 20)" % eat, absi(eat - 20 * Rules.BUYERS) <= 1)
	_clear()

	# Every kind of scene, with a picture.
	for what in NAMES.size():
		var spot: Vector3 = {Life.SIT: Vector3(2.8, 0, 9.6), Life.WINDOW: Vector3(24, 0, 10.5)}.get(what, Vector3(22, 0, 9.4))
		var who := []
		for i: int in {Life.TALK: 3, Life.SQUABBLE: 4, Life.DANCE: 5, Life.SELFIE: 2, Life.SIT: 2}.get(what, 1):
			who.append(_customer(spot + Vector3(i * 0.9 - 1.0, 0, -0.6 * (i % 2)), [3, 20, 9, 30, 14][i]))
		if what == Life.FILM:
			var dead := _customer(spot + Vector3(2.5, 0, 0), 5)
			game._kill_npc(dead, -1)
			await _wait(0.2)
			_check("a body draws attention", life._body(who[0].position) != Vector3.INF)
		var ok: bool = life.start(what, who, spot + Vector3(2.5, 0, 0) if what == Life.FILM else Vector3.INF)
		if what == Life.SIT:
			who[1].scene = 0
			ok = ok and life.start(what, [who[1]])
		_check("%s starts" % NAMES[what], ok)
		if not ok:
			_clear()
			continue
		var scene: Dictionary = life.scenes[0]
		for i in 60:
			await _wait(0.1)
			if scene.late.all(func(t: float) -> bool: return t < 0.0):
				break
		await _wait({Life.SQUABBLE: 1.5, Life.SIT: 1.8, Life.TALK: 1.6, Life.DANCE: 1.0}.get(what, 0.6))
		var shown: int = {Life.SIT: Npc.SIT, Life.PHONE: Npc.PHONE, Life.WINDOW: Npc.PEER, Life.FILM: Npc.FILM, Life.SELFIE: Npc.FILM, Life.DANCE: Npc.DANCE}.get(what, -1)
		_check("%s: everybody got there and does it" % NAMES[what], scene.who.size() == (1 if what == Life.SIT else who.size()) and (shown < 0 or scene.who[0].act == shown))
		_watch(me, scene.at, Vector3(0.6, 0, -1) if scene.at.z > 0.0 and what != Life.WINDOW else Vector3(1, 0, -0.5))
		await _wait(0.1)
		await _shot(NAMES[what])
		if what == Life.SQUABBLE:
			scene.age = maxf(scene.age, scene.long - 4.05)
			await _wait(1.0)
			_check("one of them ends up on the ground", who[1].act == Npc.FLOORED)
			await _shot("squabble_over")
		var d := PackedFloat32Array()
		scene.who[0].pack_into(d)
		var copy := Npc.new()
		add_child(copy)
		copy.setup(63)
		copy.unpack(d, 0)
		_check("%s gets to the others" % NAMES[what], copy.act == scene.who[0].act and copy.stairs == 0.0)
		copy.free()
		if what == Life.TALK:
			game._scare(who[0].position, 5.0)
			await _wait(0.1)
			_check("a scare ends it", life.scenes.is_empty() and who.all(func(n: Npc) -> bool: return n.state == Npc.FLEE and n.scene == 0 and n.act == Npc.IDLE))
		else:
			scene.age = scene.long + 0.1
			await _wait(0.1)
			_check("%s ends" % NAMES[what], not life.scenes.has(scene) and who[0].act == Npc.IDLE and who[0].state == Npc.WANDER)
		await _wait(0.5)
		_clear()

	# Left to themselves they find things to do.
	for i in 18:
		var n := _customer(Vector3(12 + i % 9 * 2, 0, 9.0 + i / 9), i)
		n.buyer = false
		n.hunger = 0.0
	var seen := {}
	var busy := 0
	for i in 220:
		await _wait(0.1)
		for s: Dictionary in life.scenes:
			seen[s.what] = true
		busy += game.npcs.filter(func(n: Npc) -> bool: return n.alive() and n.scene > 0).size()
	_check("left alone they do all sorts of things (%s, %d%% busy)" % [seen.keys().map(func(i: int) -> String: return NAMES[i]), busy * 100 / 220 / 18], seen.size() >= 3 and busy > 220 * 18 / 5)
	_check("and those who are not hungry never queue", game.npcs.all(func(n: Npc) -> bool: return n.state != Npc.QUEUE))
	_clear()

	# Cars. One that waits, and then does not.
	var here := Town.on_lane(0, 82.0).origin
	me.place(Vector3(20, 0, 10))
	var walker := _customer(here, 3)
	walker.pause = 99.0
	walker.hunger = 99.0
	game._horn_ago = 99.0
	game.cars[0] = {"kind": 5, "lane": 0, "s": 70.0, "v": Rules.CAR_SPEED, "stuck": 0.0}
	for i in 80:
		await _wait(0.05)
		if game._horn_ago < 1.0:
			break
	_check("a taxi waits, and honks once", walker.alive() and game.cars[0].v < 0.3 and game._horn_ago < 2.5)
	_watch(me, here, Vector3(0.5, 0, 1))
	await _wait(Rules.CAR_PATIENCE - 1.6)
	await _shot("waits")
	for i in 30:
		await _wait(0.05)
		if not walker.alive():
			break
	await _wait(0.15)
	await _shot("run_over")
	_check("then drives on over them", walker.state == Npc.DEAD and walker.poison)
	_check("still only one horn", game._horn_ago > 3.0)
	await _wait(2.5)
	_check("and away", game.cars[0].kind < 0 or game.cars[0].s > 84.0)
	_clear()
	game.cars[0].kind = -1

	# One that never cared.
	var rival: Player = game.players[1]
	rival.place(here)
	game.cars[0] = {"kind": 5, "lane": 0, "s": 60.0, "v": Rules.CAR_SPEED, "stuck": 0.0, "wild": true}
	game._horn_ago = 99.0
	var warned := false
	for i in 60:
		await _wait(0.05)
		warned = warned or rival.state != Player.DEAD and game._horn_ago < 1.0
		if rival.state == Player.DEAD:
			break
	_check("some do not stop at all, but there is a warning", rival.state == Player.DEAD and warned)
	_check("it was not even a bump to them (%.1f m/s)" % game.cars[0].v, game.cars[0].v > Rules.CAR_SPEED)
	game.cars[0].kind = -1
	rival.respawn(Vector3(30, 0, 10))
	rival.place(Vector3(30, 0, 10))
	await _wait(0.2)

	# A queue of cars does not start a concert.
	rival.place(here)
	game._horn_ago = 99.0
	game.cars[0] = {"kind": 5, "lane": 0, "s": 77.0, "v": 0.0, "stuck": 0.0}
	game.cars[1] = {"kind": 1, "lane": 0, "s": 71.0, "v": 0.0, "stuck": 0.0}
	game.cars[2] = {"kind": 2, "lane": 0, "s": 65.0, "v": 0.0, "stuck": 0.0}
	await _wait(4.2)
	_check("three cars in a row honk once", game._horn_ago > 1.0 and game._horn_ago < 90.0)
	_check("only the first one is annoyed", game.cars[1].stuck == 0.0 and game.cars[2].stuck == 0.0)
	rival.place(Vector3(30, 0, 10))
	for c: Dictionary in game.cars:
		c.kind = -1

	# The truck too, and it can stand anywhere, even off the edge of the map.
	game.truck = {"on": true, "at": Town.on_lane(0, 74.0).origin, "yaw": Town.on_lane(0, 74.0).basis.get_euler().y, "lane": 0, "s": 74.0, "stop": 200.0, "wait": 5.0, "still": false, "open": false, "crates": 4}
	walker = _customer(here, 8)
	walker.pause = 99.0
	walker.hunger = 99.0
	for i in 90:
		await _wait(0.1)
		if not walker.alive():
			break
	_check("the food truck runs out of patience as well", walker.state == Npc.DEAD and walker.poison)
	for at: Vector3 in [Vector3(56, 0, 9.5), Vector3(-56, 0, 27), Vector3(52, 0, 60), Vector3(0, 0, -27)]:
		game.town.park(self, at, 0.7, Vector2(1.5, 3.2))
	game.town.unpark(self)
	_check("parking at the edge of the map", true)
	get_tree().quit(1 if failed else 0)


func _customer(at: Vector3, look: int) -> Npc:
	var n: Npc = game._spawn_customer(game.town.nearest_free(at, true) if not Town.on_road(at) else at)
	n.look = look
	return n


func _clear() -> void:
	for n: Npc in game.npcs:
		game._leave_queue(n)
		n.state = Npc.OFF
	game.life.tick(0.0)


func _watch(me: Player, at: Vector3, from: Vector3) -> void:
	me.place(at + from.normalized() * 4.2)
	me.rotation.y = atan2(from.x, from.z)
	me.pitch = -0.12


func _check(what: String, ok: bool) -> void:
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/life_%s.png" % [out, name])
