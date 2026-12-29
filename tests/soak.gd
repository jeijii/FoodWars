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
	var moves := [0, 0, 0, 0]
	var parked := [-1, -1, -1, -1]
	var fresh := 0  # crates the bots got out of the truck
	var crates := 0
	var used := {}  # ability -> times
	var before := {}
	var started := Time.get_ticks_msec()
	while game.clock < seconds and game.winner < 0:
		await get_tree().physics_frame
		for slot: int in game.bots:
			var key: String = "%s %s" % [Text.who(game.players[slot].who, "name"), game.bots[slot]._job]
			jobs[key] = jobs.get(key, 0) + 1
		for p: Player in game.players:
			var now := {"attack": p.cooldown, "move": 100.0 if p.jet else p.move_cooldown, "ult": 100.0 - p.ult}
			for part: String in now:
				var key: String = Text.who(p.who, part)
				used[key] = used.get(key, 0) + int(now[part] > before.get(key, 0.0) + 0.3 and before.has(key))
				before[key] = now[part]
		for s: Stall in game.stalls:
			var place := Town.district(s.position)
			if not s.carried and not s.flying and place != parked[s.slot]:
				moves[s.slot] += int(parked[s.slot] >= 0)
				parked[s.slot] = place
		if game.truck.crates < crates:
			fresh += crates - int(game.truck.crates)
		crates = game.truck.crates
		if game.clock > next:
			next += 60.0
			print("%4ds  %s   deaths %s  stock %s" % [int(game.clock), ", ".join(game.stalls.map(func(s: Stall) -> String: return "%s %s" % [Text.who(s.who, "name"), Rules.cash(s.money, true)])),
				game.players.map(func(p: Player) -> int: return p.deaths), game.stalls.map(func(s: Stall) -> int: return s.total())])
	print("finished at %ds, winner %s, %.1f s real" % [int(game.clock), game.winner, (Time.get_ticks_msec() - started) / 1000.0])
	print("abilities used: %s" % used)
	print("crates unloaded from the truck: %d" % fresh)
	print("districts changed %s, appetites %s" % [moves, game.appetite.map(func(a: float) -> float: return snappedf(a, 0.1))])
	var keys := jobs.keys()
	keys.sort()
	var ticks := 0
	for k: String in keys:
		ticks += jobs[k]
	for k: String in keys:
		print("  %-16s %d%%" % [k, 400 * jobs[k] / ticks])
	get_tree().quit()
