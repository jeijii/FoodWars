extends Node
## The food truck: it stops, somebody opens the back and helps themselves. godot --path . res://tests/truck_test.tscn -- <folder>

var out := ""
var failed := false
var game: Node


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await _wait(0.5)
	game.start_solo(Rules.FRANK, 1, 1)
	game._car_timer = 9999.0  # nobody else on the road
	game.bots.clear()  # the rival stands still
	await _wait(0.3)
	var me: Player = game.players[0]
	var rival: Player = game.players[1]
	var cart: Stall = game.stalls[0]
	_check("nothing fresh lies about", game.pickups.all(func(p: Dictionary) -> bool: return p.kind != "crate"))
	for i in 200:
		game.pickups.clear()
		game._spawn_pickup()
		if game.pickups[0].kind == "crate":
			_check("found a crate in the street", false)
	game.pickups.clear()
	var fresh := 0
	for i in Town.BINS.size():
		me.place(game.town.nearest_free(Town.BINS[i].at))
		game.bins[i] = 1
		me.hold_kind = "bin"
		me.hold_index = i
		game._hold_done(0)
		fresh += int(me.carry != Rules.T_SCRAPS)
		me.carry = 0
	_check("bins only have scraps", fresh == 0)

	game._truck_timer = 0.0
	await _wait(0.2)
	game.truck.s = 60.0
	game.truck.stop = 66.0
	game.truck.at = Town.on_lane(0, 60.0).origin
	game.truck.yaw = Town.on_lane(0, 60.0).basis.get_euler().y
	await _wait(0.4)
	_behind(me)
	await _wait(0.1)
	_check("nothing to open while it drives", not game.truck.still and game.focus.get("hold", "") != "open")
	await _wait(1.6)
	_check("it stops", game.truck.still)
	game._dent_truck()
	_check("hitting it drops nothing", game.pickups.is_empty() and game.truck.crates == Rules.TRUCK_CRATES)
	me.place(game.truck.at + Basis(Vector3.UP, game.truck.yaw) * Vector3(-1.8, 0, 0))
	await _wait(0.1)
	_check("the side does not open", game.focus.get("hold", "") != "open")
	_behind(me)
	await _wait(0.2)
	_check("the back does", game.focus.get("hold", "") == "open")
	await _shot("closed")
	_key(KEY_E, true)
	await _wait(1.3)
	_key(KEY_E, false)
	_check("open", game.truck.open)
	await _wait(0.5)
	_check("offers the food", game.focus.get("hold", "") == "unload")
	await _shot("open")
	_check("people walk round it", not game.town.is_free(game.truck.at, true) and game.town.is_free(game.truck_back(), true))
	_key(KEY_E, true)
	await _wait(1.0)
	_key(KEY_E, false)
	_check("a crate of fresh food", me.carry == Rules.T_FRESH and game.truck.crates == Rules.TRUCK_CRATES - 1)
	await _wait(0.2)
	await _shot("taken")
	cart.position = game.town.nearest_free(me.position + Vector3(0, 0, 4))
	me.place(cart.station())
	game.act(0, "deposit")
	_check("on the cart", cart.supply[Rules.T_FRESH] == Rules.CRATE_SERVINGS and not cart.is_dirty())
	cart.position = Vector3(-30, 0, 9)

	# Anybody can.
	rival.place(game.truck_back())
	game.act(1, "hold", 0, 0.0, "unload")
	await _wait(1.0)
	_check("a rival takes one too", rival.carry == Rules.T_FRESH and game.truck.crates == Rules.TRUCK_CRATES - 2)
	rival.place(Vector3(20, 0, 9))
	me.place(game.truck_back() + Vector3(0, 0, 5))
	game.truck.wait = 0.1
	await _wait(0.8)
	_check("then it drives off and shuts the doors", not game.truck.still and not game.truck.open and game.town.is_free(game.truck.at, true))
	_check("with what is left", game.truck.crates == Rules.TRUCK_CRATES - 2)

	# A bot does it by itself.
	game.truck.wait = 20.0
	game.truck.stop = game.truck.s
	rival.carry = 0
	rival.place(game.truck.at + Basis(Vector3.UP, game.truck.yaw) * Vector3(3, 0, -7))  # in front of it, so it has to walk round
	rival.is_bot = true
	var bot := Bot.new(game, 1, 1)
	game.bots[1] = bot
	bot._start("truck", 30.0)
	for i in 80:
		await _wait(0.1)
		if rival.carry == Rules.T_FRESH or rival.crates() > 0:
			break
		if bot._job.is_empty():
			bot._start("truck", 30.0)
	_check("bots know how", rival.carry == Rules.T_FRESH or rival.crates() > 0)
	get_tree().quit(1 if failed else 0)


func _behind(me: Player) -> void:
	me.place(game.truck_back() + Vector3(0, 0, 0.4).rotated(Vector3.UP, game.truck.yaw))
	me.rotation.y = game.truck.yaw
	me.pitch = 0.0


func _check(what: String, ok: bool) -> void:
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/truck_%s.png" % [out, name])
