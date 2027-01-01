extends Node
## Two-process check over localhost. Run one with `-- host` and one with `-- client`.
## The client restocks, cooks, serves, fights and sabotages through real network calls.

var game: Node3D
var role := "host"
var failed := false


func _ready() -> void:
	role = OS.get_cmdline_user_args()[0]
	game = load("res://main.tscn").instantiate()
	Online.wanted = false
	game.name = "Main"
	get_tree().root.add_child.call_deferred(game)
	await get_tree().create_timer(0.5).timeout
	game.hud.process_mode = Node.PROCESS_MODE_DISABLED
	game.hud.hide()
	if role == "host":
		game.host(1, 1, 0)
		game._seat(1, Rules.RAJ, true)  # so that Frank gets a free seat
		# Stand still next to the client's cart so that there is somebody to hit.
		while not game.peers.values().has(2):
			await get_tree().create_timer(0.1).timeout
		game._truck_timer = 8.0
		game._car_timer = 9999.0
		var me: Player = game.players[2]
		var left := 80.0
		var leaping := 0.0
		var ready_ult := false
		var used_ult := false
		while left > 0.0 and game.peers.values().has(2):
			await get_tree().create_timer(0.1).timeout
			left -= 0.1
			if game.truck.on and game.truck.s < 40.0:
				game.truck.s = 60.0
				game.truck.stop = 64.0
				game.truck.at = Town.on_lane(0, 60.0).origin
			if game.truck.open and not ready_ult:
				for id: String in ["smash", "plane"]:
					game.grant(2, Augments.find(id))
				game.tiers.assign([Augments.SILVER, Augments.SILVER, Augments.SILVER])
				me.xp = Rules.LEVELS[1]
				ready_ult = true
			if leaping > 0.0 and me.leap <= 0.0 and me.state == Player.OK:
				print("%s: the host saw it land" % ("PASS" if leaping > 1.5 else "FAIL"))
				for n: Npc in game.npcs:
					if n.kind == Npc.CUSTOMER and n.alive():
						game._kill_npc(n, -1, false, Vector3(5, 5, 2), 1 << Ragdoll.HEAD)
						break
			leaping = me.leap
			used_ult = used_ult or ready_ult and me.waits[2] > 1.0
			if used_ult and not game.tornado.on and me.state == Player.OK and game._last_chaos.is_empty():
				game.start_chaos("tornado")
				game.tornado.at = me.position + Vector3(6, 0, 0)
				game.tornado.goal = me.position
	else:
		game.menu.pick(Rules.FRANK)
		game.join("127.0.0.1")
		await _play()
	get_tree().quit(1 if failed else 0)


