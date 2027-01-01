extends Node
## Do people get where they are going? Four bots play while we watch everyone on foot, at eight times the speed.
## godot --headless --path . res://tests/crowd_test.tscn -- <game seconds>

const STILL := 4.0  # this long without getting anywhere, while wanting to, is stuck


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var seconds := float(args[0]) if args else 300.0
	seed(int(args[1]) if args.size() > 1 else 1)
	var game: Node = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await get_tree().create_timer(0.3).timeout
	game.hud.process_mode = Node.PROCESS_MODE_DISABLED
	game.hud.hide()
	game.start_solo(0, 3, 1)
	game.players[0].is_bot = true
	game.players[0].is_local = false
	game.bots[0] = Bot.new(game, 0, 1)
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 64
	var anchor := {}  # who -> [where, since when, state]
	var stuck := {"cart": 0.0, "elsewhere": 0.0}
	var times := {"cart": 0, "elsewhere": 0}
	var walking := 0.0
	var inside := 0.0
	var where := {}
	var last: float = game.clock
	while game.clock < seconds and game.winner < 0:
		await get_tree().physics_frame
		var delta: float = game.clock - last
		last = game.clock
		for n: Npc in game.npcs:
			var wants: bool = n.alive() and n.slow <= 0.0 and n.stairs <= 0.0 and (n.state == Npc.WANDER and n.pause <= 0.0 and n._goal != Vector3.INF or n.state in [Npc.LEAVE, Npc.FLEE]
				or n.state == Npc.QUEUE and game.flat(n.position, game.stalls[n.stall].position) > 5.5)
			if not wants:
				anchor.erase(n)
				continue
			walking += delta
			var by_cart := false
			for s: Stall in game.stalls:
				if s.in_use:
					var local := s.to_local(n.position)
					inside += delta * float(absf(local.x) < 0.8 and absf(local.z) < 0.45 and not s.carried)
					by_cart = by_cart or game.flat(s.position, n.position) < 2.2
			if not anchor.has(n) or anchor[n][2] != n.state or game.flat(anchor[n][0], n.position) > 0.8:
				anchor[n] = [n.position, game.clock, n.state, false]
			elif game.clock - anchor[n][1] > STILL:
				var kind := "cart" if by_cart else "elsewhere"
				stuck[kind] += delta
				if not anchor[n][3]:
					anchor[n][3] = true
					times[kind] += 1
					var key := "%s at %s" % [["off", "wander", "queue", "eat", "flee", "sick", "dead", "leave", "hunt", "stun", "complain"][n.state], kind]
					where[key] = where.get(key, 0) + 1
	print("walked %.0f s: stuck at a cart %d times for %.1f s, elsewhere %d times for %.1f s; %.1f s inside a cart  %s" % [walking, times.cart, stuck.cart, times.elsewhere, stuck.elsewhere, inside, where])
	var ok: bool = stuck.cart + stuck.elsewhere < walking * 0.002 and inside < walking * 0.002
	print("%s: people get where they are going" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)
