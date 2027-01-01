extends Node
## Ruins food both ways and photographs it from the culprit's camera and a bystander's:
## godot --path . res://tests/sabotage_test.tscn -- <folder>

var game: Node
var out := ""
var failed := false


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await _wait(0.6)
	game.start_solo(0, 3, 1)
	game._chaos_timer = 9999.0  # no tornado in the middle of this
	game.grab_mouse(false)
	game.bots.clear()
	for i in [1, 2, 3]:
		game.players[i].place(Vector3(-20 - 2 * i, 0, 8))
	var me: Player = game.players[0]
	me.set_process_unhandled_input(false)
	for i in 4:
		game.stalls[i].supply[1] = 14
	var turn := 0
	for who: int in [Rules.LEE, Rules.TITO, Rules.FRANK, Rules.RAJ]:
		var victim: Stall = game.stalls[1]
		victim.reset(who)
		victim.in_use = true
		victim.supply[2] = 14
		var kind: String = ["pee", "poo", "poo", "pee"][turn]
		me.place(victim.position + victim.basis.z * 1.5 + victim.basis.x * 0.3)
		var to := victim.position - me.position
		me.rotation.y = atan2(-to.x, -to.z)
		me.pitch = -0.2
		await _wait(0.6)
		game.send("hold", 1, 0.0, kind)
		var long := Rules.PEE_SECONDS if kind == "pee" else Rules.POO_SECONDS
		var start: float = game.clock
		var seen := true
		for shot: float in ([0.35, 0.6] if kind == "pee" else [0.33, 0.62, 0.68]):
			while game.clock - start < shot * long:
				await get_tree().process_frame
			seen = seen and me._drama > 0.9 and me._person.visible
			await _shot("%d_%s_%d" % [turn, kind, shot * 100])
		while game.clock - start < long + 0.5:
			await get_tree().process_frame
		_check("%s ruins %s's food" % [kind, Text.who(who, "name")], victim.filth == (1 if kind == "pee" else 2))
		_check("seen from outside", seen)
		_check("back on their feet", me.relieving() == 0 and not me._person.visible)
		turn += 1
	# Money goes when a rival gets at the cart, and never for hurting customers.
	var cart: Stall = game.stalls[1]
	for s: Stall in game.stalls:
		s.money = 100
		s.spared = 0.0
	var crowd: Array = game.npcs.filter(func(n: Npc) -> bool: return n.kind == Npc.CUSTOMER and n.alive())
	game.hurt_npc(crowd[0], 500.0, 0)
	_check("killing a customer is free", crowd[0].state == Npc.DEAD and game.stalls[0].money == 100)
	me.place(cart.position + cart.basis.z * 1.5)
	var at_cart := cart.position - me.position
	me.rotation.y = atan2(-at_cart.x, -at_cart.z)
	for n: Npc in game.npcs:  # nobody in the way
		n.state = Npc.OFF
	me.swing_cooldown = 0.0
	game._attack(0)
	_check("a rival's punch costs the cart's owner", cart.flying and cart.money == 100 - Rules.CART_FINE)
	_check("and pays the rival", game.stalls[0].money == 100 + Rules.CART_FINE)
	game._wrecked(cart, 0)
	_check("but not twice in a row", cart.money == 100 - Rules.CART_FINE)
	cart.spared = 0.0
	game._wrecked(cart, 1)
	game._wrecked(cart, -1)
	_check("nor for accidents and bad weather", cart.money == 100 - Rules.CART_FINE)
	game._wrecked(cart, 0)
	_check("later it does again", cart.money == 100 - 2 * Rules.CART_FINE)
	await _wait(1.5)
	# From the side, watching somebody else.
	var culprit: Player = game.players[2]
	var mark: Stall = game.stalls[1]
	mark.filth = 0
	for kind: String in ["pee", "poo"]:
		culprit.place(mark.position + mark.basis.z * 1.5)
		me.place(mark.position + mark.basis.z * 2.6 + mark.basis.x * 2.4)
		var to := mark.position - me.position
		me.rotation.y = atan2(-to.x, -to.z)
		me.pitch = -0.02
		await _wait(0.4)
		game.act(2, "hold", 1, 0.0, kind)
		await _wait(1.6 if kind == "pee" else 2.7)
		await _shot("other_" + kind)
		await _wait(2.2)
	_check("dumping the stock cleans it", _dumped(mark))
	get_tree().quit(1 if failed else 0)


func _dumped(s: Stall) -> bool:
	s.dump()
	return s.filth == 0


func _check(what: String, ok: bool) -> void:
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/x_%s.png" % [out, name])
