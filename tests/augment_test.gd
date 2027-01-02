extends Node
## Choosing augments, and every one that is not an attack: tests/quiet/run.sh res://tests/augment_test.tscn -- <folder>
## The attacks are in abilities_test.

const SPOT := Vector3(0, 0, 10)

var out := ""
var failed := 0
var game: Node
var me: Player
var rival: Player
var cart: Stall
var theirs: Stall


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = load("res://main.tscn").instantiate()
	Online.wanted = false
	get_tree().root.add_child.call_deferred(game)
	await _wait(0.5)
	game.menu.pick(Rules.FRANK)
	game.start_solo(Rules.FRANK, 1, 1)
	game.bots.clear()
	for timer: String in ["_chaos_timer", "_truck_timer", "_inspector_timer", "_bomber_timer", "_spawn_timer", "_car_timer", "_guns_timer"]:
		game.set(timer, 9999.0)
	me = game.players[0]
	rival = game.players[1]
	cart = game.stalls[0]
	theirs = game.stalls[1]
	rival.who = Rules.LEE
	theirs.who = Rules.LEE
	_reset()
	await _wait(0.3)
	_table()
	await _choosing()
	await _cards()
	await _kitchen()
	_always_mean()
	await _money()
	await _sabotage()
	await _race()
	await _customers()
	await _carts()
	await _fights()
	await _bomb()
	await _trap()
	await _disguise()
	await _rat()
	await _calls()
	print("%d failed" % failed)
	get_tree().quit(1 if failed else 0)


func _reset() -> void:
	for n: Npc in game.npcs:
		n.state = Npc.OFF
	game._queues = [[], [], [], []]
	game.pickups.clear()
	game.mess.clear()
	game.gore.clear()
	game.hud._splats.clear()
	for p: Player in [me, rival]:
		game._forget(p)
		p.settle()
		p.state = Player.OK
		p.hp = 100.0
		p.hold_kind = ""
		p.swing_cooldown = 0.0
		p.empty_bag()
		game.stalls[p.slot].reset(p.who)
		game.stalls[p.slot].in_use = true
		game.stalls[p.slot].filth = 0
	cart.position = Vector3(-6, 0, 11)
	theirs.position = Vector3(6, 0, 11)
	cart.rotation.y = Town.facing(cart.position)
	theirs.rotation.y = Town.facing(theirs.position)
	me.place(SPOT)
	rival.place(SPOT + Vector3(0, 0, -20))
	me.rotation.y = 0.0
	me.pitch = 0.0


func _give(p: Player, ids: Array) -> void:
	for id: String in ids:
		game.grant(p.slot, Augments.find(id))


func _table() -> void:
	var ids := Augments.ALL.map(func(a: Dictionary) -> String: return a.id)
	_check("no two have the same id", ids.all(func(id: String) -> bool: return ids.count(id) == 1))
	_check("each has a picture", ids.all(func(id: String) -> bool: return ResourceLoader.exists("res://assets/textures/icon_aug_%s.webp" % id)))
	var enough := true
	for who in 4:
		for tier in 3:
			enough = enough and Augments.pool(who, tier).size() >= 9 and Augments.pool(who, tier, true).size() >= 6
	_check("enough of each tier for everybody", enough)
	_check("three with the same favourite key get one each", Augments.on_keys([Augments.find("slap"), Augments.find("bomb"), Augments.find("trap")] as Array[int]) == ([Augments.find("slap"), Augments.find("bomb"), Augments.find("trap")] as Array[int]))
	var counts := [0, 0, 0]
	for i in 3000:
		game._roll_tiers()
		counts[game.tiers[0]] += 1
	print("first choice, bronze silver gold: ", counts)
	_check("mostly bronze to begin with, sometimes gold", counts[0] > 1600 and counts[2] > 200 and counts[2] < 420 and game.tiers.size() == 3)


