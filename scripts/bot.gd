class_name Bot
extends RefCounted
## Runs one computer player on the host, using exactly the same actions a person has.

var game: Node  # the main scene
var slot := 0
var level: Dictionary
var _think := 0.0
var _job := ""
var _index := -1
var _spot := Vector3.INF
var _path := PackedVector3Array()
var _step := 0
var _goal := Vector3.INF
var _stuck := 0.0
var _side := 0.0
var _until := 0.0
var _targets: Array[float] = [0.0, 0.0, 0.0]
var _noticed := false
var _errand := 6.0
var _quiet := 0.0
var _hold_for := 0.0
var _parked := 0.0
var _shake_for := 1.0  # how long to shake the can this time
var _fly_for := 0.0


func _init(main: Node, seat: int, difficulty: int) -> void:
	game = main
	slot = seat
	level = Rules.BOT_LEVELS[difficulty]
	_errand = randf_range(5, 14)


## Nobody looks for trouble in the first minutes. After that it is up to how they are.
func _nerve() -> float:
	return level.aggression * Rules.rush(game.clock)


func tick(delta: float) -> void:
	var me: Player = game.players[slot]
	var stall: Stall = game.stalls[slot]
	me.wish = Vector3.ZERO
	me.jump = false
	me.sprint = false
	_think -= delta
	_errand -= delta
	_until -= delta
	_parked += delta
	if me.driving:  # they only want what is in the back
		game.act(slot, "exit")
		return
	_quiet = 0.0 if not game.queue(slot).is_empty() else _quiet + delta
	if me.state != Player.OK:
		_job = ""
		if me.state == Player.TIED and randf() < delta * (3.0 + 5.0 * level.speed):
			game.act(slot, "struggle")
		return
	if me.jet:
		_fly_for -= delta
		if _fly_for <= 0.0:
			game.act(slot, "move_up")
	if me.charge >= 0.0 and _job != "fight":  # the fight is over, but the can is not
		game.act(slot, "ability_up")
	if me.ult >= 100.0 and randf() < delta * level.aggression * 2.0:
		_use_ult(me)
	if not stall.poisoned:
		_noticed = false
	if _job.is_empty() or _until <= 0.0:
		_choose(me, stall)
	call("_do_" + _job, me, stall, delta)


## The plane goes to the richest cart in view. Everything else needs somebody close by.
func _use_ult(me: Player) -> void:
	if me.who == Rules.FRANK:
		var rich: int = game.leader(slot)
		if rich < 0:
			return
		var at: Vector3 = game.stalls[rich].position
		var d := Vector2(at.x - me.position.x, at.z - me.position.z).length()
		if d > Rules.PLANE_RADIUS + 3.0 and d < Rules.PLANE_REACH and game.town.line_clear(me.position, at):
			_aim(me, at + Vector3(0, 0.6, 0))
			game.act(slot, "ult")
		return
	for p: Player in game.players:
		if p.active and p.slot != slot and p.state != Player.DEAD and p.position.distance_to(me.position) < 8.0 and game.town.line_clear(me.position, p.position):
			if me.who != Rules.LEE:
				_aim(me, p.position + Vector3.UP)
			_start("fight", 9.0, p.slot)
			game.act(slot, "ult")
			return


## Looks straight at something, at once.
func _aim(me: Player, at: Vector3) -> void:
	var to := at - me.eye()
	me.rotation.y = atan2(-to.x, -to.z)
	me.pitch = atan2(to.y, Vector2(to.x, to.z).length())


## A customer just exploded. Dim bots do not make the connection.
func suspect() -> void:
	if randf() < level.notice + 0.1:
		_noticed = true


func _start(job: String, seconds: float, index := -1, spot := Vector3.INF) -> void:
	if game.players[slot].hold_kind != "":
		game.act(slot, "release")
	_job = job
	_until = seconds
	_index = index
	_spot = spot
	_goal = Vector3.INF
	_stuck = 0.0