func _wait_for(what: String, condition: Callable, seconds := 15.0) -> void:
	var left := seconds
	while left > 0.0 and not condition.call():
		await get_tree().create_timer(0.1).timeout
		left -= 0.1
	var ok: bool = condition.call()
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _say(what: String, ok: bool) -> void:
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _play() -> void:
	await _wait_for("joined in the first free seat", func() -> bool: return game.my_slot == 2)
	if failed:
		return
	var stall: Stall = game.stalls[2]
	var me: Player = game.players[2]
	await _wait_for("own cart synced as Frank", func() -> bool: return stall.in_use and stall.who == Rules.FRANK and me.who == Rules.FRANK)
	await _wait_for("customers synced", func() -> bool: return game.npcs.filter(func(n: Npc) -> bool: return n.state != Npc.OFF).size() > 10)
	await _wait_for("host and bot visible", func() -> bool: return game.players[0].active and game.players[1].active and not game.players[3].active)
	await _wait_for("some of the rubbish is worth it", func() -> bool: return game.bins.any(func(n: int) -> bool: return n > 0) and game.bins.count(0) > 10)
	var full: int = range(game.bins.size()).filter(func(i: int) -> bool: return game.bins[i] > 0)[0]
	var amount: int = game.bins[full]
	me.place(game.town.nearest_free(Town.BINS[full].at))
	await get_tree().create_timer(0.4).timeout
	game.send("hold", full, 0.0, "bin")
	await _wait_for("dug up a crate", func() -> bool: return me.carry == Rules.T_SCRAPS and game.bins[full] == amount - 1, 5.0)
	me.place(stall.station())
	await get_tree().create_timer(0.4).timeout
	var before := stall.total()
	game.send("deposit")
	await _wait_for("loaded the cart", func() -> bool: return stall.total() == before + Rules.CRATE_SERVINGS and me.carry == 0, 3.0)
	game.send("slot", 0)
	await _wait_for("sausage on the grill", func() -> bool: return stall.cook[0][0] >= 0.0, 3.0)
	await _wait_for("first side done", func() -> bool: return stall.cook[0][0] >= 3.0)
	game.send("slot", 0)
	await _wait_for("flipped", func() -> bool: return stall.cook[0][1] > 0.0, 3.0)
	await _wait_for("second side done", func() -> bool: return stall.cook[0][0] >= 3.0)
	game.send("slot", 0)
	await _wait_for("perfect plate", func() -> bool: return stall.tray.size() == 1 and stall.tray[0][0] > 0.95, 3.0)
	await _wait_for("customer at the cart", func() -> bool: return game.front_customer(2) != null, 25.0)
	if game.front_customer(2):
		var order: int = game.front_customer(2).order
		for k in 2:
			if order & (1 << k):
				game.send("top", k)
		await _wait_for("toppings match", func() -> bool: return stall.tray and int(stall.tray[0][2]) == order, 3.0)
		game.send("serve")
		await _wait_for("paid", func() -> bool: return stall.money > 0 and me.xp >= Rules.XP_PLATE, 3.0)
	var victim: Player = game.players[0]
	me.place(victim.position + Vector3(1.5, 0, 0))
	me.rotation.y = PI / 2
	me.pitch = 0.0
	await get_tree().create_timer(0.4).timeout
	game.send("attack")
	await _wait_for("hit the host", func() -> bool: return victim.hp < Rules.HP, 3.0)
	var target: Stall = game.stalls[0]
	me.place(target.position + target.basis.x * 1.8)
	await get_tree().create_timer(0.4).timeout
	game.send("hold", 0, 0.0, "poo")
	await _wait_for("host sees who is doing it", func() -> bool: return me.relieving() == 2 and me.hold_index == 0, 2.0)
	await _wait_for("sabotaged the host's cart", func() -> bool: return target.filth == 2, 7.0)
	me.place(stall.station())
	me.rotation.y = stall.rotation.y
	await get_tree().create_timer(0.4).timeout
	game.send("cart")
	await _wait_for("pushing the cart", func() -> bool: return stall.carried and me.pushing, 3.0)
	# Get into the back of the food truck.
	game.send("cart")
	await _wait_for("parked the cart", func() -> bool: return not stall.carried, 3.0)
	await _wait_for("the food truck is in town", func() -> bool: return game.truck.on, 20.0)
	await _wait_for("it stops", func() -> bool: return game.truck.still, 20.0)
	me.place(game.truck_back())
	game.grab_mouse(false)  # nobody at the keyboard
	await get_tree().create_timer(0.2).timeout
	game.send("hold", 0, 0.0, "open")
	await _wait_for("opened it up", func() -> bool: return game.truck.open, 4.0)
	await get_tree().create_timer(0.3).timeout
	game.send("hold", 0, 0.0, "unload")
	await _wait_for("unloaded fresh food", func() -> bool: return me.carry == Rules.T_FRESH and game.truck.crates == Rules.TRUCK_CRATES - 1, 3.0)

	# Pockets, the ultimate, and a tornado.
	game.send("select", 0)
	await _wait_for("put it away", func() -> bool: return me.carry == 0 and me.bag[1] == [Player.CRATE, Rules.T_FRESH, Rules.CRATE_SERVINGS], 2.0)
	game.send("select", 1)
	await _wait_for("took it out again", func() -> bool: return me.carry == Rules.T_FRESH, 2.0)
	await _wait_for("has augments", func() -> bool: return me.got("smash") and me.keys[2] == Augments.find("plane"), 3.0)
	await _wait_for("and three more to choose from", func() -> bool: return me.offer.size() == 3, 3.0)
	var first: int = me.offer[1]
	game.send("reroll", 1)
	await _wait_for("swaps one", func() -> bool: return me.offer.size() == 3 and me.offer[1] != first and me.rerolled == 2, 3.0)
	var second: int = me.offer[1]
	game.send("reroll", 1)
	await get_tree().create_timer(0.4).timeout
	_say("but only once", me.offer[1] == second)
	game.send("augment", 2)
	await _wait_for("takes one", func() -> bool: return me.offer.is_empty() and me.augs.size() == 3, 3.0)
	game._power_key(1, true)
	game._power_key(1, false)
	await _wait_for("leaps", func() -> bool: return me.position.y > 1.5 and me.waits[1] > 6.0, 2.0)
	await _wait_for("lands", func() -> bool: return me.position.y < 0.3, 3.0)
	var dead := func() -> Array: return game.npcs.filter(func(n: Npc) -> bool: return n.corpse != null and n.corpse.cuts == 1 << Ragdoll.HEAD)
	await _wait_for("somebody loses their head here too", func() -> bool: return not dead.call().is_empty(), 3.0)
	await _wait_for("and ends up where the host has them", func() -> bool: return dead.call().any(func(n: Npc) -> bool: return n.state == Npc.DEAD and not n.corpse.moving and game.flat(n.corpse.middle(), n.net_position) < 1.3), 7.0)
	var lying: int = game.pickups.size()
	game.send("drop")
	await _wait_for("dropped it", func() -> bool: return me.carry == 0 and me.crates() == 0 and game.pickups.size() == lying + 1, 2.0)
	game.send("power", 2)
	await _wait_for("called the plane", func() -> bool: return me.waits[2] > 50.0 and game.hud.plane[1] > 0.0, 2.0)
	await _wait_for("the tornado takes us", func() -> bool: return game.tornado.on and me.state == Player.SWEPT, 12.0)
	var taken := me.position
	var last := [taken, 0.0]  # where they were a moment ago, and the furthest they went at once
	await _wait_for("up in the air", func() -> bool: return me.position.y > 3.0, 3.0)
	await _wait_for("down somewhere else", func() -> bool:
		last[1] = maxf(last[1], game.flat(me.position, last[0]))
		last[0] = me.position
		return me.state == Player.OK and me.position.y < 0.3 and last[1] > 12.0, 8.0)
	print("landed at %s, taken at %s, state %d" % [me.position, taken, me.state])
	await get_tree().create_timer(0.5).timeout
	_check_still(me)


func _check_still(me: Player) -> void:
	var ok: bool = me.state == Player.DEAD or game.town.is_free(me.position)
	failed = failed or not ok
	print("%s: standing on free ground" % ("PASS" if ok else "FAIL"))
