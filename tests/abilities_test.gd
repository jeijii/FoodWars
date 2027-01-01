extends Node
## Every augment that belongs to one character and goes on a key, and the text file: godot --path . res://tests/abilities_test.tscn -- <folder> [0-3]
## With a number, only that character, so that four can run side by side.

const SPOT := Vector3(0, 0, 10)  # on the pavement, with the crosswalk to the north

var out := ""
var failed := false
var game: Node
var me: Player
var rival: Player


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	_words()
	game = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await _wait(0.5)
	game.open_solo()
	var only := int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else -1
	for who in 4:
		if only >= 0 and only != who:
			continue
		game.menu._choose(who)
		await _wait(0.2)
		var sheet: Control = game.menu._sheet.get_parent()
		_check("%s's sheet fits (%d of %d)" % [Text.who(who, "name"), sheet.size.y, game.menu._room.size.y], sheet.get_global_rect().end.y < get_viewport().get_visible_rect().size.y - 80.0)
		await _shot("lobby_%d" % who)
	for who in 4:
		if only < 0 or only == who:
			await _start(who)
			game.hud.show_help = true
			await _wait(0.15)
			await _shot("help_%d" % who)
			game.hud.show_help = false
			await [_frank, _lee, _raj, _tito][who].call()
			if who == 0:
				await _others()
	get_tree().quit(1 if failed else 0)


## Every line the code asks for is in the file, and every line in the file is asked for.
func _words() -> void:
	var asked := {}
	var find := RegEx.create_from_string("\"((?:menu|lobby|bots|connection|food|weapons|places|keys|hud|prompts|help|notes|events|settings|augments)\\.[a-z_0-9]+)\"")
	var code := ""
	for file in DirAccess.get_files_at("res://scripts"):
		if file.ends_with(".gd"):
			code += FileAccess.get_file_as_string("res://scripts/" + file)
	for m in find.search_all(code):
		asked[m.get_string(1)] = true
	var missing := asked.keys().filter(func(k: String) -> bool: return not Text.has(k) and not k.ends_with("_"))
	_check("no line is missing from text.cfg %s" % [missing], missing.is_empty() and asked.size() > 150)
	var lines := Text.read(FileAccess.get_file_as_string(Text.FILE))
	var unused := lines.keys().filter(func(k: String) -> bool:
		var part := k.get_slice(".", 0)
		return not asked.has(k) and part not in ["frank", "lee", "raj", "tito", "help", "places", "bots", "food", "weapons", "augments"] and not "\"%s\"" % k.get_slice(".", 1).trim_suffix("_small") in code and not "\"%s_\"" % k.get_slice("_", 0) in code and not (k.right(1).is_valid_int() and ("\"%s\"" % k.get_slice(".", 1).left(-2) in code or k.begins_with("keys.mouse_"))))
	_check("no line in text.cfg is left over %s" % [unused], unused.is_empty())
	var named := Augments.ALL.all(func(a: Dictionary) -> bool: return lines.has("augments." + a.id) and lines.has("augments.%s_how" % a.id))
	_check("every augment has a name and a description, and no others do", named and lines.keys().filter(func(k: String) -> bool: return k.begins_with("augments.")).size() == Augments.ALL.size() * 2 + 3)
	var same := true
	for key: String in lines:
		if key.begins_with("frank."):
			for other: String in ["lee.", "raj.", "tito."]:
				same = same and lines.has(key.replace("frank.", other))
	_check("all four characters have the same lines", same)
	var broken := Text.read("\ufeff[a]\r\nx = one = two\r\nnonsense\r\n# note\r\ny = \"{who}\" says\\nhi\r\n")
	_check("a broken line does not spoil the others", broken == {"a.x": "one = two", "a.y": "\"{who}\" says\nhi"})
	_check("blanks are filled in", Text.of("notes.killed", {"name": "A", "victim": "B"}).contains("A") and not Text.of("notes.killed", {"name": "A", "victim": "B"}).contains("{"))
	_check("a missing line does not stop the game", Text.of("hud.no_such_line") == "no such line")


func _start(who: int) -> void:
	if game.playing:
		game.leave_match()
		await _wait(0.2)
	game.start_solo(who, 1, 1)
	game.bots.clear()  # the rival stands still
	for timer: String in ["_chaos_timer", "_truck_timer", "_inspector_timer", "_bomber_timer", "_spawn_timer", "_car_timer"]:
		game.set(timer, 9999.0)
	for n: Npc in game.npcs:
		n.state = Npc.OFF
	for s: Stall in game.stalls:
		s.position = Vector3(30 + 4 * s.slot, 0, 10)
	me = game.players[0]
	rival = game.players[1]
	rival.who = Rules.RAJ if who == Rules.LEE else Rules.LEE
	_give(me, [["slap", "smash", "plane", "boned"], ["hook", "spin", "steam"], ["curry", "jet", "vomit"], ["shaker", "slide", "relieve", "stomach"]][who])
	await _wait(0.3)


