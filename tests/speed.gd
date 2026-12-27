extends Node
## Measures frame time in a busy match with vsync off: godot --path . res://tests/speed.tscn

func _ready() -> void:
	var game: Node = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await get_tree().create_timer(0.5).timeout
	game.start_solo(0, 3, 1)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().create_timer(3.0).timeout
	for view: Array in [["plaza", 0.0], ["street", PI / 2], ["night", 0.0]]:
		game.players[0].rotation.y += view[1]
		if view[0] == "night":
			game.clock = 130.0
			await get_tree().create_timer(1.0).timeout
		var frames := 0
		var worst := 0.0
		var process := 0.0
		var start := Time.get_ticks_usec()
		var last := start
		while Time.get_ticks_usec() - start < 4000000:
			await get_tree().process_frame
			frames += 1
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
		print("%-7s %.2f ms average (%d fps), worst %.1f ms, physics %.2f ms, %d draw calls" % [view[0], 4000.0 / frames, frames / 4, worst, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()