func _choosing() -> void:
	game.tiers.assign([Augments.SILVER, Augments.SILVER, Augments.GOLD])
	rival.xp = Rules.LEVELS[1] + 5.0
	game._learn(0, Rules.LEVELS[1] + 5.0)
	await _wait(0.5)
	_check("a new level leaves the middle of the screen alone", game.hud._banner[2] <= 0.0 and game.hud._heard == 2)
	await _shot("level_up")
	var tier := func(p: Player) -> bool: return p.offer.size() == 3 and p.offer.all(func(i: int) -> bool: return Augments.ALL[i].tier == Augments.SILVER)
	_check("level 2: three of the same tier for both", tier.call(me) and tier.call(rival))
	_check("no duplicates, nothing of somebody else's", me.offer[0] != me.offer[1] and me.offer[1] != me.offer[2] and me.offer[0] != me.offer[2] and me.offer.all(func(i: int) -> bool: return Augments.ALL[i].get("who", Rules.FRANK) == Rules.FRANK))
	var all := me.offer.duplicate()
	for i in 3:
		game.act(0, "reroll", i)
	_check("each can be swapped", me.offer.all(func(i: int) -> bool: return i not in all) and me.rerolled == 7)
	var now := me.offer.duplicate()
	game.act(0, "reroll", 0)
	game.act(0, "reroll", 9)
	game.act(0, "augment", 7)
	_check("but only once, and nonsense does nothing", me.offer == now and me.augs.is_empty())
	all += now
	me.offer[1] = Augments.find("lamp")
	game.act(0, "augment", 1)
	_check("takes one", me.augs == ([Augments.find("lamp")] as Array[int]) and me.got("lamp") and me.offer.is_empty())
	await _wait(0.1)
	_check("nothing more until the next level", me.offer.is_empty())
	game._learn(0, Rules.LEVELS[2] - Rules.LEVELS[1])
	await _wait(0.1)
	_check("the next level shows others", me.level() == 3 and me.offer.size() == 3 and me.offer.all(func(i: int) -> bool: return i not in all and i != me.augs[0]))
	me.offer[0] = Augments.find("ticket")
	game.act(0, "augment", 0)
	_check("a golden ticket is something gold", me.augs.size() == 2 and Augments.ALL[me.augs[1]].tier == Augments.GOLD)
	game._learn(0, 9999.0)
	await _wait(0.1)
	game.act(0, "augment", 0)
	await _wait(0.1)
	_check("three in all", me.level() == 4 and me.augs.size() == 3 and me.offer.is_empty())
	game._new_match()
	_check("a new match starts without", me.augs.is_empty() and me.owns.is_empty() and me.level() == 1)
	for timer: String in ["_truck_timer", "_spawn_timer", "_guns_timer", "_car_timer"]:
		game.set(timer, 9999.0)
	_reset()


func _cards() -> void:
	game.tiers.assign([Augments.BRONZE, Augments.SILVER, Augments.GOLD])
	me.xp = Rules.LEVELS[3] + 1.0
	await _wait(0.3)
	await _shot("prompt")
	for tier in 3:
		await _tap(KEY_B)
		_check("B shows the cards and frees the mouse", game.picker.visible and not game.mouse_grabbed)
		await _shot("cards_%d" % tier)
		if tier == 0:
			var from := me.position
			_key(KEY_S, true)
			await _wait(0.3)
			_key(KEY_S, false)
			_check("you can still walk", me.position.distance_to(from) > 0.5)
			var before := me.offer.duplicate()
			await _click(game.picker._swaps[1])
			_check("a click swaps one", me.offer[1] != before[1] and me.offer[0] == before[0] and game.picker._swaps[1].disabled)
			await _tap(KEY_ESCAPE)
			_check("Esc puts them away", not game.picker.visible and game.mouse_grabbed and not game.menu.visible)
			await _tap(KEY_B)
			var second: int = me.offer[1]
			var wild := Augments.ALL[second].has("wild")
			await _click(game.picker._cards[1])
			_check("a click takes one", me.augs.size() == 1 and (wild or me.augs[0] == second))
		else:
			await _tap(KEY_2)
			_check("so does a number", me.augs.size() == tier + 1)
		_check("and back to the game", not game.picker.visible and game.mouse_grabbed)
		await _wait(0.1)
	await _tap(KEY_B)
	_check("nothing to choose, nothing to see", not game.picker.visible)
	await _shot("chosen")
	game.hud.show_help = true
	await _wait(0.1)
	await _shot("help")
	game.hud.show_help = false
	me.xp = 0.0
	_reset()


func _kitchen() -> void:
	var plain := Rules.CHARS[Rules.FRANK]
	_check("a cart cooks as it says", cart.info() == plain)
	_give(me, ["green"])
	_check("a wider green window", cart.info().from < plain.from and cart.info().to > plain.to and cart.info().to < cart.info().burnt)
	_reset()
	_give(me, ["slowfood"])
	_check("slow food takes twice as long", cart.info().from == plain.from * 2.0 and cart.info().burnt == plain.burnt * 2.0)
	_reset()
	_give(me, ["oneflip", "footlong"])
	cart.supply[1] = 4
	cart.use_slot(0, 0.0)
	cart.cook[0][0] = 3.0
	_check("one side will do, and it makes two", cart.use_slot(0, 0.0) == "done" and cart.tray.size() == 2 and cart.tray[1][0] > 0.95 and cart.supply[1] == 3)
	_reset()
	_give(me, ["lamp"])
	cart.supply[1] = 4
	cart.use_slot(0, 0.0)
	for i in 100:
		cart.tick(0.2, game.town)
	_check("nothing burns under a heat lamp", is_equal_approx(cart.cook[0][0], plain.to) and cart.use_slot(0, 0.0) == "flip")
	_reset()
	_give(rival, ["broth"])
	theirs.supply[1] = 10
	for i in 6:
		theirs.cook[0][0] = -1.0
		theirs.use_slot(0, 0.0)
	_check("every other bowl is free (%d left)" % theirs.supply[1], theirs.supply[1] == 7)
	_check("any stretch will do", Rules.prep_quality(Rules.cooking(Rules.RAJ, {"elastic": true}), 0.05) == 1.0 and Rules.prep_quality(Rules.CHARS[Rules.RAJ], 0.05) < 0.2)
	_reset()
	_give(me, ["bulk"])
	me.carry = Rules.T_SCRAPS
	me.carry_count = Rules.CRATE_SERVINGS
	me.place(cart.station())
	game.act(0, "deposit")
	_check("bigger boxes (%d of %d)" % [cart.total(), cart.capacity()], cart.total() == 15 and cart.capacity() == 30)
	_reset()
	_give(me, ["kit"])
	me.kit = Rules.KIT_EVERY - 0.05
	await _wait(0.2)
	_check("fresh food arrives", game.pickups.size() == 1 and game.pickups[0].arg == Rules.T_FRESH and game.flat(game.pickups[0].at, cart.position) < 4.0)
	_reset()


