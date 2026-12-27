extends Node
## Pockets, opening hours, ultimates and disasters: godot --path . res://tests/chaos_test.tscn -- <folder>

var out := ""
var failed := false
var game: Node


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await _wait(0.5)
	await _start(Rules.FRANK)
	await _pockets()
	await _hours()
	await _frank()
	await _start(Rules.LEE)
	await _lee()
	await _start(Rules.RAJ)
	await _raj()
	await _start(Rules.FIZZ)
	await _fizz()
	await _start(Rules.FRANK)
	await _disasters()
	get_tree().quit(1 if failed else 0)


func _start(who: int) -> void:
	if game.playing:
		game.leave_match()
		await _wait(0.2)
	game.start_solo(who, 1, 1)
	game.bots.clear()  # the rival stands still
	game._chaos_timer = 9999.0
	game._truck_timer = 9999.0
	game._inspector_timer = 9999.0
	game._bomber_timer = 9999.0
	await _wait(0.3)


func _pockets() -> void:
	var me: Player = game.players[0]
	var cart: Stall = game.stalls[0]
	game.pickups.clear()
	me.place(game.town.nearest_free(cart.position + Vector3(9, 0, 0)))
	await _wait(0.1)
	for item: Array in [["crate", Rules.T_SCRAPS, 8], ["crate", Rules.T_FRESH, 7], ["weapon", Rules.W_PISTOL, 5]]:
		game.pickups.append({"kind": item[0], "arg": item[1], "at": me.position, "owner": -1, "count": item[2]})
		game._pick(0, 0)
	_check("three pockets hold two crates and a pistol", game.pickups.is_empty() and me.crates() == 2 and not me.has_room() and me.weapon == Rules.W_PISTOL and me.ammo == 5)
	await _tap(KEY_2)
	_check("2 takes out the first crate", me.held == 1 and me.carry == Rules.T_SCRAPS and me.carry_count == 8 and me.weapon == 0)
	await _tap(KEY_3)
	_check("3 takes out the second", me.carry == Rules.T_FRESH and me.carry_count == 7)
	await _shot("pockets")
	await _tap(KEY_Q)
	_check("Q drops only that one", me.carry == 0 and me.crates() == 1 and game.pickups.size() == 1 and game.pickups[0].arg == Rules.T_FRESH and game.pickups[0].count == 7)
	await _tap(KEY_1)
	_check("1 is bare hands", me.held == 0 and me.carry == 0 and me.weapon == 0)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	Input.parse_input_event(wheel)
	await _wait(0.1)
	_check("the wheel goes round", me.held == Player.BAG - 1)
	var before: PackedFloat32Array = me.pack()
	game.players[1].unpack(before)
	_check("a snapshot carries the pockets", game.players[1].bag == me.bag and game.players[1].held == me.held)
	game.players[1].empty_bag()
	game.players[1].slot = 1
	game.players[1].who = Rules.LEE
	game.hurt(me, 500.0, 1, Vector3.ZERO)
	_check("dying empties them", me.bag.all(func(b: Array) -> bool: return b[0] == Player.EMPTY) and game.pickups.size() == 3 and me.held == 0)
	me.state_time = 0.0
	await _wait(0.2)


func _hours() -> void:
	_check("opens at nine", is_equal_approx(Rules.hour_at(0.0), 9.0) and is_equal_approx(Rules.hour_at(Rules.OPEN_SECONDS), 21.0))
	_check("clock and hour agree", [10.0, 20.5, 22.0, 3.0, 8.5].all(func(h: float) -> bool: return absf(Rules.hour_at(Rules.clock_at(h)) - h) < 0.01))
	_check("customers by day", _customers() > 10)
	game.clock = Rules.clock_at(20.95)
	await _wait(2.0)
	_check("nobody queues after closing", game.npcs.all(func(n: Npc) -> bool: return n.kind != Npc.CUSTOMER or n.state not in [Npc.WANDER, Npc.QUEUE]))
	await _shot("closing")
	Engine.time_scale = 6.0
	await _wait(50.0)
	Engine.time_scale = 1.0
	for n: Npc in game.npcs:
		if n.kind == Npc.CUSTOMER and n.state not in [Npc.OFF, Npc.DEAD]:
			print("still here: state %d at %s" % [n.state, n.position])
	_check("empty streets at night (%d left)" % _customers(), _customers() == 0)
	await _shot("night")
	game.clock = Rules.OPEN_SECONDS + Rules.CLOSED_SECONDS - 0.5
	Engine.time_scale = 4.0
	await _wait(6.0)
	Engine.time_scale = 1.0
	_check("they come back in the morning (%d)" % _customers(), _customers() >= 4)


func _customers() -> int:
	return game.npcs.filter(func(n: Npc) -> bool: return n.kind == Npc.CUSTOMER and n.state not in [Npc.OFF, Npc.DEAD]).size()


## Puts the rival two metres in front of us, on open ground.
func _face_off(gap := 2.0) -> void:
	var me: Player = game.players[0]
	var rival: Player = game.players[1]
	rival.state = Player.OK
	rival.hp = 100.0
	me.place(Vector3(-15, 0, 10))
	me.rotation.y = 0.0
	me.pitch = 0.0
	me.cooldown = 0.0
	rival.place(Vector3(-15, 0, 10 - gap))
	await _wait(0.1)


