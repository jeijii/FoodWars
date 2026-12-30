extends Node
## Jacks the food truck, drives it home and unloads it: godot --path . res://tests/truck_test.tscn -- <folder>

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
	game.truck.at = Town.on_lane(0, 60.0).origin
	game.truck.yaw = -PI / 2
	await _wait(0.3)
	for i in 3:
		game._hurt_truck(20.0)
	_check("hitting it drops nothing", game.pickups.is_empty() and game.truck.crates == Rules.TRUCK_CRATES)
	me.place(_beside(-1.8, 1.0))
	me.rotation.y = game.truck.yaw - PI / 2
	me.pitch = 0.0
	await _wait(0.1)
	_check("offers to throw the driver out", game.focus.get("hold", "") == "jack")
	await _shot("offer")
	_key(KEY_E, true)
	await _wait(0.6)
	var stopped: Vector3 = game.truck.at
	await _wait(0.5)
	_check("it stops while he is dragged out", stopped.distance_to(game.truck.at) < 0.1)
	await _wait(0.8)
	_key(KEY_E, false)
	_check("at the wheel", me.driving and game.truck.driver == 0)
	_check("the driver runs away", game.npcs.any(func(n: Npc) -> bool: return n.state == Npc.FLEE))
	await _wait(0.4)
	await _shot("driving")
	var from: Vector3 = game.truck.at
	_key(KEY_W, true)
	await _wait(1.6)
	var ahead := Vector3(-sin(me.drive_yaw), 0, -cos(me.drive_yaw))
	_check("W drives forward (%.1f m)" % from.distance_to(game.truck.at), from.distance_to(game.truck.at) > 6.0 and (game.truck.at - from).normalized().dot(ahead) > 0.9)
	var yaw: float = game.truck.yaw
	_key(KEY_A, true)
	await _wait(0.6)
	_key(KEY_A, false)
	_check("A steers left", wrapf(game.truck.yaw - yaw, -PI, PI) > 0.3)
	await _wait(3.0)
	_check("walls stop it", Vector2(me.velocity.x, me.velocity.z).length() < 12.0 and absf(game.truck.at.x) < Town.HALF_X and absf(game.truck.at.z) < Town.HALF_Z)
	await _shot("wall")
	_key(KEY_W, false)

	# Run somebody over.
	game.act(0, "exit")
	await _wait(0.2)
	_check("out again, next to it", not me.driving and game.truck.driver == game.NOBODY and game.truck_gap(me.position) < 2.0 and game.town.is_free(me.position))
	game.truck.at = Vector3(-14, 0, 2)
	game.truck.yaw = -PI / 2
	game._jack(0)
	var victim: Npc = game.npcs.filter(func(n: Npc) -> bool: return n.kind == Npc.CUSTOMER and n.alive())[0]
	victim.position = Vector3(-2, 0, 2)
	victim.state = Npc.STUN
	victim.timer = 9.0
	_key(KEY_W, true)
	await _wait(1.9)
	_key(KEY_W, false)
	_check("customers get run over", victim.state == Npc.DEAD)
	await _shot("splat")

	# A rival can take it.
	await _wait(1.6)
	rival.place(_beside(1.8, 0))
	game.act(1, "hold", 0, 0.0, "jack")
	await _wait(1.8)
	_check("a rival can throw you out", rival.driving and not me.driving and game.truck.driver == 1)
	game.act(1, "exit")
	cart.position = game.town.nearest_free(_beside(-3.5, 0))
	me.place(_beside(-1.8, 1.0))
	await _wait(0.2)
	_check("parked: offers the food, or to drive", game.focus.get("hold", "") == "unload" and game.focus.get("alt_hold", "") == "jack")
	await _shot("unload")
	_key(KEY_E, true)
	await _wait(1.0)
	_key(KEY_E, false)
	_check("a crate of fresh food", me.carry == Rules.T_FRESH and game.truck.crates == Rules.TRUCK_CRATES - 1)
	game.act(0, "deposit")
	_check("on the cart", cart.supply[Rules.T_FRESH] == Rules.CRATE_SERVINGS and not cart.is_dirty())
	game._jack(0)
	await _wait(0.2)
	game.hurt(me, 500.0, 1, Vector3.ZERO)
	await _wait(0.2)
	_check("dying lets go of the wheel", me.state == Player.DEAD and not me.driving and game.truck.driver == game.NOBODY)
	game.truck.left = 0.1
	await _wait(0.3)
	_check("towed away in the end", not game.truck.on)
	get_tree().quit(1 if failed else 0)


## So far to the right of the truck and behind its middle.
func _beside(x: float, z: float) -> Vector3:
	return game.truck.at + Basis(Vector3.UP, game.truck.yaw) * Vector3(x, 0, z)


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
	get_viewport().get_texture().get_image().save_png("%s/t_%s.png" % [out, name])
