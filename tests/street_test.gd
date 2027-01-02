extends Node
## Levels, rubbish, hidden guns, traffic, ducking and the keys at the cart: godot --path . res://tests/street_test.tscn -- <folder>

var out := ""
var failed := false
var game: Node


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await _wait(0.5)
	game.start_solo(Rules.FRANK, 3, 1)
	game.bots.clear()
	for timer: String in ["_truck_timer", "_spawn_timer", "_car_timer"]:
		game.set(timer, 9999.0)
	for n: Npc in game.npcs:
		n.state = Npc.OFF
	await _wait(0.3)
	var me: Player = game.players[0]
	var rival: Player = game.players[1]
	var cart: Stall = game.stalls[0]

	# The map.
	var town: Town = game.town
	var all: Array = Town.HIDEOUTS + Town.STARTS + Town.EXITS + [Npc.doorway(0), Npc.doorway(1)] + Town.BINS.map(func(b: Dictionary) -> Vector3: return b.at)
	var lost := all.filter(func(at: Vector3) -> bool:
		var way := town.path(Vector3(0, 0, 9), town.nearest_free(at))
		return town.nearest_free(at).distance_to(at) > 1.6 or at.distance_to(Vector3(0, 0, 9)) > 3.0 and (way.is_empty() or way[-1].distance_to(at) > 2.6))
	_check("everything can be walked to %s" % [lost], lost.is_empty())

	# Rubbish.
	var full: int = game.bins.size() - game.bins.count(0)
	_check("only some of the rubbish is worth it (%d of %d)" % [full, game.bins.size()], full == 4 + Rules.BINS_EXTRA)
	var before: Array = game.bins.duplicate()
	var spot: int = range(before.size()).filter(func(i: int) -> bool: return before[i] > 0)[0]
	me.place(town.nearest_free(Town.BINS[spot].at))
	while game.bins[spot] > 0:
		me.hold_kind = "bin"
		me.hold_index = spot
		game._hold_done(0)
		me.empty_bag()
	_check("it runs out", game.bins.size() - game.bins.count(0) == full - 1)
	await _heaps(game, me, cart)
	game._restock_timer = 0.1
	await _wait(0.4)
	_check("some turns up somewhere else", game.bins.size() - game.bins.count(0) == full and game.bins[spot] == 0)

	# Levels.
	_check("starts at level 1, without augments", me.level() == 1 and me.augs.is_empty() and me.offer.is_empty())
	for k in 3:
		game.act(0, "power", k)
	_check("nothing happens on the three keys", me.waits.max() <= 0.0)
	me.xp = Rules.LEVELS[1] - 1.0
	game._learn(0, 2.0)
	_check("serving levels up", me.level() == 2)
	_check("the bar starts again", Rules.level_progress(me.xp) < 0.05 and Rules.level_progress(99999.0) == 1.0)
	await _wait(0.1)
	_check("and there is something to choose", me.offer.size() == 3)

	# Cooking works as it always did: the toppings are clicked, and Q only drops things.
	me.place(cart.station())
	me.rotation.y = cart.rotation.y
	cart.tray = [[1.0, Rules.T_SCRAPS, 0, 0]]
	await _wait(0.2)
	await _tap(KEY_Q)
	await _tap(KEY_F)
	_check("Q and F leave the plate alone", int(cart.tray[0][2]) == 0)
	cart.tray.clear()

	# One crate at a time.
	cart.supply.fill(0)
	for tier: int in [Rules.T_FRESH, Rules.T_SCRAPS]:
		me.held = me.find(0)
		me.carry = tier
		me.carry_count = Rules.CRATE_SERVINGS
	game.act(0, "deposit")
	_check("only the crate in hand goes on the cart (%s)" % [cart.supply], cart.supply[Rules.T_SCRAPS] == Rules.CRATE_SERVINGS and cart.total() == Rules.CRATE_SERVINGS and me.crates() == 1 and me.held == 0)
	game.act(0, "deposit")
	_check("the other stays in the pocket until it is taken in hand", cart.total() == Rules.CRATE_SERVINGS and me.crates() == 1)
	game.act(0, "select", me.find(Player.CRATE))
	game.act(0, "deposit")
	_check("and then it goes on too", cart.supply[Rules.T_FRESH] == Rules.CRATE_SERVINGS and me.crates() == 0)

	# Ducking.
	me.place(Vector3(0, 0, 9))
	_key(KEY_CTRL, true)
	await _wait(0.4)
	_check("Ctrl ducks", me.ducking and get_viewport().get_camera_3d().global_position.y < 1.3)
	_key(KEY_CTRL, false)
	await _wait(0.4)
	_check("and up again", not me.ducking and me.tall() > 1.5)

	# Coming back.
	cart.position = Town.STARTS[0]
	game.hurt(me, 500.0, 1, Vector3.ZERO)
	me.state_time = 0.0
	await _wait(0.3)
	_check("the dead come back away from their cart (%.0f m)" % _flat(me.position, cart.position), me.state == Player.OK and _flat(me.position, cart.position) >= Rules.RESPAWN_AWAY - 1.0)

	# Guns.
	game.pickups.clear()
	game._guns_timer = 0.0
	await _wait(0.2)
	_check("no guns at first", game.pickups.is_empty())
	game.clock = Rules.GUNS_FROM + 1.0
	await _wait(0.2)
	_check("later there is one, hidden", game.pickups.size() == 1 and game.pickups[0].kind == "weapon" and game.pickups[0].arg == Rules.W_PISTOL)
	for i in 5:
		game._guns_timer = 0.0
		await _wait(0.05)
	_check("never more than two", game.pickups.size() == Rules.GUNS_LYING)

	# Traffic.
	game.cars[0] = {"kind": 5, "lane": 0, "s": 60.0, "v": Rules.CAR_SPEED, "stuck": 0.0}
	var here := Town.on_lane(0, 82.0).origin
	rival.place(here)
	await _wait(5.0)
	var gap: float = 82.0 - game.cars[0].s
	_check("a taxi stops for people (%.1f m away)" % gap, gap > 2.3 and gap < 5.0 and rival.hp > 99.0)
	me.place(here + Vector3(-3, 0, 5.5))
	me.rotation.y = 0.2
	await _shot("taxi")
	rival.place(Vector3(20, 0, 10))
	cart.position = here
	await _wait(7.0)
	_check("a cart in the way gets pushed aside", _flat(cart.position, here) > 1.5)
	await _wait(1.0)
	_check("and it drives on", game.cars[0].s > 82.0 or game.cars[0].kind < 0)

	# People out of the subway.
	game.clock = 30.0
	game._spawn_timer = 0.0
	var seen := false
	for i in 80:
		await _wait(0.1)
		seen = seen or game.npcs.any(func(n: Npc) -> bool: return n.stairs > 0.3)
	_check("customers come up the subway stairs", seen)
	get_tree().quit(1 if failed else 0)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _tap(code: Key) -> void:
	_key(code, true)
	await _wait(0.06)
	_key(code, false)
	await _wait(0.1)


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


