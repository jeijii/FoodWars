extends Node
## Measures frame time in a busy match with vsync off: godot --path . res://tests/speed.tscn
## Add -- gore for only the worst cases: people dying all the time, and as many bodies as there can be.
## The view, the crowd and the random numbers are the same every run, so that runs can be compared.

func _ready() -> void:
	seed(1)
	var game: Node = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await get_tree().create_timer(0.5).timeout
	seed(1)
	game.start_solo(0, 3, 1)
	game.clock = 600.0  # as busy as it gets
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var screen := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, true)
	await get_tree().create_timer(3.0).timeout
	var me: Player = game.players[0]
	var next_kill := 0
	var victim := 0
	var deaths: Array[float] = []
	print("window %s, drawn at %d%%" % [get_window().size, roundi(get_viewport().scaling_3d_scale * 100)])
	var gory := "gore" in OS.get_cmdline_user_args()
	for view: Array in [["alive", Vector3(-15, 0, 9.5), PI / 2, 0.0], ["killing", Vector3(-15, 0, 9.5), PI / 2, 0.0], ["lying", Vector3(-15, 0, 9.5), PI / 2, 0.0]] if gory else [["west", Vector3(-44, 0, 9), -PI / 2, 0.0], ["street", Vector3(0, 0, 0), PI / 2, 0.0], ["across", Vector3(20, 0, 10), 0.6, 0.0], ["alley", Vector3(-24, 0, -24), PI, 0.0], ["night", Vector3(-44, 0, 9), -PI / 2, 875.0]]:
		me.place(view[1])
		me.rotation.y = view[2]
		me.pitch = 0.0
		if view[3] > 0.0:
			game.clock = view[3]
		if view[0] == "alive":
			for i in 28:
				_stand(game, i)
		await get_tree().create_timer(1.0).timeout
		var times: Array[float] = []
		var cpu := 0.0
		var gpu := 0.0
		var scripts := 0.0
		var start := Time.get_ticks_usec()
		var last := start
		while Time.get_ticks_usec() - start < 5000000:
			await get_tree().process_frame
			if view[0] == "killing" and Time.get_ticks_usec() > next_kill:
				next_kill = Time.get_ticks_usec() + 180000
				var n: Npc = game.npcs[victim % 28]
				if not n.alive():
					_stand(game, victim % 28)
				var began := Time.get_ticks_usec()
				game.hurt_npc(n, 500.0, 1, victim % 5 == 0, "hit", Vector3(0, 4, -7))
				deaths.append((Time.get_ticks_usec() - began) / 1000.0)
				victim += 1
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(screen) + RenderingServer.get_frame_setup_time_cpu()
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(screen)
			scripts += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		times.sort()
		var n := times.size()
		print("%-7s %.2f ms average (%d fps), slowest 1%% %.1f ms, worst %.1f ms | draw cpu %.2f gpu %.2f, process %.2f, physics %.2f | %d draw calls, %dk triangles" % [view[0], 5000.0 / n, n / 5, times[int(n * 0.99)], times[-1],
			cpu / n, gpu / n, scripts / n, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	if deaths:
		deaths.sort()
		print("one death costs %.2f ms on average, %.2f at worst" % [deaths.reduce(func(a: float, b: float) -> float: return a + b) / deaths.size(), deaths[-1]])
	get_tree().quit()


func _stand(game: Node, i: int) -> void:
	var n: Npc = game.npcs[i]
	n.spawn(Npc.CUSTOMER, Vector3(-19.0 - i / 7 * 1.6, 0, 6.8 + 0.8 * (i % 7)), i)
	n.pause = 99.0
	n.hunger = 99.0