## Sells one perfect plate, just as ordered, and says what it brought in.
func _sale(p: Player) -> int:
	var s: Stall = game.stalls[p.slot]
	var n: Npc = game._spawn_customer(s.queue_spot(0))
	n.pause = 99.0
	game._join_queue(n, p.slot)
	s.tray = [[1.0, Rules.T_SCRAPS, n.order, 0, -1]]
	game.appetite.fill(0.7)
	var before := s.money
	game._serve(p.slot)
	n.state = Npc.OFF
	return s.money - before


func _money() -> void:
	game._set_hotspots(4, 5)
	var usual := _sale(me)
	_give(me, ["star"])
	_check("a star pays more (%d, was %d)" % [_sale(me), usual], _sale(me) >= roundi(usual * 1.5) - 1)
	_reset()
	_give(me, ["slowfood"])
	_check("slow food pays double", absi(_sale(me) - usual * 2) <= 1)
	_reset()
	_give(rival, ["tuesday"])
	var taken: Array[int] = [_sale(rival), _sale(rival), _sale(rival), _sale(rival)]
	_check("every third one pays double %s" % [taken], taken[0] == taken[1] and absi(taken[2] - taken[0] * 2) <= 1 and taken[3] == taken[0])
	_reset()
	_give(rival, ["racket"])
	var kept := _sale(me)
	_check("a share for the racket (%d and %d)" % [kept, theirs.money], theirs.money == roundi(usual * Rules.RACKET) and kept == usual - theirs.money)
	_reset()
	theirs.money = 50
	_give(me, ["sticky"])
	rival.place(SPOT + Vector3(0, 0, -1.4))
	await _wait(0.1)
	game.act(0, "attack")
	_check("sticky fingers", theirs.money == 40 and cart.money == 0)
	_reset()
	cart.money = 50
	theirs.money = 50
	_give(me, ["till"])
	game.clock = 100.0
	var learned := rival.xp
	game._wrecked(cart, 1)
	_check("whoever hits a cart gets nothing for it", cart.money == 50 - Rules.CART_FINE and theirs.money == 50 and rival.xp == learned)
	var had := theirs.money
	game._wrecked(theirs, 0)
	_check("smash and grab costs twice as much", theirs.money == had - 2 * Rules.CART_FINE and cart.money == 50 - Rules.CART_FINE)
	_reset()


## Eats what a rival did to the food, and is no more.
func _victim(s: Stall, culprit: int, filth: int) -> Npc:
	var n: Npc = game._spawn_customer(s.queue_spot(0))
	n.pause = 99.0
	game._join_queue(n, s.slot)
	s.tray = [[1.0, Rules.T_SCRAPS, n.order, filth, -1, culprit]]
	game._serve(s.slot)
	n.state = Npc.SICK
	n.timer = 0.0
	return n