## Bags and boxes are in the way while they are there. Where they were, you can walk and park.
func _heaps(game: Node, me: Player, cart: Stall) -> void:
	var keep: Array = game.bins.duplicate()
	var home := cart.position
	var bad := []
	for there: bool in [true, false, true, false]:
		for i in Town.BINS.size():
			game.bins[i] = Town.FULL[Town.BINS[i].kind] if there else 0
		await _wait(0.15)
		for i in Town.BINS.size():
			var at: Vector3 = Town.BINS[i].at
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 3, 0), at + Vector3(0, 0.3, 0), 1)
			var bump: bool = not game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
			var wanted: bool = there or Town.BINS[i].kind not in Town.SOFT
			if game.town.is_free(at) == wanted or game.town.is_free(at, true) == wanted or bump != wanted:
				bad.append([i, Town.BINS[i].kind, there])
	_check("heaps of rubbish are in the way, flat ones are not %s" % [bad], bad.is_empty())
	# Right over where the bags were, with the cart.
	var spot: Vector3 = Town.BINS[5].at
	cart.position = spot + Vector3(-1.8, 0, 0)
	me.place(spot + Vector3(-3.4, 0, 0))
	me.rotation.y = -PI / 2
	cart.pusher = 0
	_key(KEY_W, true)
	var start := me.position.x
	await _wait(1.3)
	_key(KEY_W, false)
	_check("the cart goes over them (%.1f m)" % (me.position.x - start), me.position.x > spot.x)
	cart.pusher = -1
	cart.position = spot
	_check("nothing is thrown away on top of a cart", not game._clear_of(5) and game._clear_of(6))
	cart.position = home
	for i in keep.size():
		game.bins[i] = keep[i]
	me.place(game.town.nearest_free(Town.BINS[5].at))
	await _wait(0.1)


func _check(what: String, ok: bool) -> void:
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/s_%s.png" % [out, name])
