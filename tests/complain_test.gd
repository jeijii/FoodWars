extends Node
## What customers do when they do not like it. tests/quiet/run.sh res://tests/complain_test.tscn -- <folder>

const GRIPES: Array[String] = ["spit", "throw", "stomp", "kick", "rant", "fume", "shrug"]

var out := ""
var failed := false
var game: Node


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await _wait(0.5)
	game.start_solo(Rules.LEE, 1, 1)
	game.bots.clear()
	game._spawn_timer = 9999.0
	game._car_timer = 9999.0
	game._truck_timer = 9999.0
	await _wait(0.2)
	for n: Npc in game.npcs:
		n.state = Npc.OFF
	var me: Player = game.players[0]
	var cart: Stall = game.stalls[0]
	for what: String in Npc.GRIEVANCES:
		for i in Npc.REMARKS:
			_check("%s %d has words" % [what, i + 1], Text.has("complaints.%s_%d" % [what, i + 1]))

	# What goes wrong on the heat.
	var c: Dictionary = Rules.CHARS[Rules.FRANK]
	var fine: float = (c.from + c.to) / 2.0
	_check("raw", Rules.cook_fault(c, fine, 0.1) == Npc.RAW)
	_check("burnt", Rules.cook_fault(c, c.burnt, fine) == Npc.BURNT)
	_check("neither", Rules.cook_fault(c, fine, fine) == -1)

	for dish: Array in [[[1.0, 1, 0, 0, -1], true, -1], [[0.3, 1, 0, 0, Npc.RAW], true, Npc.RAW], [[0.2, 1, 0, 0, Npc.BURNT], false, Npc.BURNT], [[0.3, 1, 0, 0], true, Npc.BAD], [[1.0, 1, 0, 0, -1], false, Npc.WRONG], [[0.6, 1, 0, 0, Npc.RAW], true, Npc.MEH]]:
		_check("%s %s: %s" % [dish[0], "right" if dish[1] else "wrong", "happy" if dish[2] < 0 else Npc.GRIEVANCES[dish[2]]], game._grievance(dish[0], dish[1]) == dish[2])

	# Serve one, all the way.
	var eater := _customer(cart, 0)
	var second := _customer(cart, 1)
	second.order = 0
	eater.order = 0
	me.place(cart.station())
	me.rotation.y = cart.rotation.y
	me.pitch = -0.05
	await _wait(0.5)
	cart.tray = [[0.2, Rules.T_SCRAPS, 0, 0, Npc.BURNT]]
	var money := cart.money
	game.act(0, "serve")
	_check("pays all the same", cart.money > money and eater.state == Npc.EAT and eater.emote == Npc.E_NONE)
	await _wait(0.9)
	await _shot("eats")
	_check("steps aside to eat", absf(cart.to_local(eater.position).x) > 0.7)
	money = cart.money
	await _wait(0.9)
	_check("then complains", eater.state == Npc.COMPLAIN and eater.grievance == Npc.BURNT and eater.emote == Npc.E_ANGRY)
	_check("the next one is at the counter", game.front_customer(0) == second)
	await _wait(3.0)
	_check("and walks off", eater.state == Npc.WANDER)
	_check("it costs nothing more", cart.money == money)
	second.patience = 0.05
	await _wait(0.4)
	_check("nobody likes to wait", second.state == Npc.COMPLAIN and second.grievance == Npc.SLOW and second.gripe in Npc.DOES[Npc.SLOW])
	second.state = Npc.OFF
	eater.state = Npc.OFF

	# Ruined food gives nothing away beforehand.
	var victim := _customer(cart, 0)
	victim.order = 0
	await _wait(0.2)
	cart.tray = [[1.0, Rules.T_SCRAPS, 0, 1, -1]]
	game.act(0, "serve")
	_check("ruined food looks like any other", victim.emote == Npc.E_HAPPY and victim.poison)
	victim.state = Npc.OFF

	# Every one of them, seen from the counter, in the middle of it.
	for g in GRIPES.size():
		me.place(cart.to_global(Vector3(-1.5, 0, -2.0)))
		me.rotation.y = cart.rotation.y - 1.75
		me.pitch = -0.1
		var n := _customer(cart, 0)
		n.position = cart.to_global(Vector3(0.9, 0, -1.6))
		n.order = Rules.LEE
		n.owner_slot = 0
		for what: int in Npc.DOES:
			if g in Npc.DOES[what]:
				n.grievance = what
		game._leave_queue(n)
		game._complain(n, 0)
		n.gripe = g
		n.timer = Npc.GRIPE_SECONDS[g]
		var packed := PackedFloat32Array()
		n.pack_into(packed)
		var copy := Npc.new()
		add_child(copy)
		copy.setup(63)
		copy.unpack(packed, 0)
		_check("%s gets to the others" % GRIPES[g], copy.gripe == g and copy.state == Npc.COMPLAIN and absf(copy.timer - n.timer) < 0.01)
		copy.free()
		await _wait([1.2, 1.1, 1.0, 1.1, 1.0, 1.0, 0.9][g])
		await _shot(GRIPES[g])
		await _wait(2.4)
		_check("%s ends" % GRIPES[g], n.state == Npc.WANDER)
		n.state = Npc.OFF

	# A queue against a wall bends, and everybody has a place of their own.
	for turn in 8:
		cart.rotation.y = turn * TAU / 8.0
		cart.position = game.town.nearest_free(Vector3(-20 + turn * 5, 0, 13))
		await _wait(0.1)
		var line: Array = game._line(cart)
		var ok := game.flat(line[0], cart.position) < 2.3 as bool
		for i in line.size():
			ok = ok and game.town.is_free(line[i], true)
			for k in i:
				ok = ok and game.flat(line[i], line[k]) > 0.7
		_check("queue %d has room %s" % [turn, "" if ok else str([cart.position, line])], ok)
	get_tree().quit(1 if failed else 0)


func _customer(cart: Stall, place: int) -> Npc:
	var n: Npc = game._spawn_customer(cart.queue_spot(place))
	n.state = Npc.QUEUE
	n.stall = cart.slot
	n.patience = 40.0
	n.timer = 25.0
	game._queues[cart.slot].append(n.index)
	return n


func _check(what: String, ok: bool) -> void:
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/gripe_%s.png" % [out, name])