func _sabotage() -> void:
	theirs.supply[1] = 10
	rival.place(SPOT + Vector3(0, 0, -20))
	me.place(theirs.station())
	var usual: float = game._hold_seconds(0, "pee", 1)
	_give(me, ["bladder"])
	_check("a nervous bladder is twice as fast", usual > 0.0 and game._hold_seconds(0, "pee", 1) == usual / 2.0 and game._hold_seconds(0, "poo", 1) == Rules.POO_SECONDS / 2.0)
	_reset()
	theirs.supply[1] = 10
	me.place(theirs.position + Vector3(-6.5, 0, 0))
	_check("too far away", game._hold_seconds(0, "pee", 1) == 0.0)
	_give(me, ["stream", "burrito"])
	_check("not with a long range, but only for peeing", game._hold_seconds(0, "pee", 1) > 0.0 and game._hold_seconds(0, "poo", 1) == 0.0)
	me.rotation.y = -PI / 2
	theirs.money = 60
	await _wait(0.2)
	_check("the prompt says what it costs them (%s)" % game.focus.get("text", ""), game.focus.get("hold", "") == "pee" and Rules.cash(Rules.POO_FINE) in game.focus.text)
	await _shot("range_prompt")
	game.act(0, "hold", 1, 0.0, "pee")
	await _wait(1.5)
	await _shot("range")
	await _wait(Rules.PEE_SECONDS - 1.3)
	_check("and with that burrito it is as bad as poo", theirs.filth == 2 and theirs.spoiler == 0)
	var xp := me.xp
	theirs.cook[0] = [2.0, -1.0, 1.0, 1]
	theirs.use_slot(0, 1.0)
	_check("a plate remembers who it was", theirs.tray[-1][3] == 2 and theirs.tray[-1][5] == 0)
	theirs.money = 60
	var before := cart.money
	var n := _victim(theirs, 0, 2)
	var had := theirs.money
	game._tick_customer(n, 0.01)
	_check("when they explode, the cook loses money and you get none", n.state == Npc.DEAD and theirs.money == had - Rules.POO_FINE and cart.money == before and me.xp == xp)
	await _wait(0.1)
	await _shot("paid")
	_reset()
	n = _victim(cart, -1, 1)
	had = cart.money
	game._tick_customer(n, 0.01)
	_check("with nobody to blame, the cook still loses", cart.money == maxi(had - Rules.POISON_FINE, 0))
	_reset()
	_give(me, ["outbreak"])
	theirs.money = 90
	n = _victim(theirs, 0, 1)
	var crowd: Array[Npc] = []
	for i in 4:
		crowd.append(game._spawn_customer(n.position + Vector3(0.6 + i * 0.6, 0, -0.5)))
	game._tick_customer(n, 0.01)
	var ill := crowd.filter(func(o: Npc) -> bool: return o.state == Npc.SICK)
	_check("two more catch it", ill.size() == Rules.OUTBREAK and ill[0].owner_slot == 1 and ill[0].spoiler == 0)
	ill[0].timer = 0.0
	had = theirs.money
	game._tick_customer(ill[0], 0.01)
	_check("which costs them too, but goes no further", theirs.money == had - Rules.POISON_FINE and crowd.filter(func(o: Npc) -> bool: return o.state == Npc.SICK).size() == 1)
	_reset()
	theirs.money = 90
	_give(me, ["review"])
	n = game._spawn_customer(theirs.queue_spot(0))
	theirs.supply[1] = 5
	game._join_queue(n, 1)
	game.act(0, "power", 1)
	_check("one star: the queue walks off and nobody else comes", game.queue(1).is_empty() and not game._find_stall(n) and me.waits[1] > 59.0)
	game.clock += Rules.REVIEW_SECONDS + 1.0
	_check("until they forget", game._find_stall(n) and n.stall == 1)
	_reset()


func _race() -> void:
	game._tick_race()
	_check("no target while everybody is poor", game.target == -1)
	theirs.money = Rules.TARGET_FROM
	game._tick_race()
	_check("the richest has a target on them", game.target == 1)
	cart.money = theirs.money + Rules.TARGET_LEAD - 1
	game._tick_race()
	_check("it does not jump about", game.target == 1)
	game.clock += 100.0
	theirs.supply[1] = 5
	rival.place(SPOT + Vector3(1.5, 0, -4))
	rival.rotation.y = PI
	var had := cart.money
	theirs.spared = 0.0
	game._wrecked(theirs, 0)
	_check("getting at the target costs them double", theirs.money == Rules.TARGET_FROM - 2 * Rules.CART_FINE and cart.money == had)
	theirs.money = 420
	cart.money = 150
	game._tick_race()
	me.rotation.y = 0.0
	await _wait(0.3)
	_check("everybody can see who", game.target == 1 and rival._bull.is_visible_in_tree() and not me._bull.is_visible_in_tree())
	await _shot("target")
	game.hud.show_map = true
	await _wait(0.1)
	await _shot("target_map")
	game.hud.show_map = false
	theirs.money = roundi(Rules.WIN_MONEY * Rules.ALMOST)
	game.hud._banner[2] = 0.0
	await _wait(0.2)
	_check("80%: everybody is told", game.hud._banner[2] > 3.0 and rival.nick in game.hud._banner[0])
	await _shot("almost")
	game.hud._banner[2] = 0.0
	theirs.money -= 50
	await _wait(0.1)
	theirs.money += 60
	await _wait(0.1)
	_check("but not over and over", game.hud._banner[2] <= 0.0)
	theirs.money = 0
	await _wait(0.1)
	cart.money = 850
	await _wait(0.2)
	_check("you are told as well", game.target == 0 and game.hud._banner[2] > 3.0 and game.hud._banner[0] == Text.of("events.almost_you"))
	await _shot("almost_you")
	game.hud._banner[2] = 0.0
	theirs.money = 900
	await _wait(0.1)
	game.hud._banner[2] = 0.0
	theirs.money = 0
	await _wait(0.1)
	theirs.money = 810
	await _wait(0.1)
	_check("after a setback it counts again", game.hud._banner[2] > 3.0)
	game.hud._banner[2] = 0.0
	_reset()
	await _wait(0.1)
	_check("no money, no target", game.target == -1)


