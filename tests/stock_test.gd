extends Node
## Checks that everyone starts with nothing and that the cart shows what is left, with pictures of each cart at several levels:
## godot --path . res://tests/stock_test.tscn -- <folder>

var failed := false


func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var game: Node = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await _wait(0.6)
	game.start_solo(0, 3, 1)
	game._chaos_timer = 9999.0  # no tornado in the middle of this
	game.grab_mouse(false)
	_check("every cart starts empty", game.stalls.all(func(s: Stall) -> bool: return s.total() == 0))
	var me: Player = game.players[0]
	var cart: Stall = game.stalls[0]
	me.set_process_unhandled_input(false)
	for slot in [1, 2, 3]:  # keep the bots out of the pictures
		game.bots.erase(slot)
	for who in 4:
		cart.reset(who)
		cart.in_use = true
		me.who = who
		me.make_local()
		me.place(cart.station())
		me.rotation.y = cart.rotation.y
		me.pitch = -0.5
		var before := 99.0
		for amounts: Array in [[8, 6, 6], [10, 0, 0], [3, 0, 0], [0, 0, 0]]:
			cart.supply.assign([0, amounts[0], amounts[1], amounts[2], 0])
			await _wait(1.0)
			var now: float = float(cart._pile.multimesh.visible_instance_count) if who != Rules.LEE else cart._liquids[0].position.y * float(cart._liquids[0].visible)
			_check("%s shows less at %d servings" % [Text.who(who, "name"), cart.total()], now < before)
			before = now
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/s_%d_%02d.png" % [out, who, cart.total()])
	cart.supply[1] = 1
	cart.use_slot(0, 0.8)
	_check("cooking uses up a serving", cart.total() == 0)
	# No clock to beat, only a goal.
	game.clock = 2000.0
	await _wait(0.2)
	_check("nobody wins because time is up", game.winner < 0)
	game.clock = 0.0
	await _tacos(game, cart, me, out)
	get_tree().quit(1 if failed else 0)


## Click for a tortilla, wait, hold to carve: with the same calls the mouse makes.
func _tacos(game: Node, cart: Stall, me: Player, out: String) -> void:
	var info := Rules.CHARS[Rules.TITO]
	cart.reset(Rules.TITO)
	cart.in_use = true
	cart.supply[1] = 9
	game.station = {"act": "slot", "index": 1}
	var click := func() -> void:
		game.station = {"act": "slot", "index": 1}
		game.primary(true)
	click.call()
	_check("one click puts a tortilla on", cart.cook[1][0] >= 0.0 and game.prep_slot < 0 and cart.total() == 8)
	await _wait(info.from + 0.2)
	click.call()
	_check("then the button carves", game.prep_slot == 1 and cart.tray.is_empty())
	var start: float = cart.cook[1][0]
	while game.prep_amount() < 0.72:
		if game.prep_amount() < 0.4:
			me.rotation.y = cart.rotation.y
			me.pitch = -0.55
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/s_carve.png" % out)
	_check("the tortilla cooks on meanwhile", cart.cook[1][0] > start + 0.4)
	game.primary(false)
	_check("let go in the green: a perfect taco", cart.tray.size() == 1 and is_equal_approx(cart.tray[0][0], 1.0) and cart.cook[1][0] < 0.0)
	click.call()
	await _wait(info.from + 0.2)
	click.call()
	await _wait(0.15)
	game.primary(false)
	_check("hardly any meat: a poor one (%.2f)" % cart.tray[1][0], cart.tray.size() == 2 and cart.tray[1][0] < 0.65)
	click.call()
	await _wait(0.3)
	click.call()
	while game.prep_amount() < 0.72:
		await get_tree().process_frame
	game.primary(false)
	_check("a cold tortilla is somebody's complaint", cart.tray.size() == 3 and cart.tray[2][4] == Npc.RAW)
	click.call()
	cart.cook[1][0] = info.burnt + 0.1
	click.call()
	_check("a burnt one goes in the bin at once", cart.cook[1][0] < 0.0 and cart.tray.size() == 3 and game.prep_slot < 0)
	cart.tray.append(cart.tray[0].duplicate())
	click.call()
	await _wait(0.2)
	click.call()
	_check("no carving with nowhere to put it", game.prep_slot < 0 and cart.tray.size() == Rules.TRAY_MAX and cart.cook[1][0] >= 0.0)


func _check(what: String, ok: bool) -> void:
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
