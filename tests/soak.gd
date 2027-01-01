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
	var reached := [[], [], [], []]  # when each of them got to the next level
	var ruined := [0, 0, 0, 0]  # how often somebody got at their food
	var filthy := [false, false, false, false]
	var purse := [[], [], [], []]  # and how much money they had by then
	var visits := [0, 0, 0, 0]  # customers who came to the cart
	var fed := [0, 0, 0, 0]
	var doing := {}  # what everybody on foot was up to
	while game.clock < seconds and game.winner < 0:
		await get_tree().physics_frame
		for slot: int in game.bots:
			var key: String = "%s %s" % [Text.who(game.players[slot].who, "name"), game.bots[slot]._job]
			jobs[key] = jobs.get(key, 0) + 1
		for p: Player in game.players:
			for k in 3:
				if p.keys[k] < 0:
					continue
				var key: String = Augments.title(p.keys[k])
				var now: float = 100.0 if p.jet and k == p.key_of("jet") else p.waits[k]
				used[key] = used.get(key, 0) + int(now > before.get(key, 0.0) + 0.3)
				before[key] = now
		for p: Player in game.players:
			if p.level() - 1 > reached[p.slot].size():
				reached[p.slot].append(int(game.clock))
				purse[p.slot].append(game.stalls[p.slot].money / 10)
		for n: Npc in game.npcs:
			if n.state != doing.get(n, Npc.OFF):
				doing[n] = n.state
				if n.state == Npc.QUEUE:
					visits[n.stall] += 1
				elif n.state == Npc.EAT:
					fed[n.owner_slot] += 1
		for s: Stall in game.stalls:
			ruined[s.slot] += int(s.poisoned and not filthy[s.slot])
			filthy[s.slot] = s.poisoned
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
	print("levels reached at %s, food ruined %s" % [reached, ruined])
	print("with this many cents %s, customers came %s, were served %s" % [purse, visits, fed])
	if "squashed" in game:
		print("run over: %s" % [game.squashed])
	print("tiers %s, augments used: %s" % [game.tiers, used])
	for p: Player in game.players:
		print("  %s, level %d: %s" % [Text.who(p.who, "name"), p.level(), ", ".join(p.augs.map(func(i: int) -> String: return Augments.title(i)))])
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