## However unlucky: there is something for sabotage every time, before and after swapping.
func _always_mean() -> void:
	var without := [0, 0]
	for who in 4:
		me.who = who
		for i in 150:
			game._forget(me)
			game._roll_tiers()
			for level in 3:
				game._make_offer(me)
				without[0] += int(not me.offer.any(game._is_mean))
				for k in 3:
					if i % 2:  # half of them swap everything, every time
						game._reroll(0, k)
						without[1] += int(not me.offer.any(game._is_mean))
				me.seen.assign(me.shown)
				var one: int = me.offer.pick_random()
				me.offer.clear()
				me.chosen += 1
				if not Augments.ALL[one].has("wild"):
					game.grant(0, one)
	me.who = Rules.FRANK
	print("without anything for sabotage: %d of 1800 offers, %d of 2700 swaps" % without)
	_check("nearly always something for sabotage", without[0] < 36 and without[1] < 190)  # those who swap everything run out sometimes
	_reset()


func _customers() -> void:
	cart.supply[1] = 5
	var n: Npc = game._spawn_customer(cart.position + Vector3(-22, 0, -1))
	_check("too far to notice", not game._find_stall(n))
	_give(me, ["megaphone"])
	_check("unless you have a megaphone", game._find_stall(n) and n.stall == 0)
	_reset()
	_give(rival, ["moreish"])
	var back := 0
	for i in 40:
		n = game._spawn_customer(theirs.queue_spot(1))
		n.state = Npc.EAT
		n.owner_slot = 1
		n.timer = 0.0
		game._tick_customer(n, 0.01)
		back += int(n.state == Npc.QUEUE and n.stall == 1)
		game._leave_queue(n)
		n.state = Npc.OFF
	_check("about half come back for more (%d of 40)" % back, back > 9 and back < 31)
	_reset()
	_give(rival, ["mariachi"])
	for i in 6:
		n = game._spawn_customer(cart.queue_spot(0) + Vector3(i * 0.5, 0, -1))
		if i < 4:
			game._join_queue(n, 0)
	rival.place(theirs.station())
	game.act(1, "power", 2)
	_check("the band takes the queue along (%d and %d)" % [game.queue(0).size(), game.queue(1).size()], game.queue(1).size() == Rules.QUEUE_MAX and game.queue(0).size() < 4 and rival.waits[2] > 50.0)
	_reset()


func _carts() -> void:
	me.place(theirs.station())
	await _wait(0.1)
	game.act(0, "cart")
	_check("other people's carts stay put", not theirs.carried)
	_give(me, ["thief"])
	theirs.money = 30
	await _wait(0.1)
	await _shot("steal_prompt")
	game.act(0, "cart")
	_check("stealing it costs them", theirs.money == 30 - Rules.CART_FINE and cart.money == 0)
	_check("unless you are the repo man", theirs.pusher == 0 and not cart.carried and game.pushed_by(0) == theirs)
	me.rotation.y = -PI / 2
	await _wait(0.2)
	_check("it goes where you go", me.pushing and not rival.pushing and game.flat(theirs.position, me.position) < 2.0)
	await _shot("stealing")
	theirs.unpack(theirs.pack())
	_check("others are told who has it", theirs.pusher == 0)
	game.hurt(me, 5.0, 1)
	_check("a hit makes you let go", not theirs.carried)
	await _wait(0.1)
	game.act(0, "cart")
	me.place(Vector3(14, 0, 10.5))
	await _wait(0.2)
	game.act(0, "cart")
	_check("parked somewhere else", not theirs.carried and theirs.position.x > 10.0)
	_reset()
	await _wait(0.1)
	me.place(cart.station())
	game.act(0, "cart")
	var usual := await _push_for(0.8)
	_give(me, ["wheels"])
	var quick := await _push_for(0.8)
	_check("greased wheels (%.1f m, was %.1f)" % [quick, usual], quick > usual * 1.3)
	game.act(0, "cart")
	_reset()
	rival.place(cart.station())
	var slow: float = game._hold_seconds(1, "pee", 0)
	_give(me, ["lid"])
	_check("a childproof lid", game._hold_seconds(1, "pee", 0) == slow * 2.0)
	_reset()
	var bin: int = range(game.bins.size()).filter(func(i: int) -> bool: return game.bins[i] > 0)[0]
	me.place(game.town.nearest_free(Town.BINS[bin].at))
	slow = game._hold_seconds(0, "bin", bin)
	_give(me, ["digger"])
	_check("raccoon hands", slow > 0.0 and game._hold_seconds(0, "bin", bin) == slow / 2.0)
	_reset()