func _choose(me: Player, stall: Stall) -> void:
	var cooking := stall.cook.any(func(c: Array) -> bool: return c[0] >= 0.0)
	if me.carry == 0 and me.find(Player.CRATE):
		me.held = me.find(Player.CRATE)
	if stall.carried:
		_start("park", 25.0, -1, _spot if _job == "park" and _spot != Vector3.INF else _pitch(stall))
		return
	if me.carry > 0:
		_start("deposit", 30.0)
		return
	if me.hurt_ago < 2.5 and me.attacker >= 0 and me.attacker != slot and randf() < _nerve() + 0.12:
		var foe: Player = game.players[me.attacker]
		if foe.active and foe.state != Player.DEAD and foe.position.distance_to(me.position) < 12.0:
			_start("fight", 5.0, me.attacker)
			return
	if stall.poisoned and _noticed:
		_start("dump", 12.0)
		return
	if stall.ban > 3.0 and randf() < _nerve() + 0.05:
		_start_mischief(me)
		return
	if stall.total() == 0 and stall.tray.is_empty() and not cooking:
		_source(me)
		return
	if not Rules.is_open(game.hour_now()) and not cooking:  # nobody to sell to: fetch food, or make trouble
		if stall.total() + Rules.CRATE_SERVINGS <= stall.capacity():
			_source(me)
		elif randf() < _nerve():
			_start_mischief(me)
		else:
			_start("cook", 4.0)
		return
	var rate: float = game.going_rate(Town.district(stall.position))
	if _parked > 25.0 and stall.usable() and not cooking and rate < 0.8 and randf() < 0.35:
		var better := _pitch(stall)
		if game.going_rate(Town.district(better)) > rate + 0.2:
			_start("park", 45.0, -1, better)
			return
	if stall.usable() and (not game.queue(slot).is_empty() or cooking):
		_start("cook", 2.5)
		return
	if stall.total() <= 4:
		_source(me)
		return
	if stall.total() + Rules.CRATE_SERVINGS <= stall.capacity() and _truck_worth(me) > 0.0 and randf() < level.aggression * 0.3:
		_start("truck", 30.0)
		return
	if _errand <= 0.0:
		_errand = randf_range(10, 26) / (0.6 + level.aggression)
		if randf() < _nerve():
			_start_mischief(me)
			return
		var loot := _nearest_pickup(me, 34.0)
		if loot >= 0:
			_start("loot", 14.0, loot)
			return
	if _quiet > 16.0 and _parked > 30.0:
		_start("park", 45.0, -1, _pitch(stall))
		return
	_start("cook", 1.5)


func _source(me: Player) -> void:
	var best := -1
	var best_score := -INF
	for i: int in game.pickups.size():
		var p: Dictionary = game.pickups[i]
		if p.kind == "crate":
			var score: float = [0.0, 14.0, 42.0, 14.0][p.arg] - me.position.distance_to(p.at) + randf() * 6.0
			if score > best_score:
				best_score = score
				best = i
	var bin := -1
	for i in Town.BINS.size():
		var score: float = 14.0 - me.position.distance_to(Town.BINS[i].at) * 0.7 + 2.0 * game.bins[i] + randf() * 8.0
		if game.bins[i] > 0 and score > best_score:
			best_score = score
			bin = i
	if _truck_worth(me) + randf() * 6.0 > best_score:
		_start("truck", 30.0)
	elif bin >= 0:
		_start("grab", 25.0, bin)
	elif best >= 0:
		_start("loot", 20.0, best)
	else:
		_start("cook", 1.0)


## Worth a long walk, if there is something in it and nobody is at the wheel.
func _truck_worth(me: Player) -> float:
	if not game.truck.on or game.truck.driver >= 0 or game.truck.crates == 0:
		return -INF
	return 22.0 + 20.0 * float(level.aggression) - me.position.distance_to(game.truck.at)


func _nearest_pickup(me: Player, reach: float) -> int:
	var best := -1
	for i: int in game.pickups.size():
		var p: Dictionary = game.pickups[i]
		if p.kind == "mine" or p.kind == "crate" or (p.kind == "weapon" and not me.has_room()):
			continue
		var d: float = p.at.distance_to(me.position)
		if d < reach:
			reach = d
			best = i
	return best