func _give(p: Player, ids: Array) -> void:
	p.forget()
	for id: String in ids:
		game.grant(p.slot, Augments.find(id))


func _face_off(gap := 2.0) -> void:
	rival.state = Player.OK
	rival.hp = 100.0
	me.settle()
	rival.settle()
	me.waits.fill(0.0)
	rival.waits.fill(0.0)
	me.state = Player.OK
	me.hp = 100.0
	me.fuel = 100.0
	me.place(SPOT)
	me.rotation.y = 0.0
	me.pitch = 0.0
	rival.place(SPOT + Vector3(0, 0, -gap))
	rival.rotation.y = PI  # looking at me
	await _wait(0.12)


## A customer who stands still.
func _victim(at: Vector3) -> Npc:
	var n: Npc = game._spawn_customer(at)
	n.pause = 99.0
	return n


func _use(code: Key) -> void:
	me.waits.fill(0.0)
	_key(code, true)
	await _wait(0.05)
	_key(code, false)


func _frank() -> void:
	await _face_off()
	game.act(0, "power", 0)
	await _wait(0.12)
	await _shot("slap")
	await _wait(0.5)
	_check("the glizzy slap hurts and throws (%d hp, %.1f m)" % [rival.hp, _gap()], rival.hp < 80.0 and _gap() > 4.0)
	game.act(0, "power", 0)
	_check("not twice in a row", me.waits[0] > 1.5 and rival.hp > 70.0)
	await _face_off(7.0)
	me.pitch = -atan2(Player.EYE, 6.5)
	var customer := _victim(SPOT + Vector3(1.0, 0, -7))
	_key(KEY_C, true)
	await _wait(0.6)
	_key(KEY_C, false)
	_check("up he goes (%.1f m)" % me.position.y, me.position.y > 1.5)
	await _shot("leap")
	await _wait(0.75)
	await _shot("smash")
	_check("lands where he looked (%.1f m)" % _flat(me.position, SPOT), absf(_flat(me.position, SPOT) - 6.5) < 1.2)
	_check("and it hurts (%d hp)" % rival.hp, rival.hp < 80.0 and rival.hp > 50.0)
	_check("customers do not survive it", customer.state == Npc.DEAD)
	await _wait(0.6)
	await _face_off(1.8)
	var from := me.position
	game.push_player(me, Vector3(0, 0, 14))
	await _wait(1.5)
	_check("Frank is hard to move (%.1f m)" % _flat(from, me.position), _flat(from, me.position) < 2.6)
	await _face_off(14.0)
	me.pitch = -atan2(Player.EYE, 14.0)
	me.waits[2] = 50.0
	_key(KEY_V, true)
	_key(KEY_V, false)
	await _wait(0.1)
	_check("no plane while it has to wait", me.waits[2] > 49.0 and game.hud.plane[1] <= 0.0)
	await _use(KEY_V)
	await _wait(1.8)
	await _shot("plane")
	_check("a giant hot dog is coming down on the rival", me.waits[2] > 70.0 and _flat(game.hud.plane[0], rival.position) < 1.5 and rival.hp > 99.0)
	await _wait(1.8)
	_check("and it lands (%d hp)" % rival.hp, rival.state == Player.DEAD)
	await _shot("crash")