func _push_for(seconds: float) -> float:
	me.place(Vector3(-20, 0, 10))
	me.rotation.y = -PI / 2
	await _wait(0.1)
	var from := me.position
	_key(KEY_W, true)
	await _wait(seconds)
	_key(KEY_W, false)
	var far: float = game.flat(from, me.position)
	await _wait(0.3)
	return far


func _fights() -> void:
	_give(me, ["lamp", "roach", "ammo"])
	game.hurt(me, 500.0, 1)
	_check("a cockroach gets up again", me.state == Player.OK and me.hp == Rules.ROACH_HP)
	game.hurt(me, 500.0, 1)
	_check("but not twice", me.state == Player.DEAD)
	me.respawn(SPOT)
	_check("death takes no augments away", me.augs.size() == 3)
	game.pickups.append({"kind": "weapon", "arg": Rules.W_PISTOL, "at": me.position, "owner": -1, "count": 8})
	game.act(0, "pick", 0)
	_check("double ammo", me.ammo == 16)
	me.ammo = 5
	game.act(0, "drop")
	me.held = 0
	game.act(0, "pick", 0)
	_check("dropping it does not fill it up", me.ammo == 5)
	_reset()
	_give(me, ["shot"])
	rival.place(SPOT + Vector3(0, 0, -7))
	rival.hold_kind = "bin"
	await _wait(0.1)
	game.act(0, "power", 0)
	await _wait(0.1)
	await _shot("shot")
	await _wait(0.5)
	_check("a hot dog in the face (%d hp)" % rival.hp, is_equal_approx(rival.hp, 92.0) and rival.hold_kind == "" and game._shells.is_empty() and me.waits[0] > 4.0)
	_reset()


func _bomb() -> void:
	_give(me, ["bomb"])
	me.pitch = -0.6
	await _use(KEY_NONE, 0.05)
	await _wait(0.4)
	_check("the key takes the bomb in hand", me.gadget == Player.BOMB and not me.armed and game.pickups.is_empty())
	var there: Vector3 = game.bomb_spot(me)
	_check("a see-through one shows where it goes", game._ghost.visible and game.flat(game._ghost.position, there) < 0.1 and there.z < SPOT.z - 1.5 and game._ghost.position.y > 0.15)
	await _shot("bomb_hand")
	await _use(KEY_NONE, 0.05)
	await _wait(0.1)
	_check("a tap puts it away", me.gadget == Player.NOTHING and not game._ghost.visible and me.waits[0] <= 0.0 and me.state == Player.OK)
	await _use(KEY_NONE, 0.05)
	me.rotation.y = 0.5
	await _wait(0.1)
	there = game.bomb_spot(me)
	game.primary(true)
	game.primary(false)
	await _wait(0.3)
	_check("a click places it right there", me.armed and me.gadget == Player.NOTHING and game.pickups.size() == 1 and game.pickups[0].kind == "bomb" and game.flat(game.pickups[0].at, there) < 0.05 and me.waits[0] <= 0.0)
	await _shot("bomb")
	await _use(KEY_NONE, 0.05)
	await _wait(0.3)
	_check("the key takes out the remote, and nothing blows up yet", me.gadget == Player.REMOTE and me.armed and game.pickups.size() == 1)
	await _shot("bomb_remote")
	me.unpack(me.pack())
	_check("others are told what is in hand", me.gadget == Player.REMOTE and me.armed)
	rival.place(game.pickups[0].at)
	me.place(SPOT + Vector3(0, 0, 12))
	await _wait(0.1)
	game.primary(true)
	_check("the button sets it off (%d hp)" % rival.hp, rival.hp <= 5.0 and me.hp > 99.0 and not me.armed and me.gadget == Player.NOTHING and game.pickups.is_empty() and me.waits[0] > 39.0)
	await _wait(0.2)
	game.act(0, "power", 0)
	_check("then it takes a while", me.gadget == Player.NOTHING and not me.armed)
	_reset()
	_give(me, ["bomb"])
	me.pitch = 0.2
	await _use(KEY_NONE, 0.05)
	await _wait(0.05)
	await _tap(KEY_R)
	_check("R throws it", me.armed and me.gadget == Player.NOTHING and game.pickups.size() == 1 and game.pickups[0].at.y > 0.5)
	await _shot("bomb_air")
	await _wait(2.5)
	_check("it lands further off (%.1f m)" % game.flat(game.pickups[0].at, me.position), game.pickups[0].at.y == 0.0 and not game.pickups[0].has("v") and game.flat(game.pickups[0].at, me.position) > 6.0)
	_reset()
	_give(me, ["bomb"])
	theirs.position = SPOT + Vector3(0, 0, -4)
	me.pitch = 0.1
	await _wait(0.1)
	await _use(KEY_NONE, 0.05)
	await _tap(KEY_R)
	await _wait(3.5)
	_check("it does not stay on top of a cart", game.pickups[0].at.y == 0.0 and not game.pickups[0].has("v"))
	_reset()
	_give(me, ["bomb"])
	await _use(KEY_NONE, 0.05)
	await _tap(KEY_2)
	_check("so does another pocket: it goes away", me.gadget == Player.NOTHING and not me.armed)
	await _use(KEY_NONE, 0.05)
	await _use(KEY_NONE, Rules.BOMB_HOLD + 0.2)
	_check("holding on is a bad idea", me.state == Player.DEAD and me.waits[0] > 39.0 and me.gadget == Player.NOTHING)
	me.respawn(SPOT)
	_reset()