## Pick on whoever is winning, or whoever is close.
func _start_mischief(me: Player) -> void:
	var best := -1
	var best_score := -INF
	for i in Rules.MAX_PLAYERS:
		var s: Stall = game.stalls[i]
		if i == slot or not s.in_use:
			continue
		var score := s.money * 0.05 - s.position.distance_to(me.position) + randf() * 25.0
		if score > best_score:
			best_score = score
			best = i
	if best < 0:
		_start("cook", 1.0)
	elif not game.stalls[best].poisoned and randf() < 0.6:
		_start("sabotage", 24.0, best)
	else:
		_start("fight", 15.0, best)


## Somewhere hungry, not too far, that no rival has taken.
func _pitch(stall: Stall) -> Vector3:
	var best := stall.position
	var best_score := -INF
	for k in Town.HOTSPOTS.size() * 2:
		var place := k % Town.HOTSPOTS.size()
		var h: Vector3 = Town.HOTSPOTS[place].at
		var at: Vector3 = game.town.nearest_free(h + Vector3(randf_range(-12, 12), 0, randf_range(-1.5, 1)))
		var score := 30.0 * float(game.going_rate(place)) - at.distance_to(stall.position) * 0.3 - at.distance_to(h) * 0.15
		if not game.cart_fits(at):
			score -= 100.0
		for i in Rules.MAX_PLAYERS:
			if i != slot and game.stalls[i].in_use:
				score -= maxf(0.0, 9.0 - game.stalls[i].position.distance_to(at)) * 2.0
		if score > best_score:
			best_score = score
			best = at
	return best


# --- Jobs ----------------------------------------------------------------

func _go(me: Player, goal: Vector3, delta: float, close := 0.5) -> bool:
	var flat := Vector3(goal.x - me.position.x, 0, goal.z - me.position.z)
	if flat.length() < close:
		return true
	if goal.distance_to(_goal) > 1.0 or _path.is_empty():
		_goal = goal
		_path = game.town.path(me.position, goal)
		_step = 0
	if _step >= _path.size():
		_path.clear()
		_look(me, flat, delta)
		me.wish = flat.normalized()
		return false
	var to := _path[_step] - me.position
	to.y = 0
	if to.length() < 0.35:
		_step += 1
	var dir := to.normalized()
	# Walk around carts, which are not on the grid.
	for s: Stall in game.stalls:
		if s.in_use and not s.carried and s.position.distance_to(goal) > 1.8:
			var away := me.position - s.position
			away.y = 0
			if away.length() < 2.2 and away.dot(dir) < 0.0:
				var side := Vector3(-away.z, 0, away.x).normalized()
				dir = (dir * 0.4 + side * signf(side.dot(dir) + 0.01)).normalized()
	if _side > 0.0:
		_side -= delta
		dir = Vector3(-dir.z, 0, dir.x) * (1.0 if slot % 2 else -1.0) + dir * 0.3
	me.wish = dir.normalized() * float(level.speed)
	me.sprint = flat.length() > 7.0 and level.speed > 0.9
	_look(me, to, delta)
	if Vector2(me.get_real_velocity().x, me.get_real_velocity().z).length() < 0.6:
		_stuck += delta
		if _stuck > 0.7:
			_stuck = 0.0
			_side = 0.5
			me.jump = true
			_path.clear()
	else:
		_stuck = maxf(_stuck - delta, 0.0)
	return false


## Behind the cart if possible, or anywhere in reach when something is in the way.
func _at_cart(me: Player, stall: Stall, delta: float) -> bool:
	return _go(me, game.town.nearest_free(stall.station()), delta, 0.55) or (_stuck > 0.35 and game.flat(me.position, stall.position) < Rules.REACH - 0.3)


func _look(me: Player, to: Vector3, delta: float, height := 0.0) -> void:
	if Vector2(to.x, to.z).length() > 0.05:
		me.rotation.y = lerp_angle(me.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-delta * 10.0))
		me.pitch = lerpf(me.pitch, atan2(height, Vector2(to.x, to.z).length()), 1.0 - exp(-delta * 8.0))


func _ready_to_think() -> bool:
	if _think > 0.0:
		return false
	_think = level.think * randf_range(0.7, 1.4)
	return true


