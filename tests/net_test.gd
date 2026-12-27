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
		await get_tree().create_timer(55.0).timeout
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


func _play() -> void:
	await _wait_for("joined in the first free seat", func() -> bool: return game.my_slot == 2)
	if failed:
		return
	var stall: Stall = game.stalls[2]
	var me: Player = game.players[2]
	await _wait_for("own cart synced as Frank", func() -> bool: return stall.in_use and stall.who == Rules.FRANK and me.who == Rules.FRANK)
	await _wait_for("customers synced", func() -> bool: return game.npcs.filter(func(n: Npc) -> bool: return n.state != Npc.OFF).size() > 10)
	await _wait_for("host and bot visible", func() -> bool: return game.players[0].active and game.players[1].active and not game.players[3].active)
	me.place(Town.BINS[2] + Vector3(0, 0, -1.6))
	await get_tree().create_timer(0.4).timeout
	game.send("hold", 2, 0.0, "bin")
	await _wait_for("dug up a crate", func() -> bool: return me.carry == 1, 5.0)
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
		await _wait_for("paid", func() -> bool: return stall.money > 0, 3.0)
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
	await get_tree().create_timer(0.4).timeout
	game.send("cart")
	await _wait_for("pushing the cart", func() -> bool: return stall.carried and me.pushing, 3.0)
