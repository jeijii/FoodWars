extends Node
## Two-process check over localhost. Run one with `-- host` and one with `-- client`.
## The client restocks, cooks and serves through real network calls.

var game: Node3D
var role := "host"
var failed := false


func _ready() -> void:
	role = OS.get_cmdline_user_args()[0]
	game = load("res://main.tscn").instantiate()
	game.name = "Main"
	get_tree().root.add_child.call_deferred(game)
	await get_tree().create_timer(0.5).timeout
	if role == "host":
		game.host()
		await get_tree().create_timer(30.0).timeout
		_finish()
	else:
		game.join("127.0.0.1")
		await _play()
		_finish()


func _wait_for(what: String, condition: Callable, seconds := 15.0) -> void:
	var left := seconds
	while left > 0.0 and not condition.call():
		await get_tree().create_timer(0.1).timeout
		left -= 0.1
	var ok: bool = condition.call()
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _play() -> void:
	await _wait_for("joined as player 2", func() -> bool: return game.my_slot == 1)
	if failed:
		return
	var stall: Stall = game.stalls[1]
	var me: Player = game.players[1]
	await _wait_for("own stall synced", func() -> bool: return stall.in_use)
	me.position = game.BINS[1] + Vector3(0, 0, 2)
	await get_tree().create_timer(0.3).timeout
	game.send_action("restock")
	await _wait_for("restocked", func() -> bool: return stall.supply == Rules.SUPPLY_PER_RESTOCK)
	me.position = stall.position + Vector3(0, 0, 1.5)
	await get_tree().create_timer(0.3).timeout
	game.send_action("grill", 0)
	await _wait_for("sausage on grill", func() -> bool: return stall.grill[0] >= 0.0)
	await _wait_for("cooked perfectly", func() -> bool: return stall.grill[0] >= Rules.COOK_PERFECT_FROM + 0.5)
	game.send_action("grill", 0)
	await _wait_for("on the tray", func() -> bool: return stall.tray == ["perfect"])
	await _wait_for("customer at cart", func() -> bool: return game.customers.any(
		func(c: Customer) -> bool: return c.active and c.stall == 1 and c.position.distance_to(stall.position) <= 1.9))
	game.send_action("serve")
	await _wait_for("paid", func() -> bool: return stall.money == Rules.PRICE_PERFECT)
	game.send_action("cart")
	await _wait_for("cart picked up", func() -> bool: return stall.carried)


func _finish() -> void:
	get_tree().quit(1 if failed else 0)