func _do_cook(me: Player, stall: Stall, delta: float) -> void:
	if not stall.usable() or not _at_cart(me, stall, delta):
		return
	_look(me, -stall.basis.z, delta, -0.45)
	if stall.who == Rules.FIZZ:
		_hold_for -= delta
	if not _ready_to_think():
		return
	var info := Rules.CHARS[stall.who]
	var line: int = game.queue(slot).size()
	var on := 0
	for i in Rules.SLOTS:
		var t: float = stall.cook[i][0]
		if t >= 0.0:
			on += 1
			if t >= _targets[i]:
				_targets[i] = _aim_time(info)
				game.act(slot, "slot", i, 1.0)
				return
	var customer: Npc = game.front_customer(slot)
	if customer != null and not stall.tray.is_empty():
		var have := int(stall.tray[0][2])
		if have != customer.order and randf() < 0.55 + 0.45 * level.aim:
			game.act(slot, "top", 0 if (have ^ customer.order) & 1 else 1)
		else:
			game.act(slot, "serve")
		return
	if stall.total() > 0 and stall.tray.size() + on < mini(line + 1, Rules.TRAY_MAX):
		for i in Rules.SLOTS:
			if stall.cook[i][0] < 0.0:
				if stall.who == Rules.FIZZ and _hold_for > 0.0:
					return
				_hold_for = info.get("prep_seconds", 0.0) / (1.0 + Rules.FAST_BONUS * stall.ups[0])
				_targets[i] = _aim_time(info)
				var middle: float = (info.prep_from + info.prep_to) / 2.0 if info.prep else 1.0
				game.act(slot, "slot", i, clampf(middle + randf_range(-0.16, 0.16) * level.slop, 0.1, 1.1) if info.prep else 1.0)
				return


func _aim_time(info: Dictionary) -> float:
	return clampf((info.from + info.to) / 2.0 + randf_range(-1.3, 1.3) * level.slop, 0.8, info.burnt - 0.1)


func _do_deposit(me: Player, stall: Stall, delta: float) -> void:
	if me.carry == 0:
		_job = ""
	elif _at_cart(me, stall, delta):
		game.act(slot, "deposit")
		if me.carry > 0:  # no room for it
			game.act(slot, "drop")
		_job = ""


func _do_dump(me: Player, stall: Stall, delta: float) -> void:
	if not stall.poisoned:
		_job = ""
	elif _at_cart(me, stall, delta) and me.hold_kind.is_empty():
		game.act(slot, "hold", 0, 0.0, "dump")


func _do_grab(me: Player, _stall: Stall, delta: float) -> void:
	if me.carry > 0 or game.bins[_index] == 0:
		_job = ""
		return
	var bin: Vector3 = Town.BINS[_index].at
	if me.position.distance_to(bin) < 1.8 or _go(me, bin, delta, 1.8):
		_look(me, bin - me.position, delta, -0.4)
		if me.hold_kind.is_empty():
			game.act(slot, "hold", _index, 0.0, "bin")


func _do_truck(me: Player, _stall: Stall, delta: float) -> void:
	if me.carry > 0 or _truck_worth(me) == -INF:
		_job = ""
	elif game.truck_gap(me.position) < 1.5:
		_look(me, game.truck.at - me.position, delta)
		if me.hold_kind.is_empty():
			game.act(slot, "hold", 0, 0.0, "jack" if game.truck.driver == game.DELIVERY else "unload")
	else:
		_go(me, game.truck.at, delta)


func _do_loot(me: Player, _stall: Stall, delta: float) -> void:
	if _index >= game.pickups.size() or me.carry > 0:
		_job = ""
		return
	var p: Dictionary = game.pickups[_index]
	if _spot == Vector3.INF:
		_spot = p.at
	if p.at != _spot:  # someone got there first and the list shifted
		_job = ""
	elif _go(me, p.at, delta, 0.8):
		game.act(slot, "pick", _index)
		_job = ""