func _trap() -> void:
	_give(me, ["trap"])
	game.act(0, "power", 0)
	_check("only next to trash", me.trap < 0 and me.waits[0] <= 0.0)
	var bin: int = range(game.bins.size()).filter(func(i: int) -> bool: return game.bins[i] > 0)[0]
	var there: Vector3 = game.town.nearest_free(Town.BINS[bin].at)
	me.place(there)
	game.act(0, "power", 0)
	_check("a present in the trash", me.trap == bin and me.waits[0] > 29.0)
	me.hold_kind = "bin"
	me.hold_index = bin
	game.bins[bin] = 3
	game._hold_done(0)
	_check("not for whoever put it there", me.carry > 0 and me.hp > 99.0 and me.trap == bin)
	me.place(SPOT + Vector3(20, 0, 0))
	rival.place(there)
	rival.hold_kind = "bin"
	rival.hold_index = bin
	game._hold_done(1)
	_check("surprise (%d hp)" % rival.hp, rival.hp < 60.0 and rival.carry == 0 and me.trap < 0 and game.bins[bin] == 1)
	# Any of them will do, whatever is left in it.
	var refused := []
	rival.place(SPOT + Vector3(20, 0, 0))
	for left in 4:
		for i in Town.BINS.size():
			game.bins[i] = mini(left, Town.FULL[Town.BINS[i].kind])
		await _wait(0.1)
		for i in Town.BINS.size():
			game._traps.clear()
			me.trap = -1
			me.waits.fill(0.0)
			me.place(game.town.nearest_free(Town.BINS[i].at + Vector3(0, 0, -1.2 * signf(Town.BINS[i].at.z))))
			game.act(0, "power", 0)
			if me.trap != i:
				refused.append([i, Town.BINS[i].kind, left])
	_check("every bin takes one, full or not %s" % [refused], refused.is_empty())
	game.bins.fill(0)
	game._traps.clear()
	me.waits.fill(0.0)
	me.place(there)
	game.act(0, "power", 0)
	me.waits.fill(0.0)
	game.act(0, "power", 0)
	_check("a second one in the same place costs nothing", me.trap == bin and me.waits[0] <= 0.0)
	for p: Player in [me, rival]:  # nothing turns up with somebody watching
		p.place(Vector3(-30.0 * signf(there.x), 0, 9))
	await _wait(0.1)
	game._emptied = -1
	game._fill_a_bin()
	_check("an empty one with a bomb in it is the next to fill up", game.bins[bin] > 0 and game._traps.get(bin, -1) == 0)
	rival.respawn(there)
	rival.hold_kind = "bin"
	rival.hold_index = bin
	game._hold_done(1)
	_check("and goes off too", rival.hp < 60.0 and me.trap < 0)
	rival.respawn(SPOT)
	_reset()


func _disguise() -> void:
	_give(rival, ["disguise"])
	rival.place(SPOT + Vector3(0.6, 0, -3))
	rival.rotation.y = PI
	await _wait(0.2)
	await _shot("disguise_before")
	game.act(1, "power", 1)
	await _wait(0.9)
	_check("looks like a customer", rival.guise > 0 and rival._worn == rival.guise and not rival._tag.visible)
	await _shot("disguise")
	rival.place(cart.station())
	me.place(cart.position + Vector3(3.2, 0, 0.4))
	me.rotation.y = PI / 2
	me.pitch = -0.1
	game.act(1, "hold", 0, 0.0, "pee")
	await _wait(0.9)
	await _shot("disguise_pee")
	_check("and it comes from the right place", rival._person.hips().distance_to(rival.position) < 1.4)
	_check("ruining food does not give it away", rival.hold_kind == "pee" and rival.guise > 0)
	game.act(1, "release")
	game.act(1, "attack")
	await _wait(0.1)
	_check("a punch does", rival.guise == 0 and rival._worn == 0 and rival.waits[1] > 14.0)
	rival.waits.fill(0.0)
	game.act(1, "power", 1)
	game.hurt(rival, 5.0, 0)
	_check("so does being hit", rival.guise == 0)
	rival.waits.fill(0.0)
	game.act(1, "power", 1)
	await _wait(0.1)
	game.hurt(rival, 500.0, 0)
	await _wait(0.2)
	_check("and the dead are themselves", rival.corpse != null and rival._worn == 0)
	rival.respawn(SPOT)
	_reset()