func _lee() -> void:
	await _face_off(9.0)
	game.act(0, "power", 0)
	await _wait(0.1)
	await _shot("hook")
	await _wait(1.6)
	_check("reels in a rival from 9 m (%.1f m left, %d hp)" % [_gap(), rival.hp], _gap() < 3.2 and rival.hp < 95.0 and rival.state == Player.OK)
	await _face_off(9.0)
	rival.rotation.y = 0.0
	game.act(0, "power", 0)
	await _wait(0.1)
	_check("from behind they arrive tied up", rival.state == Player.TIED)
	await _wait(0.5)
	await _shot("tied")
	await _face_off(6.0)
	rival.place(SPOT + Vector3(9, 0, 0))
	var customer := _victim(SPOT + Vector3(0, 0, -7))
	game.act(0, "power", 0)
	await _wait(0.7)
	_check("customers can be hooked (%.1f m)" % _flat(customer.position, me.position), _flat(customer.position, me.position) < 3.5)
	customer.state = Npc.OFF
	# A wall to the west.
	await _face_off(6.0)
	rival.place(SPOT + Vector3(9, 0, 0))
	var best := 0.0
	for i in 24:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0)
		var d: float = me.eye().distance_to(game.sight(me, dir, 17.0).at)
		if d > best and d < 16.5:
			best = d
			me.rotation.y = TAU * i / 24.0
	var goal: Vector3 = game.sight(me, me.aim(), 17.0).at
	game.act(0, "power", 0)
	await _wait(1.1)
	_check("a wall pulls Lee to it (%.1f m, now %.1f)" % [best, _flat(me.position, goal)], best > 4.0 and _flat(me.position, goal) < 1.5)
	await _face_off(6.0)
	me.pitch = 1.3
	game.act(0, "power", 0)
	await _wait(0.1)
	_check("a miss costs less time", me.waits[0] < 4.0 and me.waits[0] > 2.0)

	await _face_off()
	await _use(KEY_C)
	await _wait(0.2)
	await _shot("spin")
	_check("spinning", me.block > 0.5)
	game.hurt(me, 20.0, 1, Vector3(0, 0, 6))
	_check("parried and sent back (%d and %d hp)" % [me.hp, rival.hp], me.hp > 99.0 and is_equal_approx(rival.hp, 80.0))
	game.explode(me.position + Vector3(1, 0, 0), 3.0, 60.0, -1)
	_check("explosions too", me.hp > 99.0)
	await _wait(1.5)
	game.hurt(me, 20.0, 1)
	_check("and then it is over", me.hp < 81.0 and me.waits[1] > 3.0)

	await _face_off(5.0)
	await _use(KEY_V)
	await _wait(1.5)
	_check("the rival is in the steam, Lee is not bothered", game.steamed(rival) and not game.steamed(me) and game.hud._steamed == 0.0)
	await _shot("steam_mine")
	game.steam.by = 1  # as if somebody else had made it
	await _wait(1.0)
	_check("inside it, there is only a gap to look through", game.hud._steamed > 0.95)
	await _shot("steam_theirs")
	me.place(SPOT + Vector3(-22, 0, 0))
	game.sfx.steam(game.steam.at, Rules.STEAM_RADIUS, 6.0, false)
	await _wait(2.2)
	_check("outside it, all is clear", game.hud._steamed == 0.0)
	await _shot("steam_outside")
	game._fx_steam(Vector3.ZERO, 0.0, -1)


func _raj() -> void:
	await _face_off(7.0)
	me.pitch = -0.05
	var customer := _victim(SPOT + Vector3(1.2, 0, -7.5))
	game.act(0, "power", 0)
	await _wait(0.3)
	await _shot("curry_flying")
	await _wait(1.0)
	await _shot("puddle")
	_check("a puddle of curry (%d)" % game._puddles.size(), game._puddles.size() == 1)
	_check("it slows and burns (%d hp)" % rival.hp, rival.slow > 0.0 and rival.hp < 92.0 and rival.hp > 70.0)
	_check("customers run", customer.state in [Npc.FLEE, Npc.DEAD])
	me.place(game._puddles[0].at)
	await _wait(0.3)
	_check("not Raj himself", me.slow <= 0.0 and me.hp > 99.0)
	await _wait(7.5)
	_check("it dries up", game._puddles.is_empty() and rival.slow <= 0.0)

	await _face_off(1.5)
	_key(KEY_C, true)
	await _wait(0.5)
	await _shot("jet")
	await _wait(0.7)
	_check("beans lift him (%.1f m, %d fuel)" % [me.position.y, me.fuel], me.position.y > 3.0 and me.fuel < 70.0)
	_check("and leave a cloud", not game._clouds.is_empty())
	await _wait(2.2)
	_check("until they run out (%d)" % me.fuel, me.fuel < 25.0 and not me.jet)
	await _wait(1.5)
	_check("holding on does not help", me.position.y < 0.3 and me.fuel > 10.0)
	_key(KEY_C, false)
	await _wait(0.2)
	_check("back on the ground (%.1f m)" % me.position.y, me.position.y < 0.3)
	_check("the cloud knocks out the rival", rival.state == Player.STUN or rival.dose > 0.3)

	await _face_off(6.0)
	customer = _victim(SPOT + Vector3(0, 0, -9))
	await _use(KEY_V)
	await _wait(0.6)
	await _shot("vomit")
	_check("vomit goes through everyone (%d hp, customer %d)" % [rival.hp, customer.hp], rival.hp < 85.0 and customer.hp < 25.0)
	me.rotation.y = PI / 2
	await _wait(0.2)
	var before := rival.hp
	await _wait(0.4)
	_check("and only where he looks", rival.hp >= before)
	await _wait(3.2)
	_check("four seconds of it", not me.spewing() and not me._spew._stream.visible)


