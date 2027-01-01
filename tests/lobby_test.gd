extends Node
## Three copies of the game over localhost, by way of the lobby: `-- host <folder>`, `-- guest <folder>` and `-- late <folder>`.
## Guest: picks, gets refused a taken character, readies up, plays, returns to the lobby. Late: drops into the running match.

var game: Node
var lobby: Lobby
var role := ""
var out := ""
var failed := false


func _ready() -> void:
	role = OS.get_cmdline_user_args()[0]
	out = OS.get_cmdline_user_args()[1]
	game = load("res://main.tscn").instantiate()
	Online.wanted = false
	game.name = "Main"
	get_tree().root.add_child.call_deferred(game)
	await _wait(0.5)
	lobby = game.lobby
	if role == "host":
		game.menu.pick(Rules.LEE)
		game.host_lobby()
		lobby.set_rules(1, 0)
		await _until("a guest came in", func() -> bool: return lobby.humans() == 2, 20.0)
		await _until("the guest is ready", func() -> bool: return lobby.everyone_ready() and lobby.seats[1][1] == Rules.TITO, 15.0)
		await _shot("host")
		lobby.launch()
		await _until("match started with the right people", func() -> bool: return game.playing and game.players[0].who == Rules.LEE and game.players[1].who == Rules.TITO and game.players[2].is_bot and not game.players[3].active, 3.0)
		await _until("a third dropped in as Raj", func() -> bool: return game.peers.size() == 3 and game.players.any(func(p: Player) -> bool: return p.active and not p.is_bot and p.who == Rules.RAJ), 25.0)
		await _wait(1.5)
		game._win(0)
		await _wait(0.5)
		game.send("lobby")
		await _until("back in the lobby with everyone", func() -> bool: return lobby.open and not game.playing and lobby.humans() == 3, 3.0)
		await _until("the guest left and the seat is free", func() -> bool: return lobby.humans() < 3, 15.0)
		await _wait(4.0)  # let the others finish first
	elif role == "guest":
		game.menu.pick(Rules.LEE)
		game.join_lobby("127.0.0.1")
		await _until("in the lobby, given a free character", func() -> bool: return lobby.open and lobby.my_seat() == 1 and lobby.seats[1][1] == Rules.FRANK, 10.0)
		lobby.pick(Rules.LEE)
		lobby._ask.rpc_id(1, Rules.LEE, false)  # and around the check on our side
		await _wait(0.6)
		_check("cannot take the host's character", lobby.seats[1][1] == Rules.FRANK)
		game.menu._choose(Rules.TITO)
		await _until("switched to Tito", func() -> bool: return lobby.seats[1][1] == Rules.TITO, 3.0)
		await _shot("guest")
		_check("sees the host's settings", lobby.bot_count == 1 and lobby.level == 0)
		lobby.set_ready(true)
		await _until("match started", func() -> bool: return game.playing and game.my_slot == 1 and game.players[1].who == Rules.TITO, 10.0)
		await _until("back in the lobby after the match", func() -> bool: return lobby.open and not game.playing and lobby.humans() == 3, 40.0)
		_check("not ready any more", not lobby.seats[1][3])
		await _wait(0.5)
		await _shot("again")
	else:
		await _wait(6.0)
		game.join_lobby("127.0.0.1")
		await _until("sees that the match is running", func() -> bool: return lobby.open and lobby.running and lobby.humans() == 2, 20.0)
		game.menu._choose(Rules.RAJ)
		await _wait(0.4)
		await _shot("late")
		game.menu._press_go()
		await _until("dropped in as Raj", func() -> bool: return game.playing and game.players[game.my_slot].who == Rules.RAJ, 5.0)
		await _until("came along to the lobby", func() -> bool: return lobby.open and not game.playing and not lobby.running, 15.0)
		await _wait(2.0)
	get_tree().quit(1 if failed else 0)


func _until(what: String, condition: Callable, seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not condition.call():
		await _wait(0.1)
		left -= 0.1
	_check(what, condition.call())


func _check(what: String, ok: bool) -> void:
	failed = failed or not ok
	print("%s: %s: %s" % ["PASS" if ok else "FAIL", role, what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/l_%s.png" % [out, name])
