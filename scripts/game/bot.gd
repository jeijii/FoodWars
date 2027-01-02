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
var _vermin := -1  # the rat they are after
var _errand := 6.0
var _quiet := 0.0
var _parked := 0.0
var _shake_for := 1.0  # how long to shake the can this time
var _fly_for := 0.0


func _init(main: Node, seat: int, difficulty: int) -> void:
	game = main
	slot = seat
	level = Rules.BOT_LEVELS[difficulty]
	_errand = randf_range(5, 14)


## Nobody looks for trouble in the first minutes. After that it is up to how they are, and to how well somebody else is doing.
func _nerve() -> float:
	var nerve: float = level.aggression * Rules.rush(game.clock)
	if game.target >= 0 and game.target != slot:
		nerve += level.aggression * (0.6 if game.stalls[game.target].money >= Rules.WIN_MONEY * Rules.ALMOST else 0.25)
	return minf(nerve, 0.9)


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
	_quiet = 0.0 if not game.queue(slot).is_empty() else _quiet + delta
	_augments(me, stall, delta)
	if me.state != Player.OK:
		_job = ""
		if me.state == Player.TIED and randf() < delta * (3.0 + 5.0 * level.speed):
			game.act(slot, "struggle")
		return
	if me.jet:
		_fly_for -= delta
		if _fly_for <= 0.0:
			game.act(slot, "power_up", me.key_of("jet"))
	if me.charge >= 0.0 and _job != "fight":  # the fight is over, but the can is not
		game.act(slot, "power_up", me.charging)
	if not stall.poisoned:
		_noticed = false
	if _job.is_empty() or _until <= 0.0:
		_choose(me, stall)
	call("_do_" + _job, me, stall, delta)


## Picks something when there is something to pick, and uses what does not need a fight.
func _augments(me: Player, stall: Stall, delta: float) -> void:
	if not me.offer.is_empty() and randf() < delta * 0.5:
		game.act(slot, "augment", randi() % me.offer.size())
	if me.state != Player.OK or me.pushing:
		return
	if me.ready_for("mariachi") and stall.usable() and stall.total() > 3 and game.queue(slot).size() < 2 and _near(me, stall) and randf() < delta:
		_use(me, "mariachi")
	for id: String in ["snitch", "review"]:
		if me.ready_for(id) and game.clock > 60.0 and randf() < delta * _nerve() * 0.3:
			_use(me, id)
	if randf() < delta * level.aggression * 0.6 * _nerve():
		for id: String in ["plane", "steam", "vomit", "relieve"]:
			if me.ready_for(id):
				_use_big(me, id)
				return


func _near(me: Player, stall: Stall) -> bool:
	return me.position.distance_to(stall.position) < 6.0


func _use(me: Player, id: String) -> void:
	game.act(slot, "power", me.key_of(id))


## The plane goes to the richest cart in view. Everything else needs somebody close by.
func _use_big(me: Player, id: String) -> void:
	if id == "plane":
		var rich: int = game.leader(slot)
		if rich < 0:
			return
		var at: Vector3 = game.stalls[rich].position
		var d := Vector2(at.x - me.position.x, at.z - me.position.z).length()
		if d > Rules.PLANE_RADIUS + 3.0 and d < Rules.PLANE_REACH and game.town.line_clear(me.position, at):
			_aim(me, at + Vector3(0, 0.6, 0))
			_use(me, id)
		return
	for p: Player in game.players:
		if _knows(p) and p.position.distance_to(me.position) < 8.0 and game.town.line_clear(me.position, p.position):
			if id != "steam":
				_aim(me, p.position + Vector3.UP)
			_start("fight", 9.0, p.slot)
			_use(me, id)
			return


## Somebody to pick a fight with? A customer is none of our business, and nor is a rat that did nothing.
func _knows(p: Player) -> bool:
	return p.active and p.slot != slot and p.state != Player.DEAD and p.guise == 0 and (not p.rat or p.slot == _vermin)


## A rat has been at our food.
func bitten(by: int) -> void:
	if randf() < level.notice * 0.5:
		_vermin = by
		_start("fight", 6.0, by)


## There goes our cart.
func robbed(by: int) -> void:
	_start("fight", 12.0, by)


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
	if stall.carried and stall.pusher != slot:  # somebody has it
		_start("fight", 6.0, stall.pusher)
		return
	if stall.carried:
		_start("park", 25.0, -1, _spot if _job == "park" and _spot != Vector3.INF else _pitch(stall))
		return
	_vermin = -1
	if me.carry > 0:
		_start("deposit", 30.0)
		return
	if me.hurt_ago < 2.5 and me.attacker >= 0 and me.attacker != slot and randf() < _nerve() + 0.12:
		var foe: Player = game.players[me.attacker]
		if foe.active and foe.state != Player.DEAD and foe.position.distance_to(me.position) < 12.0:
			_start("fight", 5.0, me.attacker)
			return
	if stall.poisoned and _noticed and stall.total() + stall.tray.size() > 0:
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
	if not me.has_room():  # food goes before guns
		me.held = me.find(Player.WEAPON)
		game.act(slot, "drop")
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


## Worth a long walk while it stands still and there is something in it.
func _truck_worth(me: Player) -> float:
	if not game.truck.on or not game.truck.still or game.truck.crates == 0:
		return -INF
	return 22.0 + 20.0 * float(level.aggression) - me.position.distance_to(game.truck_back())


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


