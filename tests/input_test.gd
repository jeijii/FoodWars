extends Node
## Plays with real mouse and keyboard events, from the menu button to money in the till:
## godot --path . res://tests/input_test.tscn -- <folder>

var game: Node
var failed := false


func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	game = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await _wait(1.0)
	await _press("PLAY SOLO")
	_check("solo opens the lobby", game.lobby.open and not game.playing)
	for who: int in [Rules.RAJ, Rules.FRANK]:
		_click_on(game.menu._cards[who])
		await _wait(0.4)
		_check("clicking a card picks %s" % Text.who(who, "name"), game.lobby.seats[0][1] == who and game.menu.character == who)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/l_solo_%d.png" % [out, who])
	await _press("START")
	_check("menu button starts a match", game.playing)
	_check("mouse captured", game.mouse_grabbed)
	var me: Player = game.players[0]
	var cart: Stall = game.stalls[0]
	var yaw := me.rotation.y
	_move(Vector2(200, 0))
	await _wait(0.1)
	_check("mouse turns the view", absf(me.rotation.y - yaw) > 0.2)
	_move(Vector2(-200, 0))
	await _wait(0.2)
	_check("the cart starts empty", cart.total() == 0)
	_aim(cart.to_global(Props.slot_pos(0)))
	await _wait(0.2)
	_click()
	await _wait(0.2)
	_check("nothing to cook yet", cart.cook[0][0] < 0.0)
	game.bins[0] = 2
	me.place(Town.BINS[0].at + Vector3(1.8, 0, 0))
	_aim(Town.BINS[0].at + Vector3(0, 0.8, 0))
	await _wait(0.2)
	_key(KEY_E, true)
	await _wait(1.3)
	_key(KEY_E, false)
	_check("digging finds food, and leaves less", me.carry == Rules.T_SCRAPS and game.bins[0] == 1)
	me.place(cart.station())
	_aim(cart.to_global(Vector3(0, 0.9, 0)))
	await _wait(0.2)
	await _tap(KEY_E)
	await _wait(0.2)
	_check("E loads the cart", cart.total() == Rules.CRATE_SERVINGS and me.carry == 0)
	for i in 2:
		_aim(cart.to_global(Props.slot_pos(i)))
		await _wait(0.2)
		_click()
		await _wait(0.2)
	_check("clicking puts sausages on", cart.cook[0][0] >= 0.0 and cart.cook[1][0] >= 0.0)
	await _wait(2.6)
	for i in 2:
		_aim(cart.to_global(Props.slot_pos(i)))
		await _wait(0.2)
		_click()
		await _wait(0.1)
	_check("clicking flips them", cart.cook[0][1] > 0.0)
	await _wait(2.7)
	for i in 2:
		_aim(cart.to_global(Props.slot_pos(i)))
		await _wait(0.2)
		_click()
		await _wait(0.1)
	_check("two perfect plates", cart.tray.size() == 2 and cart.tray[0][0] > 0.95)
	var guest: Npc = game._spawn_customer(game.town.nearest_free(cart.queue_spot(3), true))  # it can take a while for one to walk by
	guest.buyer = true
	game._join_queue(guest, 0)
	for i in 200:
		if game.front_customer(0):
			break
		await _wait(0.15)
	var n: Npc = game.front_customer(0)
	_check("a customer came", n != null)
	if n:
		for k in 2:
			if n.order & (1 << k):
				_aim(cart.to_global(Props.top_pos(k) + Vector3(0, 0.1, 0)))
				await _wait(0.2)
				_click()
				await _wait(0.1)
		# Hitting the customer by accident is no disaster.
		var hit := func() -> void:
			_aim(n.position + Vector3(0, 1.3, 0))
			game.players[0].swing_cooldown = 0.0
			game._attack(0)
		var stood: Vector3 = game.players[0].position
		game.players[0].position = n.position - (n.position - cart.position).normalized() * 0.2 + cart.basis.x.normalized() * 1.5
		for k in 2:
			hit.call()
			await _wait(0.1)
		_check("two punches only annoy a customer", n.shrugs == 2 and n.hp == 30.0 and n.state == Npc.QUEUE and n.emote == Npc.E_ANGRY and game.front_customer(0) == n)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/l_annoyed.png" % out)
		await _wait(Rules.SHRUG_SECONDS + 0.2)
		_check("who then forgets about it", n.shrugs == 0 and n.emote != Npc.E_ANGRY and n.state == Npc.QUEUE)
		game.players[0].position = stood
		await _wait(0.1)
		var rate: float = game.going_rate(Town.district(cart.position))
		var due := roundi(Rules.price(Rules.FRANK, cart.tray[0][1], cart.tray[0][0], true, 0) * rate)
		var hungry: float = game.appetite[Town.district(cart.position)]
		await _tap(KEY_E)
		await _wait(0.2)
		_check("E serves and earns %s at %d%%" % [Rules.cash(due), roundi(rate * 100)], cart.money == due)
		_check("the locals are a little less hungry", game.appetite[Town.district(cart.position)] < hungry)
		var other: Npc = game.npcs.filter(func(o: Npc) -> bool: return o.kind == Npc.CUSTOMER and o.state == Npc.WANDER)[0]
		var old: Vector3 = other.position
		for k in 3:
			other.position = game.players[0].position + Vector3(0, 0, 1.3)
			_aim(other.position + Vector3(0, 1.3, 0))
			game.players[0].swing_cooldown = 0.0
			game._attack(0)
		_check("a third in a row does hurt", other.hp < 30.0 and other.state == Npc.FLEE)
		other.position = old
		await _wait(0.1)
	# Do not trust the food? Look at it and hold R.
	cart.filth = 1
	_aim(cart.to_global(Vector3(0.76, 1.03, 0.33)))
	await _wait(0.2)
	_check("looking at the food offers to replace it", game.replacing != "")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/l_replace.png" % out)
	_key(KEY_R, true)
	await _wait(Rules.DUMP_SECONDS + 0.3)
	_key(KEY_R, false)
	_check("holding R throws the batch away", cart.total() == 0 and cart.filth == 0 and cart.tray.is_empty())
	_check("and then there is nothing to replace", game.replacing == "")
	cart.supply[1] = 6
	cart.filth = 2
	me.carry = Rules.T_FRESH
	me.carry_count = 10
	await _wait(0.2)
	_key(KEY_R, true)
	await _wait(Rules.DUMP_SECONDS + 0.3)
	_key(KEY_R, false)
	_check("with a crate in hand, R swaps the food", cart.supply[1] == 0 and cart.supply[2] == 10 and cart.filth == 0 and me.carry == 0)
	await _tap(KEY_TAB)
	await _wait(0.2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/l_map.png" % out)
	_check("Tab opens the map", game.hud.show_map)
	await _tap(KEY_TAB)
	await _tap(KEY_G)
	await _wait(0.2)
	_check("G picks up the cart", cart.carried)
	var before := me.position
	_key(KEY_S, true)
	await _wait(0.8)
	_key(KEY_S, false)
	_check("walking moves the cart too (%.1f m)" % before.distance_to(me.position), before.distance_to(me.position) > 1.5 and cart.position.distance_to(me.position) < 2.0)
	_key(KEY_W, true)
	await _wait(0.8)
	_key(KEY_W, false)
	await _tap(KEY_G)
	await _wait(0.2)
	_check("G parks it", not cart.carried)
	game.bins[2] = 1  # a bot may have been here
	me.place(Town.BINS[2].at + Vector3(-1.7, 0, 0))
	_aim(Town.BINS[2].at + Vector3(0, 0.8, 0))
	await _wait(0.2)
	_key(KEY_E, true)
	await _wait(1.3)
	_key(KEY_E, false)
	_check("holding E digs up a crate, the last one", me.carry == Rules.T_SCRAPS and game.bins[2] == 0)
	await _wait(0.2)
	_check("and then there is nothing to dig for", game.focus.get("hold", "") != "bin")
	await _tap(KEY_Q)
	await _wait(0.2)
	_check("Q drops it", me.carry == 0)
	for how in 3:
		await _tap(KEY_H)
		_check("H shows the help page", game.hud.show_help)
		var hp: float = game.players[1].hp
		if how == 2:
			_click()
			await _wait(0.1)
		else:
			await _tap([KEY_H, KEY_ESCAPE][how])
		_check("%s closes it, and does nothing else" % ["H", "Esc", "a click"][how], not game.hud.show_help and not game.menu.visible and me.swing_cooldown <= 0.0 and hp == game.players[1].hp)
	await _tap(KEY_ESCAPE)
	await _wait(0.3)
	_check("Esc opens the menu", game.menu.visible and not game.mouse_grabbed)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/i_pause.png")
	get_tree().quit(1 if failed else 0)


func _press(words: String) -> void:
	_click_on(game.menu.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.begins_with(words) and b.is_visible_in_tree())[0])
	await _wait(0.6)


func _click_on(button: Control) -> void:
	var at := button.get_global_rect().get_center()
	_mouse(at, MOUSE_BUTTON_LEFT, true)
	_mouse(at, MOUSE_BUTTON_LEFT, false)


func _check(what: String, ok: bool) -> void:
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _aim(at: Vector3) -> void:
	var to: Vector3 = at - game.players[0].eye()
	game.players[0].rotation.y = atan2(-to.x, -to.z)
	game.players[0].pitch = atan2(to.y, Vector2(to.x, to.z).length())


func _mouse(at: Vector2, button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = get_viewport().get_screen_transform() * at
	e.global_position = e.position
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)


func _click() -> void:
	_mouse(get_viewport().get_visible_rect().get_center(), MOUSE_BUTTON_LEFT, true)
	_mouse(get_viewport().get_visible_rect().get_center(), MOUSE_BUTTON_LEFT, false)


func _move(by: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = by
	Input.parse_input_event(e)


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _tap(code: Key) -> void:
	_key(code, true)
	await _wait(0.06)
	_key(code, false)
