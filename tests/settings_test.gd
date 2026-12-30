extends Node
## The settings screen: keys, mouse, picture, sound, and keeping them.
## tests/quiet/run.sh res://tests/settings_test.tscn -- <folder>

const FILE := "user://settings_test.cfg"

var game: Node
var page: SettingsPage
var out := ""
var failed := 0


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = load("res://main.tscn").instantiate()
	add_child(game)
	await _wait(0.3)
	page = game.menu.settings
	_check("the tests leave the player's own settings alone", game.quiet)
	for what: String in Settings.keys:
		_check("%s has a name" % what, Text.has("settings.do_" + what))
	await _shot("title")
	game.open_solo()
	await _wait(0.3)
	await _shot("lobby")
	game.menu.open_settings()
	await _shot("from_lobby")
	page.close()
	game.lobby.launch()
	await _wait(0.4)
	var me: Player = game.players[0]
	var cart: Stall = game.stalls[0]
	for i in range(1, 4):  # nobody else about
		game.players[i].set_active(false)
	game.bots.clear()

	# Keys as they come.
	await _hold(KEY_S, 0.4)
	_check("S steps back", me.position.distance_to(cart.station()) > 0.5)
	me.place(cart.station())

	await _tap(KEY_ESCAPE)
	_check("Esc pauses", game.menu.visible and not game.mouse_grabbed)
	game.menu.open_settings()
	for tab in SettingsPage.TABS:
		page.show_tab(tab)
		await _shot(tab)
	page.show_tab("keys")
	await _wait(0.1)

	# Another key for pushing the cart, by clicking on it.
	await _press_button("cart_0")
	_check("it asks for a key", page.asking == ["cart", 0])
	await _shot("asking")
	await _tap(KEY_T)
	_check("T it is", Settings.keys.cart[0] == KEY_T and page.asking.is_empty())
	await _press_button("cart_0")
	await _tap(KEY_ESCAPE)
	_check("Esc leaves it as it was, and the page open", Settings.keys.cart[0] == KEY_T and page.visible)
	await _press_button("drop_0")
	await _tap(KEY_E)
	_check("a key does one thing: the other one loses it", Settings.keys.drop[0] == KEY_E and Settings.keys.use[0] == 0)
	_check("and it says so", Text.of("settings.do_use") in page._note.text)
	await _press_button("use_0")
	await _click(MOUSE_BUTTON_MIDDLE)
	_check("a mouse button will do", Settings.keys.use[0] == -MOUSE_BUTTON_MIDDLE)
	await _press_button("use_1")
	await _tap(KEY_SPACE)
	_check("and so will Space, without pressing the button again", Settings.keys.use[1] == KEY_SPACE and page.asking.is_empty())
	await _press_button("use_1")
	await _tap(KEY_BACKSPACE)
	_check("Backspace empties it", Settings.keys.use[1] == 0)
	await _shot("changed")
	_check("texts follow", Text.of("hud.map_key").contains("Tab") and Text.of("prompts.push") != "" and Text.section("help").any(func(l: String) -> bool: return l.begins_with("T |")) and not Text.section("help").any(func(l: String) -> bool: return "{key" in l))

	# Mouse, picture, sound.
	page.show_tab("audio")
	(page._rows.find_child("master", true, false) as HSlider).value = 0.5
	_check("half the volume", is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.25)))
	(page._rows.find_child("tune", true, false) as HSlider).value = 0.0
	_check("no music", AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) < -60.0 and game._music.bus == &"Music")
	page.show_tab("video")
	(page._rows.find_child("fov", true, false) as HSlider).value = 100
	(page._rows.find_child("resolution", true, false) as HSlider).value = 0.5
	await _wait(0.05)
	await _press_button("shadows")
	_check("shadows off", Settings.choice("shadows") == 0 and not game.town.sun.shadow_enabled)
	await _press_button("fps")
	_check("30 frames per second", Engine.max_fps == 30)
	_check("half as sharp", get_viewport().scaling_3d_scale <= 0.5)
	page.show_tab("mouse")
	(page._rows.find_child("sensitivity", true, false) as HSlider).value = 2.0
	Settings.put("invert_y", 1)
	Settings.put("invert_wheel", 1)

	# Written and read again.
	Settings.write(FILE)
	for tab in SettingsPage.TABS:
		Settings.reset(tab)
	_check("reset", Settings.keys.cart[0] == KEY_G and Settings.value("fov") == 82.0)
	Settings.read(FILE)
	_check("kept in a file", Settings.keys.cart == [KEY_T, 0] and Settings.keys.use[0] == -MOUSE_BUTTON_MIDDLE and Settings.value("fov") == 100.0 and Settings.value("sensitivity") == 2.0)
	Settings.apply(game)

	await _tap(KEY_ESCAPE)
	_check("Esc goes back to the pause menu", game.menu.visible and not page.visible)
	await _tap(KEY_T)
	_check("keys do nothing behind a menu", not cart.carried)
	await _tap(KEY_ESCAPE)
	_check("and again to the game", not game.menu.visible and game.mouse_grabbed)

	# They work in the game.
	me.place(cart.station())
	await _wait(0.2)
	await _tap(KEY_G)
	_check("G does nothing now", not cart.carried)
	await _tap(KEY_T)
	await _wait(0.1)
	_check("T pushes the cart", cart.carried)
	await _shot("prompt")
	await _tap(KEY_T)
	await _wait(0.1)
	var yaw := me.rotation.y
	var pitch := me.pitch
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(100, 50)
	Input.parse_input_event(e)
	await _wait(0.1)
	_check("twice as fast (%.3f)" % (yaw - me.rotation.y), absf(angle_difference(me.rotation.y, yaw) - 200 * Player.LOOK) < 0.01)
	_check("and up is down", me.pitch > pitch)
	var held := me.held
	await _click(MOUSE_BUTTON_WHEEL_DOWN)
	_check("the wheel turns the other way", me.held == posmod(held - 1, Player.BAG))
	await _wait(1.0)
	_check("a wider view", absf(me.camera.fov - 100.0) < 1.0)
	me.held = 0
	await _hold(KEY_CTRL, 0.2, func() -> void: _check("Ctrl ducks", me.ducking))
	await _hold(KEY_C, 0.2, func() -> void: _check("so does C", me.ducking))

	# A file that somebody has been at.
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_string("[keys]\ncart=\"hello\"\nuse=[1.5, 2]\nmap=[84, 0]\n[video]\nfov=9000.0\nfps=77\nshake=\"no\"\n")
	f.close()
	for tab in SettingsPage.TABS:
		Settings.reset(tab)
	Settings.read(FILE)
	_check("nonsense is ignored", Settings.keys.cart == [KEY_G, 0] and Settings.keys.use == [KEY_E, 0] and Settings.keys.map == [KEY_T, 0] and Settings.value("fov") == 110.0 and Settings.choice("fps") == 5 and Settings.value("shake") == 1.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	get_tree().quit(1 if failed else 0)


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _tap(code: Key) -> void:
	await _hold(code, 0.06)


func _hold(code: Key, seconds: float, meanwhile := Callable()) -> void:
	_key(code, true)
	await _wait(seconds)
	if meanwhile.is_valid():
		meanwhile.call()
	_key(code, false)
	await _wait(0.06)


func _click(button: MouseButton, at := Vector2(5, 5)) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = get_viewport().get_final_transform() * at
		e.global_position = e.position
		Input.parse_input_event(e)
		await _wait(0.05)


func _press_button(name: String) -> void:
	await _wait(0.05)
	var b: Button = page._rows.find_child(name, true, false)
	await _click(MOUSE_BUTTON_LEFT, b.get_global_rect().get_center())


func _shot(name: String) -> void:
	await _wait(0.15)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/set_%s.png" % [out, name])