## Pick on whoever has the target on them, whoever is winning, or whoever is close. It earns nothing, so it is only worth it
## for somebody who is ahead. Otherwise, back to work.
func _start_mischief(me: Player) -> void:
	var best := -1
	var best_score := -INF
	for i in Rules.MAX_PLAYERS:
		var s: Stall = game.stalls[i]
		if i == slot or not s.in_use or s.money <= game.stalls[slot].money:
			continue
		var score := s.money * 0.05 - s.position.distance_to(me.position) + randf() * 25.0 + (18.0 if i == game.target else 0.0)
		if score > best_score:
			best_score = score
			best = i
	if best < 0:
		_start("cook", 1.0)
	elif not game.stalls[best].poisoned and randf() < 0.75:
		_start("sabotage", 24.0, best)
	elif game.stalls[best].money > 0 and game.clock > game.stalls[best].spared and randf() < 0.6:
		_start("wreck", 20.0, best)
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
		_path = game.town.path(me.position, goal, true)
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
	if not _ready_to_think():
		return
	var info := stall.info()
	var line: int = game.queue(slot).size()
	var on := 0
	for i in Rules.SLOTS:
		var t: float = stall.cook[i][0]
		if t >= 0.0:
			on += 1
			if t >= _targets[i]:
				_targets[i] = _aim_time(info)
				game.act(slot, "slot", i, _prep_amount(info) if stall.wants_prep(i) else 1.0)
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
				_targets[i] = _aim_time(info)
				game.act(slot, "slot", i, _prep_amount(info) if stall.wants_prep(i) else 1.0)
				return


func _prep_amount(info: Dictionary) -> float:
	return clampf((info.prep_from + info.prep_to) / 2.0 + randf_range(-0.16, 0.16) * level.slop, 0.1, 1.1)


func _aim_time(info: Dictionary) -> float:
	return clampf((info.from + info.to) / 2.0 + randf_range(-1.3, 1.3) * level.slop, 0.8, info.burnt - 0.1)


func _do_deposit(me: Player, stall: Stall, delta: float) -> void:
	if me.carry == 0:
		_job = ""
	elif _at_cart(me, stall, delta):
		game.act(slot, "deposit")
		if stall.total() >= stall.capacity() and me.find(Player.CRATE):  # no room for the rest
			me.held = me.find(Player.CRATE)
			game.act(slot, "drop")
		_job = ""


func _do_dump(me: Player, stall: Stall, delta: float) -> void:
	if not stall.poisoned or stall.total() + stall.tray.size() == 0:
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
	elif game.flat(me.position, game.truck_back()) < 1.3:
		_look(me, game.truck.at - me.position, delta)
		if me.hold_kind.is_empty():
			game.act(slot, "hold", 0, 0.0, "unload" if game.truck.open else "open")
	else:
		_go(me, game.truck_back(), delta)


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
	if stall.carried and stall.pusher != slot:
		_job = ""
		return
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
	var far: bool = me.got("stream") and me.position.distance_to(victim.position) < Rules.STREAM - 1.0 and game.town.line_clear(me.position, victim.position)
	if far or me.position.distance_to(victim.position) < 1.9 or _go(me, victim.position + victim.basis.x * 1.7, delta, 0.8):
		_look(me, victim.position - me.position, delta)
		if me.hold_kind.is_empty():
			game.act(slot, "hold", _index, 0.0, "pee" if far or randf() < 0.55 else "poo")


## One good punch at the cart, which costs them.
func _do_wreck(me: Player, _stall: Stall, delta: float) -> void:
	var victim: Stall = game.stalls[_index]
	if not victim.in_use or victim.carried or victim.flying or game.clock < victim.spared:
		_job = ""
	elif me.position.distance_to(victim.position) < 1.9 or _go(me, victim.position + victim.basis.x * 1.7, delta, 0.8):
		_look(me, victim.position - me.position, delta, -0.3)
		me.held = 0
		if _ready_to_think():
			game.act(slot, "attack")


func _do_fight(me: Player, _stall: Stall, delta: float) -> void:
	var foe: Player = game.players[_index]
	if not _knows(foe):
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
	if me.shaking() and me.charge > _shake_for:
		_aim(me, foe.position + Vector3.UP)
		game.act(slot, "power_up", me.charging)
	if me.ready_for("spin") and d < 6.0 and (me.hurt_ago < 0.3 or foe.charge > 0.5) and randf() < delta * 6.0 * level.speed:
		_use(me, "spin")
	if not _ready_to_think():
		return
	if clear and randf() < level.aim * 0.5:
		if me.ready_for("smash") and d > 3.5 and d < Rules.SMASH_FAR:
			_aim(me, foe.position)
			_use(me, "smash")
		elif me.ready_for("jet") and d < 4.0 and me.hp < 55.0 and me.fuel > 50.0:  # a cloud in the face, and away
			_fly_for = 0.8
			_use(me, "jet")
		elif me.ready_for("slide") and d > 2.0 and d < 8.0 and me.charge < 0.0:
			_aim(me, foe.position + Vector3.UP)
			_use(me, "slide")
	var throw := ""
	for one: Array in [["slap", 0.0, 3.0], ["hook", 3.0, 14.0], ["curry", 0.0, 9.0], ["shaker", 0.0, 5.5], ["shot", 1.5, 12.0]]:
		if me.ready_for(one[0]) and d >= one[1] and d < one[2]:
			throw = one[0]
	if clear and throw and me.charge < 0.0 and randf() < level.aim * 0.6:
		_aim(me, foe.position + Vector3.UP * (0.6 if throw == "curry" else 1.0))
		me.rotation.y += randf_range(-0.12, 0.12) * (1.0 - level.aim)
		_shake_for = randf_range(0.6, 2.4)
		_use(me, throw)
	elif d < reach + 0.4 and clear and randf() < 0.3 + 0.7 * level.aim:
		me.rotation.y += randf_range(-0.2, 0.2) * (1.0 - level.aim)
		game.act(slot, "attack")
