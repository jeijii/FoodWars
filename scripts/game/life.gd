class_name Life
extends RefCounted
## What people in the street do when they are not buying food: chat, laugh, fall out, dance, sit down, make phone calls,
## look in shop windows and film whatever is lying in the road. Host only. Everybody taking part stays a wandering
## customer, so anything else that happens to them (a scare, a car, a serenade) simply takes them out of it.

enum { TALK, SQUABBLE, DANCE, SIT, PHONE, WINDOW, FILM, SELFIE }
const MOST := 9  # scenes at once
const EAR := 10.0  # metres, to find somebody to do it with
const CROWD := 7  # around dancers and fights
const GIVE_UP := 9.0  # seconds, to get there
## In the middle of the bench, and which way it faces.
const BENCHES: Array[Array] = [[Vector3(-42.5, 0, -11.7), PI], [Vector3(2.8, 0, 11.8), 0.0], [Vector3(42.5, 0, 11.8), 0.0]]

var game: Node
var scenes: Array[Dictionary] = []  # {id, what, who, spots, late, at, age, long, ...}
var _ids := 0


func _init(main: Node) -> void:
	game = main


func _free(n: Npc) -> bool:
	return n.kind == Npc.CUSTOMER and n.state == Npc.WANDER and n.scene == 0 and n.stairs <= 0.0 and n.grudge <= 0.0


## Somebody has arrived somewhere and looks around for something to do.
func begin(n: Npc) -> bool:
	if not _free(n):
		return false
	for s in scenes:  # something to watch?
		if s.what in [DANCE, SQUABBLE] and s.who.size() < CROWD and s.age < s.long - 5.0 and game.flat(s.at, n.position) < EAR + 4.0:
			return _join(s, n)
	if scenes.size() >= MOST:
		return false
	var pals: Array = game.npcs.filter(func(o: Npc) -> bool: return o != n and _free(o) and game.flat(o.position, n.position) < EAR)
	pals.sort_custom(func(a: Npc, b: Npc) -> bool: return game.flat(a.position, n.position) < game.flat(b.position, n.position))
	var body := _body(n.position)
	if body != Vector3.INF and randf() < 0.7:
		return start(FILM, [n], body)
	var odds := {PHONE: 2, WINDOW: 2, SIT: 3}
	if pals.size() > 0:
		odds.merge({TALK: 7, SQUABBLE: 1, SELFIE: 2})
	if pals.size() > 1 and scenes.all(func(s: Dictionary) -> bool: return s.what != DANCE):
		odds[DANCE] = 2
	var pot := []
	for what: int in odds:
		for i: int in odds[what]:
			pot.append(what)
	var what: int = pot.pick_random()
	var many: int = {TALK: 1 + randi() % 2, SQUABBLE: 1, SELFIE: 1, DANCE: 4}.get(what, 0)
	return start(what, [n] + pals.slice(0, many))


## Get these people to do that. `at` is only needed for something to look at.
func start(what: int, who: Array, at := Vector3.INF) -> bool:
	var n: Npc = who[0]
	_ids += 1
	var s := {"id": _ids, "what": what, "who": [], "spots": [], "late": [], "at": at, "age": 0.0, "long": randf_range(8.0, 18.0), "turn": -1, "yaw": n.rotation.y}
	match what:
		TALK, SQUABBLE, SELFIE, DANCE:
			s.at = _room(n.position.lerp(who[1].position, 0.5) if who.size() > 1 else n.position, 1.9 if what in [DANCE, SQUABBLE] else 0.8)
			if s.at == Vector3.INF:
				return false
			if what == SQUABBLE:
				s.long = randf_range(8.0, 11.0)
			elif what == SELFIE:
				s.long = 5.0
			elif what == DANCE:
				s.long = randf_range(16.0, 26.0)
		SIT:
			s.seat = _seat(n.position)
			if s.seat.is_empty():
				return false
			s.at = s.seat[0]
			s.long = randf_range(12.0, 25.0)
		WINDOW:
			s.at = Vector3.INF
			var side := signf(n.position.z + 0.01)
			s.yaw = PI if side > 0.0 else 0.0
			for k in 24:
				var pane := Vector3(n.position.x + (k / 3 + 1) / 2 * (1.0 if k / 3 % 2 else -1.0), 0, side * (Town.FRONT - 0.7 - 0.35 * (k % 3)))
				if absf(pane.x) < Town.CORNER - 1.0 and game.town.is_free(pane, true) and not game.town.is_free(pane + Vector3(0, 0, side * 0.9)):
					s.at = pane
					break
			if s.at == Vector3.INF:
				return false
			s.long = randf_range(5.0, 9.0)
		PHONE:
			s.at = n.position
		FILM:
			s.long = randf_range(4.0, 7.0)
	scenes.append(s)
	for o: Npc in who:
		if not _join(s, o) and o == n:
			_end(s)
			return false
	return true


