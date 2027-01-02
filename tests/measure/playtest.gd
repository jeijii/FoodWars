extends Node
## Plays through the main moments with a real camera and saves pictures:
## godot --path . res://tests/measure/playtest.tscn -- <folder> [character]

var game: Node
var out := ""
var me: Player
var cart: Stall


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var who := int(args[1]) if args.size() > 1 else 0
	game = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await _wait(0.6)
	game.menu.pick(who)
	await _wait(0.6)
	await _shot("menu")
	game.start_solo(who, 3, 1)
	game._chaos_timer = 9999.0  # no tornado in the middle of this
	me = game.players[0]
	cart = game.stalls[0]
	game.grab_mouse(false)
	me.set_process_unhandled_input(false)
	await _wait(1.5)
	await _shot("start")
	# The cart starts empty; skip the walk to the bin here.
	cart.supply[1] = 13
	# Cook three, with the crosshair on the first one.
	for i in 3:
		_aim(cart.to_global(Props.slot_pos(i)))
		await _wait(0.25)
		if Rules.CHARS[who].prep and who != Rules.TITO:
			game.primary(true)
			await _wait(Rules.CHARS[who].prep_seconds * 0.5)
			if i == 1:
				await _shot("prep")
			await _wait(Rules.CHARS[who].prep_seconds * 0.32)
			game.primary(false)
		else:
			game.primary(true)
		await _wait(0.4)
	_aim(cart.to_global(Props.slot_pos(1)))
	await _wait(Rules.CHARS[who].from - 0.9)
	await _shot("cooking")
	for turn in 2:
		for i in 3:
			if cart.cook[i][0] > 0.0 and cart.tray.size() < 4:
				_aim(cart.to_global(Props.slot_pos(i)))
				await _wait(0.12)
				game.primary(true)
				if who == Rules.TITO:
					await _wait(Rules.CHARS[who].prep_seconds * 0.75)
					if i == 1:
						await _shot("prep")
					game.primary(false)
		await _wait(Rules.CHARS[who].from + 0.2 if Rules.CHARS[who].flip else 0.1)
	for i in 100:
		if game.front_customer(0):
			break
		await _wait(0.2)
	var customer: Npc = game.front_customer(0)
	if customer:
		for k in 2:
			if customer.order & (1 << k):
				_aim(cart.to_global(Props.top_pos(k) + Vector3(0, 0.1, 0)))
				await _wait(0.2)
				game.primary(true)
		_aim(customer.position + Vector3(0, 1.4, 0))
		await _wait(0.3)
		await _shot("order")
		game.use()
		await _wait(0.35)
		await _shot("served")
	# Push the cart.
	game.send("cart")
	await _wait(0.5)
	_look_flat(Vector3(0, 0, 0))
	await _wait(0.3)
	await _shot("pushing")
	game.send("cart")
	# Raid a bin.
	game.bins[0] = 3
	me.place(Town.BINS[0].at + Vector3(1.7, 0, 0.6))
	_aim(Town.BINS[0].at + Vector3(0, 0.9, 0))
	await _wait(0.5)
	game.use()
	await _wait(0.6)
	await _shot("bin")
	await _wait(0.8)
	await _shot("carry")
	game.send("drop")
	# Pick a fight with whoever is nearest.
	var foe: Player = game.players[1]
	for i in 30:
		if foe.state == Player.OK:
			break
		await _wait(0.3)
	me.place(foe.position + Vector3(1.9, 0, 0.6))
	_aim(foe.position + Vector3(0, 1.2, 0))
	await _wait(0.15)
	game.send("ability")
	if who == Rules.TITO:
		await _wait(1.2)
		_aim(foe.position + Vector3(0, 1.2, 0))
		game.send("ability_up")
	await _wait(0.22)
	await _shot("ability")
	if who == Rules.RAJ:
		game.send("ability_up")
	me.weapon = Rules.W_ROCKET
	me.ammo = 2
	me.swing_cooldown = 0.0
	me.place(Vector3(-9, 0, 9))
	me.hp = 100
	_aim(Vector3(-15, 0.6, -5))
	await _wait(0.4)
	game.send("attack")
	await _wait(0.12)
	await _shot("rocket")
	me.weapon = Rules.W_PISTOL
	game.explode(Vector3(-14, 0, 2), 4.0, 5.0, -1)
	_aim(Vector3(-14, 1.2, 2))
	await _wait(0.12)
	await _shot("explosion")
	game.hud.show_help = true
	await _wait(0.1)
	await _shot("help")
	game.hud.show_help = false
	game.clock = Rules.clock_at(21.5)
	cart.poisoned = true
	cart.supply[1] = 5
	me.place(cart.station())
	_look_flat(cart.position)
	me.pitch = -0.25
	await _wait(1.5)
	await _shot("night")
	for m: Array in [["process ms", Performance.TIME_PROCESS], ["physics ms", Performance.TIME_PHYSICS_PROCESS]]:
		print("%s %.2f" % [m[0], Performance.get_monitor(m[1]) * 1000.0])
	print("draw calls %d, triangles %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	print("mean frame %.1f ms" % (1000.0 / Engine.get_frames_per_second()))
	get_tree().quit()


func _aim(at: Vector3) -> void:
	var to := at - me.eye()
	me.rotation.y = atan2(-to.x, -to.z)
	me.pitch = atan2(to.y, Vector2(to.x, to.z).length())


func _look_flat(at: Vector3) -> void:
	_aim(Vector3(at.x, me.eye().y, at.z))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/p_%s.png" % [out, name])
