extends Node
## Hosts a real Steam lobby, finds it by its code, leaves through the menu, and does it all again.
## Needs Steam running and signed in: godot --path . res://tests/steam_test.tscn

var failed := false


func _ready() -> void:
	# Step out of the way, so that the game is the current scene and can reload itself as usual.
	await get_tree().process_frame
	get_tree().current_scene = null
	var codes: Array[String] = []
	get_tree().change_scene_to_file("res://main.tscn")
	for turn in 2:
		await _wait(1.5)
		var game: Node = get_tree().current_scene
		var online: Online = game.online
		_check("Steam ready", online.ready_to_play)
		if failed:
			break
		online.failed.connect(func(why: String) -> void: _check(why, false))
		game.host_steam()
		for i in 150:
			if game.lobby.open:
				break
			await _wait(0.1)
		_check("lobby shows our Steam name", game.lobby.open and game.lobby.seats[0][2] != "")
		game.lobby.launch()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_check("hosting on a Steam peer", game.playing and game.multiplayer.multiplayer_peer.get_class() == "SteamMultiplayerPeer" and game.multiplayer.is_server())
		if failed:
			break
		codes.append(online.code)
		await _wait(2.0)
		_check("match is running", game.clock > 1.0)
		var seen := []
		online.found.connect(func(games: Array) -> void: seen.append_array(games))
		online._search("browse")
		await _wait(3.0)
		_check("search finds it with its code", seen.any(func(g: Dictionary) -> bool: return g.lobby == online.lobby and g.code == codes[-1]))
		game.leave()
		await _wait(0.5)
		_check("back at the menu", is_instance_valid(get_tree().current_scene) and not get_tree().current_scene.playing and Menu.message == "")
	if not failed:
		var game: Node = get_tree().current_scene
		game.host_steam()
		game.start_solo(0, 3, 1)
		game._chaos_timer = 9999.0  # no tornado in the middle of this
		await _wait(4.0)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_check("a late lobby does not disturb a solo game", game.playing and game.online.lobby == 0 and game.multiplayer.multiplayer_peer is OfflineMultiplayerPeer and game.clock > 3.0)
	_check("a new code each time", codes.size() == 2 and codes[0] != codes[1])
	get_tree().quit(1 if failed else 0)


func _check(what: String, ok: bool) -> void:
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