func _join(s: Dictionary, n: Npc) -> bool:
	var spot := _spot(s, s.who.size(), n)
	if spot == Vector3.INF:
		return false
	s.who.append(n)
	s.spots.append(spot)
	s.late.append(0.0)
	n.scene = s.id
	n.pause = 0.0
	n.stop()
	return true


## Where the next one stands.
func _spot(s: Dictionary, i: int, n: Npc) -> Vector3:
	match s.what:
		TALK: return s.at + Vector3(0, 0, 0.55).rotated(Vector3.UP, s.yaw + TAU * i / 3.0 if i else s.yaw)
		SQUABBLE, DANCE:
			if i == 0 or i == 1 and s.what == SQUABBLE:
				return s.at + Vector3(0, 0, 0.45 if s.what == SQUABBLE else 0.0).rotated(Vector3.UP, s.yaw + PI * i)
			for k in 8:  # a ring around them, nearest side first
				var at: Vector3 = s.at + (n.position - s.at).normalized().rotated(Vector3.UP, (k + 1) / 2 * (1 if k % 2 else -1) * TAU / 8.0) * 2.1
				if _open(at) and s.spots.all(func(o: Vector3) -> bool: return o.distance_to(at) > 0.75):
					return at
			return Vector3.INF
		SELFIE: return s.at + Vector3(0.24 if i else -0.24, 0, 0).rotated(Vector3.UP, s.yaw)
		SIT: return s.at + Vector3(0, 0, -0.75).rotated(Vector3.UP, s.seat[1])
		FILM:
			for k in 6:
				var at: Vector3 = s.at + (n.position - s.at).normalized().rotated(Vector3.UP, (k + 1) / 2 * (1 if k % 2 else -1) * 0.7) * 1.9
				if game.town.is_free(at, true) and not Town.on_road(at):
					return at
			return Vector3.INF
	return s.at


## Pavement with nobody's cart or queue on it.
func _open(at: Vector3) -> bool:
	return not Town.on_road(at) and absf(at.z) < Town.FRONT and game.town.is_free(at, true) and game.stalls.all(func(c: Stall) -> bool: return not c.in_use or game.flat(c.position, at) > 3.2)


func _room(near: Vector3, wide: float) -> Vector3:
	for k in 12:
		var at := near + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * k * 0.4
		if _open(at) and range(4).all(func(i: int) -> bool: return _open(at + Vector3(wide, 0, 0).rotated(Vector3.UP, i * PI / 2))):
			return at
	return Vector3.INF


## A free place on a bench around here: [where, which way it faces].
func _seat(near: Vector3) -> Array:
	for b in BENCHES:
		for x: float in [-0.42, 0.42]:
			var at: Vector3 = b[0] + Vector3(x, 0, -0.06).rotated(Vector3.UP, b[1])
			if game.flat(at, near) < 16.0 and scenes.all(func(s: Dictionary) -> bool: return s.what != SIT or s.at.distance_to(at) > 0.3):
				return [at, b[1]]
	return []


func _body(near: Vector3) -> Vector3:
	for n: Npc in game.npcs:
		if n.state == Npc.DEAD and game.flat(n.position, near) < EAR + 3.0 and scenes.filter(func(s: Dictionary) -> bool: return s.what == FILM and game.flat(s.at, n.position) < 1.0).size() < 3:
			return n.position
	return Vector3.INF


func tick(delta: float) -> void:
	for k in range(scenes.size() - 1, -1, -1):
		var s := scenes[k]
		for i in range(s.who.size() - 1, -1, -1):
			var n: Npc = s.who[i]
			if n.state != Npc.WANDER or n.scene != s.id:  # something came up
				_drop(s, i)
		if s.who.size() < (2 if s.what in [TALK, SQUABBLE, SELFIE] else 1) or s.age > s.long:
			_end(s)
			continue
		var there := 0
		for i in range(s.who.size() - 1, -1, -1):
			var n: Npc = s.who[i]
			if s.late[i] < 0.0:
				there += 1
				continue
			s.late[i] += delta
			n.act = Npc.IDLE
			if game.flat(n.position, s.spots[i]) < 0.3 or n.walk(game.town, s.spots[i], Rules.CUSTOMER_SPEED, delta, n.room * 0.5):
				n.stop()
				s.late[i] = -1.0
			elif s.late[i] > GIVE_UP:
				_drop(s, i)
		var needed: int = mini(2, s.who.size()) if s.what in [TALK, SQUABBLE, SELFIE] else 1
		if there >= needed and s.who.size() > 0 and s.late[0] < 0.0 and (needed < 2 or s.late[1] < 0.0):
			_play(s, delta)


func _drop(s: Dictionary, i: int) -> void:
	var n: Npc = s.who[i]
	if n.scene == s.id:
		n.scene = 0
	n.act = Npc.IDLE
	if n.state == Npc.WANDER and n.grudge <= 0.0:
		n.emote = Npc.E_NONE
		n.stop()
	s.who.remove_at(i)
	s.spots.remove_at(i)
	s.late.remove_at(i)
	if i < 2 and s.what in [SQUABBLE, DANCE, SELFIE]:  # the ones it was about
		s.age = INF