func _rat() -> void:
	_give(rival, ["rat"])
	rival.place(SPOT + Vector3(-0.35, 0, -1.5))
	rival.rotation.y = PI - 0.9
	me.pitch = -0.75
	await _wait(0.1)
	game.act(1, "power", 1)
	await _wait(0.8)
	_check("a rat", rival.rat and rival._tail.visible and not rival._person.visible and rival.eye().y < 0.5)
	await _shot("rat")
	_check("rats do not do that sort of thing", game._hold_seconds(1, "pee", 0) == 0.0)
	var n: Npc = game._spawn_customer(rival.position + Vector3(0, 0, 1.2))
	n.pause = 99.0
	rival.rotation.y = PI
	game.act(1, "attack")
	_check("bitten customers run", n.state == Npc.FLEE and n.hp > 20.0)
	n.state = Npc.OFF
	game.hurt(rival, 90.0, 0)
	_check("a hit only turns them back", rival.state == Player.OK and not rival.rat and rival.hp >= Rules.HP and rival.waits[1] > 11.0)
	game.hurt(rival, 10.0, 0)
	_check("the next one hurts as usual", rival.hp < Rules.HP)
	# At somebody's cart.
	rival.waits.fill(0.0)
	game.act(1, "power", 1)
	cart.supply.assign([0, 6, 2, 0])
	cart.filth = 0
	rival.place(cart.position - cart.basis.z * 1.3)
	rival.swing_cooldown = 0.0
	var way := cart.position - rival.position
	rival.rotation.y = atan2(-way.x, -way.z)
	me.place(SPOT + Vector3(8, 0, 0))
	game.act(1, "attack")
	_check("bites the stock out of a cart, the best first %s" % [cart.supply], cart.total() == 8 - Rules.GNAW and cart.supply[Rules.T_FRESH] == 0)
	game.act(1, "hold", 0, 0.0, "nest")
	await _wait(0.4)
	_check("climbing in is no business of a person's", rival.hold_kind == "nest" and game._hold_seconds(1, "poo", 0) == 0.0 and not rival._person.visible)
	await _wait(Rules.NEST_SECONDS)
	_check("and ruins the food", cart.filth == 1 and cart.spoiler == 1 and rival.rat)
	_reset()
	_give(me, ["rat"])
	game.act(0, "power", 1)
	theirs.supply.assign([0, 8, 0, 0])
	theirs.money = 60
	me.place(theirs.position - theirs.basis.z * 1.5)
	way = theirs.position - me.position
	me.rotation.y = atan2(-way.x, -way.z)
	me.pitch = 0.3
	await _wait(0.3)
	_check("a rat is told what it can do (%s)" % game.focus.get("text", ""), game.focus.get("hold", "") == "nest")
	await _shot("rat_cart")
	rival.respawn(SPOT)
	_reset()
	_give(me, ["rat", "bomb"])
	await _use(KEY_C, 0.05)
	await _wait(0.3)
	_check("the world is bigger down here (%.2f m)" % me.camera.position.y, me.rat and me.camera.position.y < 0.45)
	await _shot("rat_eyes")
	await _use(KEY_NONE, 0.05)
	game.act(0, "bomb_place", 0, 1.0, "nonsense")
	_check("rats can plant bombs", me.armed and game.flat(game.pickups[0].at, me.position) <= Rules.BOMB_REACH + 0.1)
	await _use(KEY_C, 0.05)
	await _wait(0.2)
	_check("and back", not me.rat and me.waits[1] > 11.0 and me.camera.position.y > 1.4)
	_reset()
	var from := rival.position
	rival.unpack(me.pack())
	_check("a snapshot has room for it", me.pack().size() == rival.pack().size() and rival.augs == me.augs and from != Vector3.INF)
	_reset()


func _calls() -> void:
	_give(me, ["snitch"])
	theirs.money = 100
	theirs.supply[1] = 5
	game.act(0, "power", 2)
	var n: Npc = game._find_npc(Npc.INSPECTOR)
	_check("the inspector knows where to go", n != null and n.stall == 1 and me.waits[2] > 89.0)
	n.position = theirs.position + theirs.basis.x * 1.7
	n.pause = 0.1
	await _wait(0.4)
	_check("shut", theirs.ban > 10.0)
	_reset()


## Holds one of the keys for so long. The first is the right mouse button.
func _use(code: Key, seconds: float) -> void:
	if code == KEY_NONE:
		game._power_key(0, true)
	else:
		_key(code, true)
	await _wait(seconds)
	if code == KEY_NONE:
		game._power_key(0, false)
	else:
		_key(code, false)


func _click(what: Control) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = get_viewport().get_final_transform() * what.get_global_rect().get_center()
		e.global_position = e.position
		Input.parse_input_event(e)
		await _wait(0.08)
	await _wait(0.1)


func _tap(code: Key) -> void:
	_key(code, true)
	await _wait(0.05)
	_key(code, false)
	await _wait(0.1)


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _check(what: String, ok: bool) -> void:
	failed += int(not ok)
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/g_%s.png" % [out, name])
