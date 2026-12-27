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
	game.menu.pick(Rules.FRANK)
	var button: Button = game.menu.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.begins_with("PLAY SOLO"))[0]
	var at := button.get_global_rect().get_center()
	_mouse(at, MOUSE_BUTTON_LEFT, true)
	_mouse(at, MOUSE_BUTTON_LEFT, false)
	await _wait(0.6)
	_check("menu button starts a match", game.playing)
	_check("mouse captured", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	var me: Player = game.players[0]
	var cart: Stall = game.stalls[0]
	var yaw := me.rotation.y
	_move(Vector2(200, 0))
	await _wait(0.1)
	_check("mouse turns the view", absf(me.rotation.y - yaw) > 0.2)
	_move(Vector2(-200, 0))
	await _wait(0.2)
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
		await _tap(KEY_E)
		await _wait(0.2)
		_check("E serves and earns $12", cart.money == 12)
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
	me.place(Town.BINS[0] + Vector3(1.8, 0, 0))
	_aim(Town.BINS[0] + Vector3(0, 0.8, 0))
	await _wait(0.2)
	_key(KEY_E, true)
	await _wait(1.3)
	_key(KEY_E, false)
	_check("holding E digs up a crate", me.carry == 1)
	await _tap(KEY_Q)
	await _wait(0.2)
	_check("Q drops it", me.carry == 0)
	await _tap(KEY_ESCAPE)
	await _wait(0.3)
	_check("Esc opens the menu", game.menu.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/i_pause.png")
	get_tree().quit(1 if failed else 0)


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