func _end(s: Dictionary) -> void:
	for i in range(s.who.size() - 1, -1, -1):
		_drop(s, i)
	scenes.erase(s)


func _does(n: Npc, act: int, emote := Npc.E_NONE) -> void:
	n.act = act
	if n.grudge <= 0.0:
		n.emote = emote


func _play(s: Dictionary, delta: float) -> void:
	var before: float = s.age
	s.age += delta
	var now := func(at: float) -> bool: return before < at and s.age >= at
	for i in s.who.size():  # those who are there
		if s.late[i] < 0.0 and s.what not in [SIT, WINDOW, PHONE, SELFIE] and not (s.what == DANCE and i == 0):
			s.who[i].face(s.at - s.who[i].position, delta)
	var first: Npc = s.who[0]
	match s.what:
		TALK:
			var turn := int(s.age / 2.6)
			var speaker: int = turn % s.who.size()
			var funny: bool = turn % 3 == 2 and fmod(s.age, 2.6) > 1.2
			for i in s.who.size():
				if s.late[i] >= 0.0:
					continue
				if s.age < 0.9:
					_does(s.who[i], Npc.WAVE)
				elif funny:
					_does(s.who[i], Npc.LAUGH, Npc.E_HAPPY)
				else:
					_does(s.who[i], Npc.TALK if i == speaker else Npc.IDLE, Npc.E_TALK if i == speaker else Npc.E_NONE)
			if turn != s.turn:
				s.turn = turn
				game.fx("chat", s.who[speaker].position)
			if turn % 3 == 2 and now.call(turn * 2.6 + 1.2):
				game.fx("laugh", s.who[(speaker + 1) % s.who.size()].position)
		SQUABBLE:
			var second: Npc = s.who[1]
			var blow: float = s.long - 4.0
			if s.age < blow:
				var turn := int(s.age / 1.3)
				_does(first, Npc.QUARREL if turn % 2 == 0 else Npc.IDLE, Npc.E_ANGRY)
				_does(second, Npc.QUARREL if turn % 2 == 1 else Npc.IDLE, Npc.E_ANGRY)
				if turn != s.turn:
					s.turn = turn
					game.fx("squabble", s.who[turn % 2].position)
			else:
				_does(first, Npc.HIT if s.age < blow + 0.5 else Npc.LAUGH if s.age > blow + 1.2 else Npc.IDLE, Npc.E_HAPPY)
				_does(second, Npc.FLOORED if s.age < s.long - 0.7 else Npc.IDLE, Npc.E_ANGRY)
				if now.call(blow):
					game.fx("knocked", second.position)
				if now.call(blow + 1.3):
					game.fx("laugh", first.position)
			for i in range(2, s.who.size()):
				if s.late[i] < 0.0:
					_does(s.who[i], Npc.FILM if i % 2 == 0 else (Npc.LAUGH if s.age > blow else Npc.CHEER), Npc.E_NONE if i % 2 == 0 else Npc.E_HAPPY)
		DANCE:
			first.rotation.y += delta * (1.4 if int(s.age / 4.0) % 2 == 0 else -1.4)
			_does(first, Npc.DANCE, Npc.E_MUSIC)
			for i in range(1, s.who.size()):
				if s.late[i] < 0.0:
					_does(s.who[i], [Npc.CHEER, Npc.DANCE, Npc.FILM][(i + int(s.age / 7.0)) % 3], Npc.E_HAPPY if i % 2 else Npc.E_NONE)
			if s.who.size() > 1 and int(before / 3.5) != int(s.age / 3.5):
				game.fx("laugh", s.who.pick_random().position)
		SIT:
			first.position = first.position.move_toward(s.at, delta * 1.5)
			first.rotation.y = lerp_angle(first.rotation.y, s.seat[1], 1.0 - exp(-delta * 9.0))
			_does(first, Npc.SIT)
		SELFIE:
			for i in s.who.size():
				s.who[i].rotation.y = lerp_angle(s.who[i].rotation.y, s.yaw, 1.0 - exp(-delta * 9.0))
				_does(s.who[i], Npc.FILM if i == 0 else Npc.WAVE, Npc.E_HAPPY)
			if now.call(2.5):
				game.fx("laugh", first.position)
		PHONE:
			first.rotation.y += delta * 0.5 * sin(s.age * 0.6)
			_does(first, Npc.PHONE)
			if int(before / 3.2) != int(s.age / 3.2):
				game.fx("chat", first.position)
		WINDOW:
			first.rotation.y = lerp_angle(first.rotation.y, s.yaw, 1.0 - exp(-delta * 9.0))
			_does(first, Npc.PEER)
		FILM: _does(first, Npc.FILM)
