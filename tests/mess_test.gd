extends Node
## Feeds bad food to a few customers and photographs the consequences:
## godot --path . res://tests/mess_test.tscn -- <folder>

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var game: Node = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await get_tree().create_timer(0.5).timeout
	game.start_solo(0, 0, 1)
	game._chaos_timer = 9999.0  # no tornado in the middle of this
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var me: Player = game.players[0]
	me.set_process_unhandled_input(false)
	game.stalls[0].money = 100
	var stage := Vector3(-14.5, 0, -8)
	me.place(stage + Vector3(4.4, 0, 0.5))
	me.rotation.y = PI / 2
	me.pitch = -0.12
	for i in 3:
		var n: Npc = game.npcs[i]
		n.spawn(Npc.CUSTOMER, stage + Vector3(-0.6 - i * 0.6, 0, -1.8 + i * 1.8), i * 3)
		n.state = Npc.EAT
		n.poison = true
		n.owner_slot = 0
		n.timer = 0.1 + i * 0.35
	var start: float = game.clock
	for shot: Array in [["1", 2.6], ["2", 3.5], ["3", 5.4], ["4", 7.3], ["5", 7.75], ["6", 9.5]]:
		while game.clock - start < shot[1]:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/m_%s.png" % [out, shot[0]])
	print("states ", range(3).map(func(i: int) -> int: return game.npcs[i].state), " heaps ", range(3).map(func(i: int) -> bool: return game.npcs[i].poison), " money ", game.stalls[0].money, " splats ", game.mess._next, " fps ", Engine.get_frames_per_second())
	get_tree().quit()
