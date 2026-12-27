extends Node
## Four bots play whole matches with nobody watching, to check for errors and tune the length.
## godot --headless --path . res://tests/soak.tscn -- <difficulty 0-2> <game seconds>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var level := int(args[0]) if args.size() > 0 else 1
	var seconds := float(args[1]) if args.size() > 1 else 900.0
	var game: Node = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await get_tree().create_timer(0.3).timeout
	game.hud.process_mode = Node.PROCESS_MODE_DISABLED
	game.hud.hide()
	game.start_solo(0, 3, level)
	game.players[0].is_bot = true
	game.players[0].is_local = false
	game.bots[0] = Bot.new(game, 0, level)
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 64
	var next := 60.0
	var jobs := {}
	var started := Time.get_ticks_msec()
	while game.clock < seconds and game.winner < 0:
		await get_tree().physics_frame
		for slot: int in game.bots:
			var key: String = "%s %s" % [Rules.CHARS[game.players[slot].who].name, game.bots[slot]._job]
			jobs[key] = jobs.get(key, 0) + 1
		if game.clock > next:
			next += 60.0
			print("%4ds  %s   deaths %s  stock %s" % [int(game.clock), ", ".join(game.stalls.map(func(s: Stall) -> String: return "%s $%d" % [Rules.CHARS[s.who].name, s.money])),
				game.players.map(func(p: Player) -> int: return p.deaths), game.stalls.map(func(s: Stall) -> int: return s.total())])
	print("finished at %ds, winner %s, %.1f s real" % [int(game.clock), game.winner, (Time.get_ticks_msec() - started) / 1000.0])
	var keys := jobs.keys()
	keys.sort()
	var ticks := 0
	for k: String in keys:
		ticks += jobs[k]
	for k: String in keys:
		print("  %-16s %d%%" % [k, 400 * jobs[k] / ticks])
	get_tree().quit()