func _frank() -> void:
	var me: Player = game.players[0]
	var rival: Player = game.players[1]
	await _face_off()
	game.act(0, "ability")
	_check("ketchup only stings (%d hp)" % rival.hp, rival.hp > 90.0 and rival.hp < 100.0)
	me.ult = 50.0
	await _tap(KEY_V)
	_check("no ultimate at half", me.ult_time == 0.0 and me.ult >= 50.0)
	me.ult = 100.0
	await _wait(0.1)
	await _shot("ult_ready")
	await _tap(KEY_V)
	_check("V starts the sausage", me.ult_time > 7.0 and me.ult < 1.0)
	await _face_off()
	game.act(0, "attack")
	await _wait(0.15)
	await _shot("sausage")
	_check("it launches people", rival.hp < 75.0 and rival.position.y > 0.2)
	me.ult_time = 0.05
	await _wait(0.2)
	await _face_off()
	game.act(0, "ability")
	_check("and then it is over", rival.hp > 90.0)


func _lee() -> void:
	var me: Player = game.players[0]
	await _face_off(8.0)
	me.ult = 100.0
	await _tap(KEY_V)
	_check("noodles tie up a rival 8 m away", game.players[1].state == Player.TIED and me.ult < 10.0)
	await _shot("noodles")


func _raj() -> void:
	await _face_off(5.0)
	game.players[0].ult = 100.0
	await _tap(KEY_V)
	await _wait(1.0)
	_check("gas everywhere (%d clouds)" % game._clouds.size(), game._clouds.size() >= 10)
	await _shot("vindaloo")
	await _wait(1.5)
	_check("it knocks out the rival, not Raj", game.players[0].state == Player.OK and game.players[1].state == Player.STUN)


func _fizz() -> void:
	var me: Player = game.players[0]
	await _face_off()
	me.ult = 100.0
	await _tap(KEY_V)
	game.act(0, "ability")
	_check("full spray without shaking", me.ult_time > 9.0 and me.charge < 0.0 and game.players[1].hp < 80.0)
	me.place(Vector3(-15, 0, 20))
	me.velocity = Vector3.ZERO
	await _wait(0.3)
	var from := me.position
	_key(KEY_W, true)
	await _wait(1.0)
	_key(KEY_W, false)
	_check("runs like mad (%.1f m/s)" % from.distance_to(me.position), from.distance_to(me.position) > 6.0)


func _disasters() -> void:
	var me: Player = game.players[0]
	var cart: Stall = game.stalls[0]
	cart.supply[1] = 12
	me.place(game.town.nearest_free(cart.position + Vector3(1.5, 0, 1.5)))
	game.start_chaos("tornado")
	game.tornado.at = cart.position + Vector3(0, 0, 14)
	game.tornado.goal = cart.position
	var spot := me.position
	me.place(Vector3(0, 0, -8))
	me.rotation.y = 0.0
	me.pitch = 0.12
	game.tornado.at = Vector3(3, 0, -24)
	await _wait(0.4)
	game.hud.hide()
	await _shot("far")
	game.hud.show()
	me.place(spot)
	game.tornado.at = cart.position + Vector3(0, 0, 14)
	game.tornado.goal = cart.position
	me.rotation.y = PI
	await _wait(0.5)
	await _shot("tornado")
	var cart_from := cart.position
	var me_from := me.position
	var t := 0.0
	while t < 6.0 and not (me.state == Player.SWEPT and cart.swept > 0.0):
		await _wait(0.05)
		t += 0.05
	_check("it takes me and my cart", me.state == Player.SWEPT and cart.swept > 0.0)
	await _wait(1.0)
	_check("up in the air (%.1f and %.1f m)" % [me.position.y, cart.position.y], me.position.y > 1.5 and cart.position.y > 1.0)
	await _shot("swept")
	game.tornado.left = 2.2
	await _wait(6.0)
	_check("both land somewhere else (%d and %d m away)" % [_flat(me.position, me_from), _flat(cart.position, cart_from)], _flat(me.position, me_from) > 12.0 and _flat(cart.position, cart_from) > 12.0)
	_check("in one piece, on the ground", me.state == Player.OK and me.position.y < 0.3 and cart.position.y < 0.1 and not cart.flying and game.town.is_free(cart.position) and cart.usable())
	_check("the tornado blows itself out", not game.tornado.on)

	me.place(game.town.nearest_free(cart.position + Vector3(1.5, 0, 1.5)))
	game.start_chaos("quake")
	var high := 0.0
	for i in 30:
		await _wait(0.05)
		high = maxf(high, cart.position.y)
	_check("the earthquake makes carts hop (%.2f m)" % high, high > 0.15)
	await _wait(4.0)
	game.pickups.clear()
	game.start_chaos("weapons")
	_check("five weapons at the sale", game.pickups.size() == 5)
	var rate: float = game.going_rate(4)
	game.start_chaos("payday")
	_check("payday pays double", is_equal_approx(game.going_rate(4), rate * 2.0) and game.double_left > 20.0)
	game.start_chaos("zombies")
	_check("the dead come for everyone", game.npcs.filter(func(n: Npc) -> bool: return n.kind == Npc.ZOMBIE and n.alive()).size() >= 4)
	me.pitch = 0.5
	game.start_chaos("rockets")
	await _wait(1.8)
	_check("rockets are falling", not game._shells.is_empty())
	await _shot("rockets")
	await _wait(3.0)
	_check("and explode on the ground", game._shells.size() < 5)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _tap(code: Key) -> void:
	_key(code, true)
	await _wait(0.05)
	_key(code, false)
	await _wait(0.05)


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _check(what: String, ok: bool) -> void:
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/c_%s.png" % [out, name])
