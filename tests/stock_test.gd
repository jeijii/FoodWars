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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
			var now: float = float(cart._pile.multimesh.visible_instance_count) if who in [Rules.FRANK, Rules.RAJ] else cart._liquids[0].position.y * float(cart._liquids[0].visible)
			_check("%s shows less at %d servings" % [Text.who(who, "name"), cart.total()], now < before)
			before = now
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/s_%d_%02d.png" % [out, who, cart.total()])
	cart.supply[1] = 1
	cart.use_slot(0, 0.8)
	_check("cooking uses up a serving", cart.total() == 0)
	get_tree().quit(1 if failed else 0)


func _check(what: String, ok: bool) -> void:
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