func _do_park(me: Player, stall: Stall, delta: float) -> void:
	if not stall.carried:
		if _parked < 2.0:
			_job = ""
		elif _at_cart(me, stall, delta) and _ready_to_think():
			game.act(slot, "cart")
		return
	if _go(me, _spot, delta, 1.2) or _until < 1.5:
		me.rotation.y = Town.facing(me.position)  # with the queue on the open side
		game._push_cart(stall, me)
		game.act(slot, "cart")
		if stall.carried:
			_start("park", 12.0, -1, _pitch(stall))
		else:
			_parked = 0.0
			_quiet = 0.0
			_job = ""


func _do_sabotage(me: Player, _stall: Stall, delta: float) -> void:
	var victim: Stall = game.stalls[_index]
	if victim.poisoned or not victim.in_use or victim.carried:
		_job = ""
		return
	var guard: Player = game.players[_index]
	if guard.can_act() and guard.position.distance_to(victim.position) < 3.0 and me.position.distance_to(victim.position) < 5.0:
		_start("fight", 8.0, _index)
		return
	if me.position.distance_to(victim.position) < 1.9 or _go(me, victim.position + victim.basis.x * 1.7, delta, 0.8):
		_look(me, victim.position - me.position, delta)
		if me.hold_kind.is_empty():
			game.act(slot, "hold", _index, 0.0, "pee" if randf() < 0.55 else "poo")


func _do_fight(me: Player, _stall: Stall, delta: float) -> void:
	var foe: Player = game.players[_index]
	if not foe.active or foe.state == Player.DEAD:
		_job = ""
		return
	var spewing := me.spewing()
	if me.weapon == 0 and me.carry == 0 and not spewing:
		me.held = me.find(Player.WEAPON)
	var to := foe.position - me.position
	var d := to.length()
	var reach := 1.7
	if spewing: reach = 9.0
	elif me.weapon == Rules.W_PISTOL: reach = 13.0
	elif me.weapon == Rules.W_ROCKET: reach = 16.0
	var clear: bool = game.town.line_clear(me.position, foe.position) and (d < 3.0 or not game.steamed(me))
	if d > reach or not clear:
		_go(me, foe.position, delta, 1.2)
	else:
		_look(me, to, delta, -0.5 if d > 1.0 else 0.0)
		if d < 4.0:
			me.wish = to.normalized().cross(Vector3.UP) * (0.7 if fmod(_until, 2.0) > 1.0 else -0.7)
	if spewing:
		return
	if me.charge > _shake_for:
		_aim(me, foe.position + Vector3.UP)
		game.act(slot, "ability_up")
	if me.who == Rules.LEE and me.move_cooldown <= 0.0 and d < 6.0 and (me.hurt_ago < 0.3 or foe.charge > 0.5) and randf() < delta * 6.0 * level.speed:
		game.act(slot, "move")
	if not _ready_to_think():
		return
	if clear and me.move_cooldown <= 0.0 and randf() < level.aim * 0.5:
		match me.who:
			Rules.FRANK:
				if d > 3.5 and d < Rules.SMASH_FAR:
					_aim(me, foe.position)
					game.act(slot, "move")
			Rules.RAJ:  # a cloud in the face, and away
				if d < 4.0 and me.hp < 55.0 and me.fuel > 50.0:
					_fly_for = 0.8
					game.act(slot, "move")
			Rules.FIZZ:
				if d > 2.0 and d < 8.0 and me.charge < 0.0:
					_aim(me, foe.position + Vector3.UP)
					game.act(slot, "move")
	if clear and d < [3.0, 14.0, 9.0, 5.5][me.who] and (me.who != Rules.LEE or d > 3.0) and me.cooldown <= 0.0 and me.charge < 0.0 and randf() < level.aim * 0.6:
		_aim(me, foe.position + Vector3.UP * (1.0 if me.who != Rules.RAJ else 0.6))
		me.rotation.y += randf_range(-0.12, 0.12) * (1.0 - level.aim)
		_shake_for = randf_range(0.6, 2.4)
		game.act(slot, "ability")
	elif d < reach + 0.4 and clear and randf() < 0.3 + 0.7 * level.aim:
		me.rotation.y += randf_range(-0.2, 0.2) * (1.0 - level.aim)
		game.act(slot, "attack")