func _tito() -> void:
	var flown: Array[float] = []
	for shake: float in [0.2, 1.8, 6.0, 60.0]:
		await _face_off()
		game.act(0, "power", 0)
		me.charge = shake
		if shake == 6.0:
			await _wait(0.1)
			await _shot("shaking")
		me.rotation.y = 0.0
		var from := rival.position
		game.act(0, "power_up", 0)
		await _wait(0.1)
		if shake == 6.0:
			await _shot("spray")
		await _wait(2.0)
		flown.append(_flat(from, rival.position))
		_check("still in town after %s s of shaking (%s)" % [shake, rival.position.snappedf(0.1)], absf(rival.position.x) < 48.0 and absf(rival.position.z) < 48.0 and rival.position.y > -0.1)
	print("flown: ", flown)
	_check("the longer the shake the further they fly", flown[0] < flown[1] and flown[1] < flown[2] and flown[2] <= flown[3] + 0.5)
	_check("but less and less", Rules.fly_distance(2.0) - Rules.fly_distance(1.0) > 2.0 * (Rules.fly_distance(6.0) - Rules.fly_distance(5.0)) and Rules.fly_distance(9999.0) < 28.1)
	await _face_off()
	game.act(0, "power", 0)
	await _wait(3.0)
	_check("nobody makes him let go", me.charge > 2.8)
	game.act(0, "power_up", 0)

	await _face_off(30.0)
	game._puddles.append({"at": me.position, "t": 1.2, "beat": 0.1, "by": 1})
	await _wait(0.8)
	_check("curry does nothing to him (%d hp)" % me.hp, me.hp > 99.0 and me.slow <= 0.0)
	await _wait(0.8)

	await _face_off(5.0)
	await _use(KEY_C)
	await _wait(0.1)
	await _shot("dash")
	await _wait(0.6)
	_check("dashes right through (%.1f m)" % _flat(me.position, SPOT), _flat(me.position, SPOT) > 7.0 and me.position.z < rival.position.z)
	_check("it hurts, once (%d hp)" % rival.hp, is_equal_approx(roundf(rival.hp), 68.0))
	_check("then has to wait", me.waits[1] > 4.0)
	game.hurt(rival, 500.0, -1)
	_check("unless they die", me.waits[1] <= 0.0)
	rival.state_time = 0.0
	await _wait(0.2)
	await _face_off(20.0)
	var customer := _victim(SPOT + Vector3(0, 0, -4))
	await _use(KEY_C)
	await _wait(0.6)
	_check("customers count", customer.state == Npc.DEAD and me.waits[1] <= 0.0)
	await _face_off(20.0)
	await _use(KEY_C)
	await _wait(0.6)
	_check("nobody hit, no second go", me.waits[1] > 4.0)

	await _face_off(3.0)
	await _use(KEY_V)
	await _wait(0.5)
	await _shot("relieve")
	await _wait(1.5)
	_check("washes the rival away (%.1f m, %d hp)" % [_gap(), rival.hp], _gap() > 8.0 and rival.hp < 95.0)
	await _wait(3.4)
	_check("five seconds of it", not me.spewing())
	var before: PackedFloat32Array = me.pack()
	me.waits[1] = 3.0; me.block = 1.0; me.slow = 0.2; me.jet = true
	rival.unpack(me.pack())
	_check("a snapshot carries all of it", before.size() == me.pack().size() and rival.waits[1] == 3.0 and rival.got("slide") and rival.block == 1.0 and rival.slow > 0.1 and rival.jet)


## The same things, seen from the outside.
func _others() -> void:
	for who in 4:
		await _face_off(4.5)
		rival.who = who
		rival.rotation.y = PI - 0.9
		me.pitch = -0.08
		await _wait(0.3)
		_give(rival, [["slap"], ["spin"], ["jet", "vomit"], ["shaker", "relieve"]][who])
		rival.fuel = 100.0
		game.act(1, "power", 1 if who in [Rules.LEE, Rules.RAJ] else 0)
		await _wait(0.12 if who != Rules.RAJ else 0.45)
		await _shot("other_%d" % who)
		if who >= 2:
			await _face_off(5.0)
			rival.who = who
			rival.rotation.y = PI - 0.9
			game.act(1, "power", 2)
			await _wait(0.6)
			await _shot("other_ult_%d" % who)


func _gap() -> float:
	return _flat(me.position, rival.position)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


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
	get_viewport().get_texture().get_image().save_png("%s/a_%s.png" % [out, name])
