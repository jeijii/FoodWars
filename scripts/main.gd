extends Node3D
## Networking, rules and world simulation.
## The host simulates everything and sends snapshots; clients send where they stand and what they try to do.

const SNAPSHOT_EVERY := 0.05
const TRUCK_SPEED := 5.0

var town: Town
var sfx: Sfx
var mess: Mess
var hud: Hud
var menu: Menu
var online: Online
var lobby: Lobby
var names: Array[String] = ["", "", "", ""]  # Steam names of the humans
var players: Array[Player] = []
var stalls: Array[Stall] = []
var npcs: Array[Npc] = []
var bots := {}  # slot -> Bot, host only
var peers := {}  # peer id -> slot, host only
var my_slot := -1
var playing := false
var winner := -1
var clock := 0.0
var hotspots: Array[Vector3] = []
var hotspot_ids: Array[int] = [0, 1]
var pickups: Array[Dictionary] = []  # {kind, arg, at, owner, count}
var bin_cooldowns: Array[float] = []
var truck := {"on": false, "at": Vector3.ZERO, "yaw": 0.0, "hp": 0.0, "step": 0, "leaving": 0.0, "dropped": 0}

# Local controls.
var prep_slot := -1
var prep_time := 0.0
var focus := {}  # what E would do right now
var station := {}  # what the left button would do right now

var _queues: Array = [[], [], [], []]
var _clouds: Array[Dictionary] = []
var _shells: Array[Dictionary] = []
var _later: Array[Dictionary] = []  # {t, call}
var _bot_level := 1
var _snapshot_timer := 0.0
var _hotspot_timer := 0.0
var _spawn_timer := 0.0
var _pickup_timer := 2.0
var _truck_timer := 35.0
var _inspector_timer := 70.0
var _bomber_timer := 100.0
var _last_hour := Rules.START_HOUR
var _pickup_nodes: Array[Node3D] = []
var _pickup_key := ""
var _truck_node: MeshInstance3D
var _engine: AudioStreamPlayer3D
var _post: ShaderMaterial
var _crowd: AudioStreamPlayer
var _night: AudioStreamPlayer
var _music: AudioStreamPlayer
var _ready_beeps: Array[int] = [0, 0, 0]
var _wash := 0.0
var _skip_lobby := false
var _leaving := false
var _drawn_clock := 0.0


func _ready() -> void:
	town = Town.new()
	add_child(town)
	sfx = Sfx.new()
	add_child(sfx)
	mess = Mess.new()
	mess.sfx = sfx
	add_child(mess)
	for i in Rules.MAX_PLAYERS:
		var player := Player.new()
		add_child(player)
		player.setup(i)
		players.append(player)
		var stall := Stall.new()
		add_child(stall)
		stall.setup(i, sfx)
		stalls.append(stall)
	for i in Rules.NPC_POOL:
		var npc := Npc.new()
		add_child(npc)
		npc.setup(i)
		npcs.append(npc)
	_truck_node = Geo.put(self, Props.mesh("truck"))
	_truck_node.visible = false
	_engine = sfx.loop(_truck_node, "engine_loop", 0.0)
	for i in Town.BINS.size():
		bin_cooldowns.append(0.0)
	_set_hotspots(0, 1)
	var post_layer := CanvasLayer.new()
	post_layer.layer = 0
	add_child(post_layer)
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post = ShaderMaterial.new()
	_post.shader = Art.shader(Art.POST)
	rect.material = _post
	post_layer.add_child(rect)
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	online = Online.new()
	add_child(online)
	lobby = Lobby.new()
	lobby.name = "Lobby"  # the same path on every computer, for the calls between them
	lobby.game = self
	add_child(lobby)
	online.hosted.connect(_on_steam_hosted)
	online.joining.connect(func(peer: MultiplayerPeer) -> void:
		multiplayer.multiplayer_peer = peer
		menu.say("Connecting..."))
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	menu = Menu.new()
	menu.game = self
	layer.add_child(menu)
	for i in 16:
		Person._parts(Person.customer(i))
	for look: Dictionary in Person.CHARS + [Person.INSPECTOR, Person.BOMBER, Person.ZOMBIE]:
		Person._parts(look)
	for name: String in ["crate:1", "crate:2", "crate:3", "crate:4", "giblet:0", "giblet:1", "giblet:2", "giblet:3", "giblet:4", "giblet:5", "shell", "plane", "pistol", "rocket", "mine", "fast", "storage", "price"]:
		Props.mesh(name)
	# Load everything now rather than hitching the first time it is needed.
	for file in ResourceLoader.list_directory("res://assets/sounds"):
		if file.ends_with(".wav"):
			sfx.stream(file.get_basename())
	for file in ResourceLoader.list_directory("res://assets/textures"):
		if file.ends_with(".webp"):
			Art.tex(file.get_basename())
	# The first puff of smoke and the first floating word are slow too, so do them under the title screen's floor.
	var cellar := Vector3(-8, -1.5, -7)
	sfx.burst(cellar, Color.WHITE)
	sfx.burst(cellar, Color.WHITE, 4, 1.0, 0.1, 0.5, 0.0, "grain")
	sfx.gas(cellar, 2.0)
	sfx.text(cellar, "PERFECT good meh awful +-$0123456789", Color(1, 1, 1, 0.01))
	_crowd = _ambient("crowd_loop")
	_night = _ambient("night_loop")
	_music = _ambient("music_loop")
	_music.volume_db = -14.0
	get_viewport().size_changed.connect(_resize)
	_resize()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func() -> void:
		if _skip_lobby:
			_hello.rpc_id(1, menu.character, online.my_name())
		else:
			lobby.enter(online.my_name(), menu.character))
	multiplayer.connection_failed.connect(back_to_menu.bind("Could not connect."))
	multiplayer.server_disconnected.connect(back_to_menu.bind("The host left."))


func _ambient(name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = sfx.stream(name)
	p.volume_db = -80.0
	add_child(p)
	p.play()
	return p


## Sharp up to 1440 lines; larger windows stretch the 3D picture a little to stay quick.
func _resize() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = clampf(1440.0 / maxf(get_window().size.y, 1.0), 0.4, 1.0)


# --- Joining and leaving -------------------------------------------------

func start_solo(character: int, bot_count: int, level: int) -> void:
	online.leave()  # Steam may still be answering an earlier click
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_begin(character, bot_count, level)


## A waiting room of one, to choose a character and read up.
func open_solo() -> void:
	online.leave()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	lobby.open_room(menu.character, "")


## Opens a Steam lobby; the waiting room appears once Steam answers.
func host_steam() -> void:
	menu.say("Opening a Steam lobby...")
	online.host()


func _on_steam_hosted(peer: MultiplayerPeer) -> void:
	multiplayer.multiplayer_peer = peer
	lobby.open_room(menu.character, tidy(online.my_name()))


func tidy(text: String) -> String:
	return text.strip_edges().strip_escapes().left(16)


func title(slot: int) -> String:
	return names[slot].to_upper() if names[slot] else Rules.CHARS[players[slot].who].name


## Plain connection by address. Only the network test uses this: one computer cannot be two Steam accounts.
func host(character := 0, bot_count := 0, level := 1) -> bool:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(Rules.PORT, Rules.MAX_PLAYERS - 1) != OK:
		menu.say("Could not host. Is a game already running on this computer?")
		return false
	multiplayer.multiplayer_peer = peer
	_begin(character, bot_count, level)
	return true


func join(address: String) -> void:
	var peer := ENetMultiplayerPeer.new()
	if address.is_empty() or peer.create_client(address, Rules.PORT) != OK:
		menu.say("Enter the host's IP address.")
		return
	multiplayer.multiplayer_peer = peer
	_skip_lobby = true
	menu.say("Connecting...")


## The same two by way of the waiting room, for the lobby test.
func host_lobby() -> void:
	var peer := ENetMultiplayerPeer.new()
	peer.create_server(Rules.PORT, Rules.MAX_PLAYERS - 1)
	multiplayer.multiplayer_peer = peer
	lobby.open_room(menu.character, "HOST")


func join_lobby(address: String) -> void:
	join(address)
	_skip_lobby = false


## The host has pressed start. Everyone gets the seat they had in the waiting room.
func begin_match(seats: Array, bot_count: int, level: int) -> void:
	_bot_level = level
	peers.clear()
	bots.clear()
	names.assign(["", "", "", ""])
	for slot in seats.size():
		if seats[slot][0] != 0:
			peers[seats[slot][0]] = slot
			names[slot] = seats[slot][2]
			_seat(slot, seats[slot][1], false)
	for slot in seats.size():
		if seats[slot][0] == 0 and bot_count > 0:
			bot_count -= 1
			_add_bot(slot)
	_new_match()
	for id: int in peers:
		if id != 1:
			_set_names.rpc_id(id, names)
			_enter.rpc_id(id, peers[id], players[peers[id]].position)
	_enter(0, players[0].position)


## The humans in a running match, laid out like lobby seats.
func human_seats() -> Array:
	var out: Array = []
	for slot in Rules.MAX_PLAYERS:
		var id: Variant = peers.find_key(slot)
		out.append([0, 0, "", false] if id == null else [id, players[slot].who, names[slot], true])
	return out


## Clears the town without hanging up.
func leave_match() -> void:
	playing = false
	winner = -1
	bots.clear()
	prep_slot = -1
	for i in Rules.MAX_PLAYERS:
		players[i].is_local = false
		players[i].set_active(false)
		stalls[i].in_use = false
	for npc in npcs:
		npc.state = Npc.OFF
	pickups.clear()
	truck.on = false
	mess.clear()
	hud.end()
	menu.reopen()


func _back_to_lobby() -> void:
	var seats := human_seats()
	for s: Array in seats:
		s[3] = s[0] == 1
	leave_match()
	peers.clear()
	lobby.reopen(seats)


func _begin(character: int, bot_count: int, level: int) -> void:
	_bot_level = level
	peers[1] = 0
	_seat(0, character, false)
	for i in mini(bot_count, Rules.MAX_PLAYERS - 1):
		_add_bot(i + 1)
	_new_match()
	_enter(0, players[0].position)


func _add_bot(slot: int) -> void:
	var taken: Array = players.filter(func(p: Player) -> bool: return p.active).map(func(p: Player) -> int: return p.who)
	var free := range(4).filter(func(c: int) -> bool: return c not in taken)
	_seat(slot, free.pick_random() if free else randi() % 4, true)


func _seat(slot: int, character: int, bot: bool) -> void:
	var p := players[slot]
	p.who = clampi(character, 0, 3)
	p.is_bot = bot
	p.deaths = 0
	p.set_active(true)
	stalls[slot].reset(p.who)
	stalls[slot].in_use = true
	stalls[slot].position = town.nearest_free(Town.STARTS[slot])
	stalls[slot].rotation.y = atan2(Town.STARTS[slot].x, Town.STARTS[slot].z)
	p.respawn(stalls[slot].station())
	p.rotation.y = stalls[slot].rotation.y
	if bot:
		bots[slot] = Bot.new(self, slot, _bot_level)
	else:
		bots.erase(slot)


func _new_match() -> void:
	winner = -1
	clock = 0.0
	_last_hour = Rules.START_HOUR
	pickups.clear()
	_clouds.clear()
	_shells.clear()
	_later.clear()
	truck.on = false
	_truck_timer = 35.0
	_inspector_timer = 70.0
	_bomber_timer = 100.0
	_queues = [[], [], [], []]
	bin_cooldowns.fill(0.0)
	for npc in npcs:
		npc.state = Npc.OFF
	for i in Rules.CUSTOMERS_DAY * 2 / 3:
		_spawn_customer(town.nearest_free(hotspots[i % 2] + Vector3(randf_range(-11, 11), 0, randf_range(-11, 11))))
	for i in 5:
		_spawn_pickup()


func back_to_menu(message: String) -> void:
	if _leaving:  # closing the connection reports a lost host as well
		return
	_leaving = true
	online.leave()
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	Menu.message = message
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().reload_current_scene.call_deferred()


func leave() -> void:
	back_to_menu("")


func _on_peer_connected(_id: int) -> void:
	pass  # They say hello with their character first.


@rpc("any_peer", "reliable")
func _hello(character: int, called: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not playing or peers.has(id):
		return
	var taken: Array = peers.values().map(func(slot: int) -> int: return players[slot].who)
	character = clampi(character, 0, 3)
	for other in 4:
		if character in taken:
			character = (character + 1) % 4
	# Take over the bot playing that character, else an empty seat, else any bot.
	var best := -1
	var best_score := -1
	for slot in Rules.MAX_PLAYERS:
		if slot in peers.values():
			continue
		var p := players[slot]
		var score := 2 if p.active and p.who == character else (1 if not p.active else 0)
		if score > best_score:
			best_score = score
			best = slot
	if best < 0:
		return
	peers[id] = best
	_queues[best].clear()
	for npc in npcs:
		if npc.stall == best:
			npc.stall = -1
			npc.state = Npc.WANDER
	_seat(best, character, false)
	names[best] = tidy(called)
	_set_names.rpc(names)
	_enter.rpc_id(id, best, players[best].position)
	_note.rpc("%s has joined" % title(best), best)


func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server() and playing and peers.has(id):
		var slot: int = peers[id]
		peers.erase(id)
		_note.rpc("%s left, a bot is taking over" % title(slot), slot)
		names[slot] = ""
		_set_names.rpc(names)
		players[slot].is_bot = true
		bots[slot] = Bot.new(self, slot, _bot_level)


@rpc("authority", "reliable")
func _set_names(list: Array[String]) -> void:
	names = list


@rpc("authority", "reliable")
func _enter(slot: int, at: Vector3) -> void:
	my_slot = slot
	playing = true
	lobby.open = false
	players[slot].set_active(true)
	players[slot].place(at)
	players[slot].rotation.y = atan2(Town.STARTS[slot].x, Town.STARTS[slot].z)
	players[slot].pitch = -0.3
	players[slot].make_local()
	menu.close()
	hud.begin()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- Input ---------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not playing:
		return
	if event is InputEventMouseButton:
		if event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			if not menu.visible:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			primary(event.pressed)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			send("ability" if event.pressed else "ability_up")
	if not event is InputEventKey or event.echo:
		return
	if not event.pressed:
		if event.physical_keycode in [KEY_E, KEY_F, KEY_X]:
			send("release")
		return
	match event.physical_keycode:
		KEY_ESCAPE: menu.pause()
		KEY_E: use()
		KEY_F:
			if focus.has("alt"):
				send("hold", focus.index, 0.0, "poo")
		KEY_X: send("hold", 0, 0.0, "dump")
		KEY_G: send("cart")
		KEY_Q: send("drop")
		KEY_R: send("restart")
		KEY_L: send("lobby")
		KEY_H: hud.show_help = not hud.show_help
		KEY_M: _music.stream_paused = not _music.stream_paused
		KEY_SPACE:
			if players[my_slot].state == Player.TIED:
				send("struggle")


func primary(down: bool) -> void:
	var me := players[my_slot]
	if not down:
		if prep_slot >= 0:
			send("slot", prep_slot, prep_amount())
			prep_slot = -1
		return
	if not me.can_act():
		return
	if station.is_empty():
		send("attack")
		return
	me.view.poke()
	var stall := stalls[my_slot]
	var info := Rules.CHARS[stall.who]
	if station.act == "slot" and info.prep and stall.cook[station.index][0] < 0.0 and stall.total() > 0 and (stall.who != Rules.FIZZ or stall.tray.size() < Rules.TRAY_MAX):
		prep_slot = station.index
		prep_time = 0.0
	else:
		send(station.act, station.index, 1.0)


func prep_amount() -> float:
	return prep_time * (1.0 + Rules.FAST_BONUS * stalls[my_slot].ups[0]) / Rules.CHARS[stalls[my_slot].who].prep_seconds


func use() -> void:
	if focus.is_empty():
		return
	if focus.has("hold"):
		send("hold", focus.index, 0.0, focus.hold)
	else:
		send(focus.act, focus.index)


func send(action: String, index := 0, value := 1.0, kind := "") -> void:
	if multiplayer.is_server():
		act(my_slot, action, index, value, kind)
	else:
		_request.rpc_id(1, action, index, value, kind)


@rpc("any_peer", "reliable")
func _request(action: String, index: int, value: float, kind: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and peers.has(id):
		act(peers[id], action, index, value, kind)


# --- Actions, host only --------------------------------------------------

func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Checks that a player may do something, then does it. Bots come through here as well.
func act(slot: int, action: String, index := 0, value := 1.0, kind := "") -> void:
	var p := players[slot]
	var stall := stalls[slot]
	if action == "restart":
		if slot == peers.get(1, -1) and winner >= 0:
			_restart()
		return
	if action == "lobby":
		if slot == peers.get(1, -1) and winner >= 0:
			_back_to_lobby()
		return
	if winner >= 0 or not p.active:
		return
	if action == "struggle" and p.state == Player.TIED:
		p.state_time -= 0.32
		return
	if action == "ability_up":
		_ability_up(slot)
		return
	if action == "release":
		p.hold_kind = ""
		return
	if p.state != Player.OK:
		return
	var near := flat(p.position, stall.position) <= Rules.REACH
	match action:
		"slot":
			if near and p.carry == 0:
				_use_slot(slot, index, value)
		"top":
			if near and stall.toggle_top(clampi(index, 0, 1)):
				fx("squirt", stall.position + Vector3.UP)
		"serve":
			if near:
				_serve(slot)
		"deposit":
			if near and p.carry > 0 and not stall.carried:
				if stall.total() >= stall.capacity():
					note(slot, "The cart is full")
					return
				stall.supply[p.carry] += mini(p.carry_count + Rules.STORAGE_BONUS * stall.ups[1], stall.capacity() - stall.total())
				p.carry = 0
				fx("place", stall.position + Vector3.UP)
		"cart":
			_cart(slot, near)
		"hold":
			if _hold_seconds(slot, kind, index) > 0.0 and p.hold_kind != kind:
				p.hold_kind = kind
				p.hold_index = index
				p.hold_time = 0.0
				p.hold_need = _hold_seconds(slot, kind, index)
		"pick":
			if index >= 0 and index < pickups.size() and flat(p.position, pickups[index].at) < 2.4:
				_pick(slot, index)
		"body":
			var body := npcs[clampi(index, 0, npcs.size() - 1)]
			if p.who == Rules.LEE and p.carry == 0 and body.state == Npc.DEAD and flat(p.position, body.position) < 2.6:
				body.state = Npc.OFF
				p.carry = 4
				p.carry_count = 8
				fx("splat", body.position)
				note(slot, "Waste not, want not. Put it in the broth")
		"raise":
			var body := npcs[clampi(index, 0, npcs.size() - 1)]
			if p.who == Rules.RAJ and body.state == Npc.DEAD and body.poison and flat(p.position, body.position) < 2.6:
				body.spawn(Npc.ZOMBIE, body.position, 0)
				body.state = Npc.HUNT
				body.timer = 30.0
				body.owner_slot = slot
				fx("groan", body.position)
				note(slot, "It lives. It is hungry. It does not like your rivals")
		"bribe":
			_bribe(slot, index)
		"drop":
			if p.weapon > 0:
				pickups.append({"kind": "weapon", "arg": p.weapon, "at": town.nearest_free(p.position + p.aim() * 1.2), "owner": -1, "count": p.ammo})
				p.weapon = 0
			elif p.carry > 0:
				_drop_carried(p)
		"attack":
			_attack(slot)
		"ability":
			_ability(slot)


func _use_slot(slot: int, index: int, value: float) -> void:
	var stall := stalls[slot]
	var at := stall.to_global(Props.slot_pos(clampi(index, 0, 2)))
	match stall.use_slot(index, value):
		"place": fx("place", at)
		"flip": fx("flip", at)
		"done": fx("plate", at, stall.tray[-1][0])
		"burnt":
			fx("burnt", at)
			note(slot, "Ruined. Into the bin it goes")
		"spill":
			fx("spill", at)
			note(slot, "Spilled it")
		"empty": note(slot, "Out of %ss. Raid a trash bin or find a crate" % Rules.CHARS[stall.who].raw)
		"full": note(slot, "The shelf is full, serve something")


func _cart(slot: int, near: bool) -> void:
	var p := players[slot]
	var stall := stalls[slot]
	if stall.carried:
		if not cart_fits(stall.position, slot):
			note(slot, "No room for the cart here")
			return
		stall.carried = false
		stall.position.y = 0.0
		fx("place", stall.position)
	elif near and not stall.flying and p.carry == 0:
		stall.carried = true
		p.hold_kind = ""
		_send_queue_away(slot)


func cart_fits(at: Vector3, slot := -1) -> bool:
	for o: Vector3 in [Vector3.ZERO, Vector3(0.9, 0, 0), Vector3(-0.9, 0, 0), Vector3(0, 0, 0.9), Vector3(0, 0, -0.9)]:
		if not town.is_free(at + o):
			return false
	for s in stalls:
		if s.in_use and s.slot != slot and flat(s.position, at) < 2.6:
			return false
	return true


## The closest place to where a cart came down that has room for it and for its owner.
func _landing_spot(s: Stall) -> Vector3:
	for ring in 16:
		for k in 8:
			var at := s.position + Vector3(ring * 0.5, 0, 0).rotated(Vector3.UP, TAU * k / 8.0)
			if cart_fits(at, s.slot) and town.is_free(at + s.basis.z.normalized() * 1.25):
				return at
	return town.nearest_free(s.position)


func _serve(slot: int) -> void:
	var stall := stalls[slot]
	var customer := front_customer(slot)
	if not stall.usable() or stall.tray.is_empty() or customer == null:
		return
	var dish: Array = stall.tray.pop_front()
	var right: bool = int(dish[2]) == customer.order
	var pay := Rules.price(stall.who, dish[1], dish[0], right, stall.ups[2])
	stall.money += pay
	_queues[slot].erase(customer.index)
	customer.state = Npc.EAT
	customer.timer = 2.2
	customer.owner_slot = slot
	customer.poison = dish[3] > 0
	customer.filth = dish[3]
	customer.emote = Npc.E_HAPPY if right and dish[0] > 0.7 else (Npc.E_ANGRY if not right and dish[0] < 0.6 else Npc.E_MEH)
	fx("cash", customer.position, pay)
	if customer.kind == Npc.BOMBER:
		_bomber_fed(customer, slot, right and dish[0] > 0.7)
	if stall.money >= Rules.WIN_MONEY:
		_win(slot)


func _hold_seconds(slot: int, kind: String, index: int) -> float:
	var p := players[slot]
	match kind:
		"bin":
			if p.carry == 0 and index >= 0 and index < Town.BINS.size() and bin_cooldowns[index] <= 0.0 and flat(p.position, Town.BINS[index]) < 3.0:
				return Rules.GRAB_SECONDS
		"pee", "poo":
			if index >= 0 and index < stalls.size() and index != slot and stalls[index].usable() and flat(p.position, stalls[index].position) < Rules.REACH + 0.3:
				return Rules.PEE_SECONDS if kind == "pee" else Rules.POO_SECONDS
		"dump":
			if flat(p.position, stalls[slot].position) < Rules.REACH and stalls[slot].total() + stalls[slot].tray.size() > 0 and not stalls[slot].carried:
				return Rules.DUMP_SECONDS
	return 0.0


func _hold_done(slot: int) -> void:
	var p := players[slot]
	match p.hold_kind:
		"bin":
			bin_cooldowns[p.hold_index] = Rules.BIN_COOLDOWN
			p.carry = 1
			p.carry_count = Rules.CRATE_SERVINGS
			fx("dig", Town.BINS[p.hold_index] + Vector3.UP)
		"pee", "poo":
			var victim := stalls[p.hold_index]
			victim.filth = maxi(victim.filth, 1 if p.hold_kind == "pee" else 2)
			note(slot, "Lightly seasoned. Walk away like nothing happened" if p.hold_kind == "pee" else "Special delivery. Now get out of there")
		"dump":
			stalls[slot].dump()
			fx("dump", stalls[slot].position + Vector3.UP)
			note(slot, "Threw it all out. Go and find fresh stock")
	p.hold_kind = ""


func _pick(slot: int, index: int) -> void:
	var p := players[slot]
	var item := pickups[index]
	match item.kind:
		"crate":
			if p.carry > 0 or stalls[slot].carried:
				return
			p.carry = item.arg
			p.carry_count = item.count
			fx("pickup", item.at)
		"weapon":
			if p.weapon > 0:
				pickups.append({"kind": "weapon", "arg": p.weapon, "at": item.at + Vector3(0.6, 0, 0), "owner": -1, "count": p.ammo})
			p.weapon = item.arg
			p.ammo = item.count
			fx("pickup", item.at)
			note(slot, "Picked up: " + Rules.WEAPON_NAMES[item.arg])
		_:
			return
	pickups.erase(item)


func _drop_carried(p: Player) -> void:
	if p.carry > 0:
		pickups.append({"kind": "crate", "arg": p.carry, "at": town.nearest_free(p.position + p.aim() * 0.9), "owner": -1, "count": p.carry_count})
		p.carry = 0


# --- Fighting, host only -------------------------------------------------

func _targets(from: Vector3, dir: Vector3, reach: float, half_angle: float, skip: int) -> Dictionary:
	var out := {"players": [], "npcs": [], "stalls": [], "truck": false}
	var ahead := Vector3(dir.x, 0, dir.z).normalized()
	var inside := func(at: Vector3, fat: float) -> bool:
		var to := Vector3(at.x - from.x, 0, at.z - from.z)
		return to.length() < 0.5 or to.length() < reach + fat and ahead.angle_to(to) < half_angle + fat / maxf(to.length(), 0.6)
	for p in players:
		if p.active and p.slot != skip and p.state != Player.DEAD and inside.call(p.position, 0.2):
			out.players.append(p)
	for n in npcs:
		if n.alive() and inside.call(n.position, 0.2):
			out.npcs.append(n)
	for s in stalls:
		if s.in_use and s.slot != skip and not s.flying and inside.call(s.position, 0.6):
			out.stalls.append(s)
	out.truck = truck.on and inside.call(truck.at, 1.9)
	return out


func _attack(slot: int) -> void:
	var p := players[slot]
	if p.swing_cooldown > 0.0 or p.carry > 0 or stalls[slot].carried:
		return
	if p.weapon > 0:
		_fire(slot)
		return
	p.swing_cooldown = Rules.MELEE_COOLDOWN
	fx("swing", p.eye(), slot)
	var dir := p.aim()
	var hit := _targets(p.position, dir, Rules.MELEE_RANGE, 0.55, slot)
	for q: Player in hit.players:
		hurt(q, Rules.MELEE_DAMAGE, slot, dir * 3.5 + Vector3.UP * 1.5)
	for n: Npc in hit.npcs:
		hurt_npc(n, Rules.MELEE_DAMAGE, slot)
	if hit.players.is_empty() and hit.npcs.is_empty():
		for s: Stall in hit.stalls:
			s.launch(Vector3(dir.x, 0, dir.z).normalized() * 3.0 + Vector3.UP * 2.6, 1)
			_send_queue_away(s.slot)
			fx("clang", s.position + Vector3.UP)
		if hit.truck:
			_hurt_truck(Rules.MELEE_DAMAGE)


func _fire(slot: int) -> void:
	var p := players[slot]
	var from := p.eye()
	var dir := p.aim()
	p.swing_cooldown = Rules.WEAPON_COOLDOWN[p.weapon]
	p.ammo -= 1
	fx("swing", from, slot)
	match p.weapon:
		Rules.W_PISTOL:
			fx("gun", from)
			_scare(from, 9.0)
			_shoot(slot, from, dir)
		Rules.W_ROCKET:
			var v := dir * 20.0
			_shells.append({"at": from + dir * 0.6, "v": v, "by": slot, "t": 0.0})
			_fx_shell.rpc(from + dir * 0.6, v)
			_scare(from, 9.0)
		Rules.W_MINE:
			pickups.append({"kind": "mine", "arg": 0, "at": town.nearest_free(p.position + Vector3(dir.x, 0, dir.z).normalized() * 1.1), "owner": slot, "count": 0, "t": 1.2})
			fx("beep", p.position)
	if p.ammo <= 0:
		p.weapon = 0


func _shoot(slot: int, from: Vector3, dir: Vector3) -> void:
	# Walk the bullet forward until it meets a wall, the ground or somebody.
	var end := from
	for i in 90:
		var at := from + dir * (0.4 + i * 0.5)
		var wall := not town.is_free(at) and at.y < 2.8 and i > 1
		end = at
		for p in players:
			if p.active and p.slot != slot and p.state != Player.DEAD and flat(at, p.position) < 0.5 and at.y > p.position.y - 0.1 and at.y < p.position.y + 1.9:
				hurt(p, 26.0, slot, dir * 2.5)
				_fx_tracer.rpc(from + Vector3(0, -0.12, 0), at)
				return
		for n in npcs:
			if n.alive() and flat(at, n.position) < 0.5 and at.y < 1.9:
				hurt_npc(n, 26.0, slot)
				_fx_tracer.rpc(from + Vector3(0, -0.12, 0), at)
				return
		if truck.on and flat(at, truck.at) < 1.6 and at.y < 3.0:
			_hurt_truck(26.0)
			break
		if wall or at.y < 0.02:
			break
	_fx_tracer.rpc(from + Vector3(0, -0.12, 0), end)


func hurt(p: Player, damage: float, by: int, push := Vector3.ZERO) -> void:
	if p.state == Player.DEAD or not p.active or winner >= 0:
		return
	p.hp -= damage
	p.hold_kind = ""
	p.charge = -1.0
	p.hurt_ago = 0.0
	p.attacker = by
	push_player(p, push)
	fx("hit", p.position + Vector3(0, 1.3, 0), p.slot)
	if by >= 0:
		_hitmark(by)
	if p.hp <= 0.0:
		_kill(p, by)


func push_player(p: Player, push: Vector3) -> void:
	if push == Vector3.ZERO:
		return
	if p.is_bot or p.slot == my_slot:
		p.knock(push)
	else:
		var id: Variant = peers.find_key(p.slot)
		if id != null:
			_knock.rpc_id(id, push)


func _kill(p: Player, by: int) -> void:
	p.state = Player.DEAD
	p.deaths += 1
	p.state_time = minf(Rules.RESPAWN_BASE + Rules.RESPAWN_STEP * (p.deaths - 1), Rules.RESPAWN_MAX)
	_drop_carried(p)
	if p.weapon > 0:
		pickups.append({"kind": "weapon", "arg": p.weapon, "at": town.nearest_free(p.position), "owner": -1, "count": p.ammo})
		p.weapon = 0
	if stalls[p.slot].carried:
		stalls[p.slot].launch(Vector3(randf_range(-2, 2), 3, randf_range(-2, 2)), 0)
	fx("die", p.position + Vector3.UP)
	var victim := title(p.slot)
	if by >= 0 and by != p.slot:
		_note.rpc("%s flattened %s" % [title(by), victim], by)
	else:
		_note.rpc("%s has had enough" % victim, p.slot)


func hurt_npc(n: Npc, damage: float, by: int, burst := false) -> void:
	if not n.alive():
		return
	n.hp -= damage
	fx("hit", n.position + Vector3(0, 1.3, 0), -1)
	if by >= 0:
		_hitmark(by)
	_leave_queue(n)
	if n.hp <= 0.0:
		_kill_npc(n, by, burst)
	elif n.kind == Npc.CUSTOMER:
		n.state = Npc.FLEE
		n.emote = Npc.E_SCARED
		n.timer = 5.0
		n.stop()
	_scare(n.position, 7.0)


func _kill_npc(n: Npc, by: int, burst := false) -> void:
	_leave_queue(n)
	n.state = Npc.DEAD
	n.timer = 25.0
	n.emote = Npc.E_SKULL if not burst else Npc.E_NONE
	n.poison = burst
	fx("giblets" if burst else "die", n.position + Vector3.UP)
	if n.kind == Npc.BOMBER:
		n.state = Npc.OFF
		explode(n.position, 5.5, 85.0, by)
	elif n.kind == Npc.CUSTOMER and by >= 0:
		var fine := mini(Rules.MURDER_FINE, stalls[by].money)
		stalls[by].money -= fine
		note(by, "That was a paying customer. -$%d" % fine)
	elif n.kind == Npc.INSPECTOR and by >= 0:
		_note.rpc("%s got rid of the health inspector" % title(by), by)


func explode(at: Vector3, radius: float, damage: float, by: int) -> void:
	_fx_explode.rpc(at)
	for p in players:
		var d := flat(p.position, at)
		if p.active and d < radius:
			var away := Vector3(p.position.x - at.x, 0, p.position.z - at.z).normalized()
			hurt(p, damage * (1.0 - 0.7 * d / radius), by, away * 11.0 * (1.2 - d / radius) + Vector3.UP * 7.0)
	for n in npcs:
		if n.alive() and flat(n.position, at) < radius:
			hurt_npc(n, damage * (1.0 - 0.6 * flat(n.position, at) / radius), by, true)
	for s in stalls:
		var d := flat(s.position, at)
		if s.in_use and not s.flying and d < radius + 0.5:
			var away := Vector3(s.position.x - at.x, 0, s.position.z - at.z).normalized()
			s.launch(away * 7.5 + Vector3.UP * 8.0, 8)
			_send_queue_away(s.slot)
	if truck.on and flat(truck.at, at) < radius + 1.0:
		_hurt_truck(damage)
	_scare(at, 16.0)


func _scare(at: Vector3, radius: float) -> void:
	for n in npcs:
		if n.kind == Npc.CUSTOMER and n.state in [Npc.WANDER, Npc.QUEUE, Npc.EAT] and flat(n.position, at) < radius:
			_leave_queue(n)
			if n.state == Npc.EAT and n.poison:
				continue
			n.state = Npc.FLEE
			n.emote = Npc.E_SCARED
			n.timer = randf_range(3.0, 5.0)
			n.stop()
			if randf() < 0.3:
				fx("scream", n.position)


func _ability(slot: int) -> void:
	var p := players[slot]
	if p.cooldown > 0.0 or p.carry > 0 or stalls[slot].carried or p.charge >= 0.0:
		return
	var dir := p.aim()
	match p.who:
		Rules.FRANK:
			p.cooldown = Rules.CHARS[p.who].cooldown
			fx("boing", p.eye(), slot)
			var hit := _targets(p.position, dir, 3.3, 1.15, slot)
			var push := Vector3(dir.x, 0, dir.z).normalized() * 13.0 + Vector3.UP * 5.5
			for q: Player in hit.players:
				hurt(q, 32.0, slot, push)
			for n: Npc in hit.npcs:
				hurt_npc(n, 32.0, slot)
			for s: Stall in hit.stalls:
				s.launch(push * 0.6, 4)
				_send_queue_away(s.slot)
				fx("clang", s.position + Vector3.UP)
			if hit.truck:
				_hurt_truck(40.0)
		Rules.LEE:
			p.cooldown = Rules.CHARS[p.who].cooldown
			fx("whip", p.eye(), slot)
			var hit := _targets(p.position, dir, 7.5, 0.2, slot)
			for q: Player in hit.players:
				if not town.line_clear(p.position, q.position):
					continue
				var behind := Vector3(-sin(q.rotation.y), 0, -cos(q.rotation.y)).dot(Vector3(dir.x, 0, dir.z).normalized()) > 0.45
				hurt(q, 14.0, slot, dir * 3.0 + Vector3.UP * 2.0)
				if behind and q.state == Player.OK:
					q.state = Player.TIED
					q.state_time = 4.5
					note(slot, "Tied them up like a spring roll")
			for n: Npc in hit.npcs:
				hurt_npc(n, 14.0, slot)
		Rules.RAJ:
			if p.fuel > 12.0:
				p.charge = 0.0
		Rules.FIZZ:
			p.charge = 0.0


func _ability_up(slot: int) -> void:
	var p := players[slot]
	if p.charge < 0.0:
		return
	var power := clampf(p.charge / 1.8, 0.1, 1.0)
	p.charge = -1.0
	if p.who != Rules.FIZZ or p.state != Player.OK:
		return
	p.cooldown = Rules.CHARS[p.who].cooldown
	var dir := p.aim()
	_fx_spray.rpc(p.eye() + dir * 0.4 - Vector3(0, 0.15, 0), dir, power, slot)
	var hit := _targets(p.position, dir, 3.0 + 4.5 * power, 0.42, slot)
	var push := Vector3(dir.x, 0, dir.z).normalized() * (5.0 + 17.0 * power) + Vector3.UP * (2.5 + 6.0 * power)
	for q: Player in hit.players:
		hurt(q, 6.0 + 16.0 * power, slot, push)
	for n: Npc in hit.npcs:
		hurt_npc(n, 6.0 + 16.0 * power, slot)
	for s: Stall in hit.stalls:
		s.launch(push * 0.5, roundi(5 * power))
		_send_queue_away(s.slot)
	push_player(p, -Vector3(dir.x, 0, dir.z).normalized() * 6.0 * power)


# --- Queues, host only ---------------------------------------------------

func queue(slot: int) -> Array:
	return _queues[slot]


func _leave_queue(n: Npc) -> void:
	if n.stall >= 0 and n.kind != Npc.INSPECTOR and not (n.kind == Npc.BOMBER and n.state == Npc.HUNT):
		_queues[n.stall].erase(n.index)
		n.stall = -1


func _send_queue_away(slot: int) -> void:
	for i: int in _queues[slot].duplicate():
		npcs[i].state = Npc.WANDER
		npcs[i].stall = -1
		npcs[i].hunger = randf_range(1.0, 4.0)
		npcs[i].emote = Npc.E_NONE
	_queues[slot].clear()


## First in line, if they have reached the cart. Clients work it out from who is standing there.
func front_customer(slot: int) -> Npc:
	var stall := stalls[slot]
	if multiplayer.is_server():
		if _queues[slot].is_empty():
			return null
		var n := npcs[_queues[slot][0]]
		return n if flat(n.position, stall.position) < 2.3 else null
	var best: Npc = null
	for n in npcs:
		if n.state == Npc.QUEUE and flat(n.position, stall.position) < 2.3 and (best == null or flat(n.position, stall.position) < flat(best.position, stall.position)):
			best = n
	return best


func stall_near(at: Vector3) -> Stall:
	var best: Stall = null
	for s in stalls:
		if s.in_use and (best == null or flat(s.position, at) < flat(best.position, at)):
			best = s
	return best


func near_hotspot(at: Vector3) -> bool:
	return flat(at, hotspots[0]) < 14.0 or flat(at, hotspots[1]) < 14.0


func leader(except := -1) -> int:
	var best := -1
	for s in stalls:
		if s.in_use and s.slot != except and (best < 0 or s.money > stalls[best].money):
			best = s.slot
	return best


# --- World, host only ----------------------------------------------------

func _physics_process(delta: float) -> void:
	if not playing or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_snapshot_timer -= delta
	var send_now := _snapshot_timer <= 0.0
	if send_now:
		_snapshot_timer = SNAPSHOT_EVERY
	var me := players[my_slot]
	if not multiplayer.is_server():
		if send_now:
			_send_pose.rpc_id(1, me.position, me.rotation.y, me.pitch)
		return
	if winner < 0:
		_simulate(delta)
	if send_now and peers.size() > 1:
		_send_snapshot()


func _simulate(delta: float) -> void:
	clock += delta
	if clock >= Rules.MATCH_SECONDS:
		_win(leader())
		return
	for i in range(_later.size() - 1, -1, -1):
		_later[i].t -= delta
		if _later[i].t <= 0.0:
			var what: Callable = _later[i].call
			_later.remove_at(i)
			what.call()
	for i in bin_cooldowns.size():
		bin_cooldowns[i] = maxf(bin_cooldowns[i] - delta, 0.0)
	_hotspot_timer += delta
	if _hotspot_timer > Rules.HOTSPOT_SECONDS:
		_hotspot_timer = 0.0
		var fresh := range(Town.HOTSPOTS.size()).filter(func(i: int) -> bool: return i not in hotspot_ids)
		_set_hotspots(hotspot_ids[1], fresh.pick_random())
		_note.rpc("The crowd is moving to: " + Town.HOTSPOTS[hotspot_ids[1]].name, -1)
	for slot: int in bots:
		(bots[slot] as Bot).tick(delta)
	for p in players:
		if p.active:
			_tick_player(p, delta)
	for s in stalls:
		if not s.in_use:
			continue
		var p := players[s.slot]
		if s.carried:
			_push_cart(s, p)
		var was_flying := s.flying
		s.tick(delta, town)
		if was_flying and not s.flying:
			s.position = _landing_spot(s)
	_tick_clouds(delta)
	_tick_shells(delta)
	_tick_people(delta)
	_tick_pickups(delta)
	_tick_truck(delta)
	_tick_events(delta)


func _push_cart(s: Stall, p: Player) -> void:
	var ahead := Vector3(-sin(p.rotation.y), 0, -cos(p.rotation.y))
	var reach := 1.6
	while reach > 0.5 and not town.is_free(p.position + ahead * (reach + 0.5)):
		reach -= 0.2
	s.position = Vector3(p.position.x, 0, p.position.z) + ahead * reach
	s.rotation.y = p.rotation.y


func _tick_player(p: Player, delta: float) -> void:
	p.cooldown = maxf(p.cooldown - delta, 0.0)
	p.swing_cooldown = maxf(p.swing_cooldown - delta, 0.0)
	p.hurt_ago += delta
	p.dose = maxf(p.dose - delta * 0.4, 0.0)
	p.pushing = stalls[p.slot].carried
	p.cooking = flat(p.position, stalls[p.slot].station()) < 1.0 and not queue(p.slot).is_empty()
	if p.state != Player.OK:
		p.state_time -= delta
		if p.state_time <= 0.0:
			if p.state == Player.DEAD:
				var home := stalls[p.slot].station()
				p.respawn(town.nearest_free(home))
				if not p.is_bot and p.slot != my_slot:
					var id: Variant = peers.find_key(p.slot)
					if id != null:
						_teleport.rpc_id(id, p.position)
			else:
				p.state = Player.OK
		return
	if p.hurt_ago > 7.0:
		p.hp = minf(p.hp + delta * 9.0, Rules.HP)
	if not p.hold_kind.is_empty():
		if _hold_seconds(p.slot, p.hold_kind, p.hold_index) <= 0.0:
			p.hold_kind = ""
		else:
			p.hold_time += delta
			if p.hold_time >= p.hold_need:
				_hold_done(p.slot)
	if p.charge >= 0.0:
		var before := p.charge
		p.charge += delta
		if p.who == Rules.RAJ:
			p.fuel -= delta * 30.0
			if p.fuel <= 0.0:
				p.fuel = 0.0
				p.charge = -1.0
			if int(before / 0.35) != int(p.charge / 0.35) or before == 0.0:
				_clouds.append({"at": p.position, "t": 7.0, "by": p.slot})
				_fx_gas.rpc(p.position, 7.0)
				_scare(p.position, 4.0)
		elif int(before / 0.22) != int(p.charge / 0.22):
			fx("shake", p.eye())
	elif p.who == Rules.RAJ:
		p.fuel = minf(p.fuel + delta * 8.0, 100.0)
	# Power-ups are collected by walking over them.
	for i in range(pickups.size() - 1, -1, -1):
		var item := pickups[i]
		if item.kind in ["fast", "storage", "price"] and flat(item.at, p.position) < 1.1:
			var which := ["fast", "storage", "price"].find(item.kind)
			var ups := stalls[p.slot].ups
			ups[which] = mini(ups[which] + 1, Rules.POWERUP_MAX)
			note(p.slot, ["Chilli power: food cooks faster", "Bigger boxes: carry and store more", "Fancy menu: better prices"][which])
			fx("powerup", item.at)
			pickups.remove_at(i)


func _tick_clouds(delta: float) -> void:
	for i in range(_clouds.size() - 1, -1, -1):
		var c := _clouds[i]
		c.t -= delta
		if c.t <= 0.0:
			_clouds.remove_at(i)
	for p in players:
		if not p.can_act():
			continue
		for c in _clouds:
			if c.by != p.slot and flat(c.at, p.position) < 1.9:
				p.dose += delta * 1.4
				if p.dose > 1.3:
					p.dose = 0.0
					p.state = Player.STUN
					p.state_time = 2.8
					p.hold_kind = ""
					p.attacker = c.by
					p.hurt_ago = 0.0
					if stalls[p.slot].carried:
						stalls[p.slot].carried = false
					fx("vomit", p.position + Vector3(0, 1.4, 0))
				break


func _tick_shells(delta: float) -> void:
	for i in range(_shells.size() - 1, -1, -1):
		var s := _shells[i]
		s.t += delta
		s.at += s.v * delta
		var boom: bool = s.at.y < 0.1 or s.t > 4.0 or (s.at.y < 4.0 and not town.is_free(s.at))
		for p in players:
			boom = boom or p.active and p.slot != s.by and p.state != Player.DEAD and flat(p.position, s.at) < 0.8 and s.at.y < 2.2
		for n in npcs:
			boom = boom or n.alive() and flat(n.position, s.at) < 0.7 and s.at.y < 2.0
		for c in stalls:
			boom = boom or c.in_use and c.slot != s.by and flat(c.position, s.at) < 1.2 and s.at.y < 2.6
		if boom:
			_shells.remove_at(i)
			explode(Vector3(s.at.x, 0.2, s.at.z), 5.0, 90.0, s.by)


func _spawn_customer(at: Vector3) -> void:
	for n in npcs:
		if n.state == Npc.OFF:
			n.spawn(Npc.CUSTOMER, at, (n.index * 5 + randi() % 3) % 16)
			return


func _tick_people(delta: float) -> void:
	var hour := hour_now()
	var wanted := roundi(lerpf(Rules.CUSTOMERS_DAY, Rules.CUSTOMERS_NIGHT, Town.darkness(hour)))
	var here := 0
	for n in npcs:
		if n.kind == Npc.CUSTOMER and n.state not in [Npc.OFF, Npc.DEAD, Npc.LEAVE]:
			here += 1
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = 1.0
		if here < wanted:
			_spawn_customer(town.nearest_free(Town.EXITS.pick_random()))
		elif here > wanted + 2:
			for n in npcs:
				if n.kind == Npc.CUSTOMER and n.state == Npc.WANDER:
					n.state = Npc.LEAVE
					break
	for n in npcs:
		if n.state == Npc.OFF:
			continue
		match n.kind:
			Npc.CUSTOMER: _tick_customer(n, delta)
			Npc.INSPECTOR: _tick_inspector(n, delta)
			Npc.BOMBER: _tick_bomber(n, delta)
			Npc.ZOMBIE: _tick_zombie(n, delta)


## Keeps people from walking through each other, carts and players.
func _elbow_room(n: Npc) -> Vector3:
	var push := Vector3.ZERO
	for other in npcs:
		if other != n and other.alive():
			var d := n.position - other.position
			if absf(d.x) < 0.7 and absf(d.z) < 0.7:
				push += d.normalized() * (0.75 - minf(d.length(), 0.75)) * 3.0
	for s in stalls:
		if s.in_use:
			var d := n.position - s.position
			d.y = 0
			if d.length() < 1.35:
				push += d.normalized() * 3.0 + s.basis.x * signf(d.dot(s.basis.x) + 0.01) * 1.2
	return push


func _tick_customer(n: Npc, delta: float) -> void:
	n.timer -= delta
	var room := _elbow_room(n) if n.alive() else Vector3.ZERO
	match n.state:
		Npc.WANDER:
			n.hunger -= delta
			if n.hunger <= 0.0:
				n.hunger = randf_range(0.6, 1.4)
				if _find_stall(n):
					return
			if n.pause > 0.0:
				n.pause -= delta
				if room.length() > 0.4:
					n.position = _slide(n.position, room * delta)
				return
			if n._goal == Vector3.INF:
				var spot := hotspots[randi() % 2] if randf() < 0.72 else Town.HOTSPOTS.pick_random().at as Vector3
				n._goal = town.nearest_free(spot + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10)))
				n._path.clear()
			if n.walk(town, n._goal, Rules.CUSTOMER_SPEED, delta, room):
				n.pause = randf_range(1.0, 5.0)
				n.emote = Npc.E_NONE
				n.stop()
		Npc.QUEUE:
			var s := stalls[n.stall]
			if not s.usable() or n.patience <= 0.0:
				var fed_up := n.patience <= 0.0
				_leave_queue(n)
				n.state = Npc.WANDER
				n.emote = Npc.E_ANGRY if fed_up else Npc.E_NONE
				n.hunger = randf_range(5.0, 12.0)
				n.stop()
				return
			var place: int = _queues[n.stall].find(n.index)
			var spot := town.nearest_free(s.queue_spot(place))
			if flat(n.position, spot) > 0.3:
				n.walk(town, spot, Rules.CUSTOMER_SPEED * 1.25, delta, room * 0.4)
			else:
				n.stop()
				n.face(s.position - n.position, delta)
			if flat(n.position, s.position) < 5.0:
				n.patience -= delta * (1.0 if place == 0 else 0.7)
		Npc.EAT:
			if n.timer <= 0.0:
				if n.poison:
					n.state = Npc.SICK
					n.timer = Npc.SICK_SECONDS
					fx("gurgle", n.position + Vector3.UP)
					n.emote = Npc.E_SICK
				else:
					n.state = Npc.WANDER
					n.hunger = randf_range(28.0, 50.0)
				n.stop()
		Npc.SICK:
			if n.timer > Npc.SICK_PURGE:
				n.walk(town, n.position + Vector3(sin(n.index), 0, cos(n.index)) * 3.0, 1.2, delta, room)
			elif n.timer > 0.0:
				# Out of one end, then the other, spinning as it goes.
				n.rotation.y += delta * sin(n.timer * 2.3 + n.index) * 2.4
				if n.timer > Npc.SICK_SWELL and int(n.timer / 0.3) != int((n.timer + delta) / 0.3):
					var squat := int(n.timer / 0.9) % 2 == 0
					fx("poop" if squat else "puke", n.position + Vector3(0, 0.5 if squat else 1.25, 0) + n.basis.z * (0.25 if squat else -0.4), n.rotation.y)
				if int(n.timer) != int(n.timer + delta):
					_scare(n.position, 4.0)
			else:
				var slot := n.owner_slot
				_kill_npc(n, -1, true)
				_scare(n.position, 10.0)
				if slot >= 0 and stalls[slot].in_use:
					var fine := mini(Rules.POO_FINE if n.filth == 2 else Rules.POISON_FINE, stalls[slot].money)
					stalls[slot].money -= fine
					if bots.has(slot):
						bots[slot].suspect()
					note(slot, "Somebody exploded after eating at your cart. -$%d" % fine)
		Npc.FLEE:
			if n._goal == Vector3.INF:
				n._goal = town.nearest_free(n.position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 16.0)
				n._path.clear()
			n.walk(town, n._goal, 5.0, delta, room)
			if n.timer <= 0.0:
				n.state = Npc.WANDER
				n.emote = Npc.E_NONE
				n.hunger = randf_range(3.0, 9.0)
				n.stop()
		Npc.LEAVE:
			var exit := Town.EXITS[n.index % Town.EXITS.size()]
			if n.walk(town, town.nearest_free(exit), Rules.CUSTOMER_SPEED * 1.3, delta, room):
				n.state = Npc.OFF
		Npc.DEAD:
			if n.timer <= 0.0:
				n.state = Npc.OFF


func _slide(at: Vector3, move: Vector3) -> Vector3:
	return at + move if town.is_free(at + move) else at


## Hungry people look for a cart they can see from here. Closer and shorter queues win.
func _find_stall(n: Npc) -> bool:
	var best := -1
	var best_score := 0.0
	for s in stalls:
		if not s.usable() or _queues[s.slot].size() >= Rules.QUEUE_MAX or (s.total() == 0 and s.tray.is_empty()):
			continue
		var d := flat(s.position, n.position)
		if d > Rules.HUNGRY_RANGE:
			continue
		var score: float = (1.0 + 0.25 * s.best_tier()) * randf_range(0.6, 1.0) / (4.0 + d + 3.0 * _queues[s.slot].size())
		if score > best_score:
			best_score = score
			best = s.slot
	if best < 0:
		return false
	n.stall = best
	n.state = Npc.QUEUE
	n.patience = Rules.CUSTOMER_PATIENCE
	n.order = randi() % 4
	n.emote = Npc.E_NONE
	n.stop()
	_queues[best].append(n.index)
	return true


func _find_npc(kind: int) -> Npc:
	for n in npcs:
		if n.kind == kind and n.alive():
			return n
	return null


func _spawn_special(kind: int) -> Npc:
	for n in npcs:
		if n.state == Npc.OFF:
			n.spawn(kind, town.nearest_free(Town.EXITS.pick_random()), 0)
			return n
	return null


func _tick_inspector(n: Npc, delta: float) -> void:
	n.timer -= delta
	var room := _elbow_room(n) if n.alive() else Vector3.ZERO
	match n.state:
		Npc.DEAD:
			if n.timer <= 0.0:
				n.state = Npc.OFF
		Npc.LEAVE:
			if n.walk(town, town.nearest_free(Town.EXITS[0]), 3.0, delta, room):
				n.state = Npc.OFF
		_:
			if n.stall < 0 or not stalls[n.stall].in_use:
				n.stall = leader() if randf() < 0.4 else stalls.filter(func(s: Stall) -> bool: return s.in_use).pick_random().slot
				n.pause = 3.5
			var s := stalls[n.stall]
			if n.walk(town, s.position + s.basis.x * 1.7, 2.9, delta, Vector3.ZERO) or flat(n.position, s.position) < 2.1:
				n.face(s.position - n.position, delta)
				n.emote = Npc.E_MEH
				n.pause -= delta
				if n.pause <= 0.0:
					if s.is_dirty() and s.total() + s.tray.size() > 0 and s.ban <= 0.0:
						s.ban = Rules.BAN_SECONDS
						_send_queue_away(s.slot)
						n.emote = Npc.E_ANGRY
						fx("alert", s.position + Vector3.UP)
						_note.rpc("%s was shut down by the health inspector" % title(s.slot), s.slot)
					else:
						n.emote = Npc.E_HAPPY
					n.state = Npc.LEAVE
					n.stop()


func _bribe(slot: int, index: int) -> void:
	var n := npcs[clampi(index, 0, npcs.size() - 1)]
	if n.kind != Npc.INSPECTOR or n.state != Npc.WANDER or flat(n.position, players[slot].position) > 3.0:
		return
	if stalls[slot].money < Rules.BRIBE:
		note(slot, "A bribe costs $%d" % Rules.BRIBE)
		return
	var rival := leader(slot)
	if rival < 0:
		return
	stalls[slot].money -= Rules.BRIBE
	n.stall = rival
	n.pause = 2.0
	n.emote = Npc.E_HAPPY
	n.stop()
	fx("cash", n.position, -Rules.BRIBE)
	note(slot, "The inspector is off to see %s instead" % title(rival))


func _tick_bomber(n: Npc, delta: float) -> void:
	n.timer -= delta
	match n.state:
		Npc.WANDER, Npc.QUEUE:
			if n.state == Npc.QUEUE and n.patience <= delta * 2.0:
				var slot := n.stall
				_leave_queue(n)
				_bomber_fed(n, slot, false)
				return
			var was := n.state
			_tick_customer(n, delta)
			if was == Npc.WANDER and n.state == Npc.WANDER:
				n.hunger = minf(n.hunger, 1.0)
		Npc.EAT:
			if n.timer <= 0.0:
				n.state = Npc.HUNT
				n.stop()
		Npc.HUNT:
			if n.stall < 0 or not stalls[n.stall].in_use:
				n.state = Npc.LEAVE
				return
			if n.fuse >= 0.0:
				n.fuse -= delta
				if int((n.fuse + delta) * 5.0) != int(n.fuse * 5.0):
					fx("beep", n.position)
				if n.fuse <= 0.0:
					n.state = Npc.OFF
					explode(n.position, 5.5, 85.0, -1)
			elif n.walk(town, stalls[n.stall].position, 3.6, delta) or flat(n.position, stalls[n.stall].position) < 2.0:
				n.fuse = 1.6
		_:
			_tick_customer(n, delta)


func _bomber_fed(n: Npc, slot: int, liked: bool) -> void:
	var target := leader(slot) if liked else slot
	n.poison = false
	n.stall = target if target >= 0 else slot
	n.owner_slot = slot
	if n.state != Npc.EAT:
		n.state = Npc.HUNT
		n.emote = Npc.E_ANGRY
		n.stop()
	if liked and target >= 0:
		note(slot, "The gent in the top hat loved it. He is going to blow up %s for you" % title(target))
	else:
		note(slot, "The gent in the top hat did NOT enjoy that")


func _tick_zombie(n: Npc, delta: float) -> void:
	n.timer -= delta
	if n.state == Npc.DEAD:
		if n.timer <= 0.0:
			n.state = Npc.OFF
		return
	if n.timer <= 0.0:
		_kill_npc(n, -1)
		n.poison = false
		return
	var prey: Player = null
	for p in players:
		if p.active and p.slot != n.owner_slot and p.state != Player.DEAD and (prey == null or flat(p.position, n.position) < flat(prey.position, n.position)):
			prey = p
	if prey == null:
		return
	n.pause -= delta
	if flat(prey.position, n.position) < 1.3:
		n.face(prey.position - n.position, delta)
		if n.pause <= 0.0:
			n.pause = 0.9
			hurt(prey, 14.0, n.owner_slot, (prey.position - n.position).normalized() * 3.0)
	else:
		n.walk(town, prey.position, 4.3, delta)
	if randf() < delta * 0.25:
		fx("groan", n.position)


func _spawn_pickup() -> void:
	if pickups.filter(func(p: Dictionary) -> bool: return p.kind != "mine").size() >= Rules.PICKUP_MAX:
		return
	var at := Vector3.ZERO
	for i in 12:
		at = Vector3(randf_range(-45, 45), 0, randf_range(-45, 45))
		if town.is_free(at) and stalls.all(func(s: Stall) -> bool: return not s.in_use or flat(s.position, at) > 8.0):
			break
	at = town.nearest_free(at)
	var roll := randf()
	var item := {"kind": "crate", "arg": 2, "at": at, "owner": -1, "count": Rules.CRATE_SERVINGS}
	if roll < 0.06:
		item.arg = 3
	elif roll > 0.72:
		item.kind = "weapon"
		item.arg = [Rules.W_PISTOL, Rules.W_PISTOL, Rules.W_MINE, Rules.W_ROCKET].pick_random()
		item.count = Rules.WEAPON_AMMO[item.arg]
	elif roll > 0.42:
		item.kind = ["fast", "storage", "price"].pick_random()
	pickups.append(item)


func _tick_pickups(delta: float) -> void:
	_pickup_timer -= delta
	if _pickup_timer <= 0.0:
		_pickup_timer = Rules.PICKUP_EVERY
		_spawn_pickup()
	for i in range(pickups.size() - 1, -1, -1):
		var m := pickups[i]
		if m.kind != "mine":
			continue
		m.t -= delta
		if m.t > 0.0:
			continue
		var stepped := players.any(func(p: Player) -> bool: return p.active and p.slot != m.owner and p.state != Player.DEAD and flat(p.position, m.at) < 1.0)
		stepped = stepped or npcs.any(func(n: Npc) -> bool: return n.alive() and flat(n.position, m.at) < 0.7)
		if stepped:
			pickups.remove_at(i)
			explode(m.at, 4.2, 80.0, m.owner)


func _tick_truck(delta: float) -> void:
	if not truck.on:
		_truck_timer -= delta
		if _truck_timer <= 0.0:
			_truck_timer = Rules.TRUCK_EVERY
			truck = {"on": true, "at": Town.TRUCK_ROUTE[0], "yaw": -PI / 2, "hp": 130.0, "step": 1, "leaving": 0.0, "dropped": 0}
			_note.rpc("A Premium Foods truck is in town. Hit it and grab what falls off", -1)
			fx("alert", truck.at)
		return
	var goal: Vector3 = Town.TRUCK_ROUTE[truck.step % Town.TRUCK_ROUTE.size()]
	var to: Vector3 = goal - truck.at
	var speed: float = TRUCK_SPEED * (1.9 if truck.leaving > 0.0 else 1.0)
	truck.at += to.normalized() * minf(speed * delta, to.length())
	truck.yaw = lerp_angle(truck.yaw, atan2(-to.x, -to.z), 1.0 - exp(-delta * 4.0))
	if to.length() < 0.5:
		truck.step += 1
	if truck.leaving > 0.0:
		truck.leaving -= delta
		if truck.leaving <= 0.0:
			truck.on = false
			return
	elif truck.step > Town.TRUCK_ROUTE.size() * 2:
		truck.leaving = 6.0
	# Do not stand in front of it.
	var nose: Vector3 = truck.at + Vector3(-sin(truck.yaw), 0, -cos(truck.yaw)) * 2.4
	for p in players:
		if p.active and p.state != Player.DEAD and flat(p.position, nose) < 1.3 and p.hurt_ago > 0.7:
			hurt(p, 20.0, -1, (p.position - truck.at).normalized() * 9.0 + Vector3.UP * 5.0)
	for s in stalls:
		if s.in_use and not s.flying and flat(s.position, nose) < 1.8:
			s.launch((s.position - truck.at).normalized() * 7.0 + Vector3.UP * 5.0, 3)
			_send_queue_away(s.slot)
			fx("clang", s.position + Vector3.UP)
	for n in npcs:
		if n.alive() and flat(n.position, nose) < 1.2:
			n.position = _slide(n.position, (n.position - truck.at).normalized().rotated(Vector3.UP, 1.0) * 0.12)


func _hurt_truck(damage: float) -> void:
	truck.hp -= damage
	fx("clang", truck.at + Vector3(0, 1.5, 0))
	while truck.dropped < 3 and truck.hp <= 130.0 - 42.0 * (truck.dropped + 1):
		truck.dropped += 1
		var back: Vector3 = truck.at + Vector3(sin(truck.yaw), 0, cos(truck.yaw)) * 3.6 + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		pickups.append({"kind": "crate", "arg": 3, "at": town.nearest_free(back), "owner": -1, "count": Rules.CRATE_SERVINGS})
		fx("pickup", back)
	if truck.dropped >= 3 and truck.leaving <= 0.0:
		truck.leaving = 7.0


func _tick_events(delta: float) -> void:
	_inspector_timer -= delta
	if _inspector_timer <= 0.0:
		_inspector_timer = Rules.INSPECTOR_EVERY
		if _find_npc(Npc.INSPECTOR) == null and _spawn_special(Npc.INSPECTOR) != null:
			_note.rpc("A health inspector is doing the rounds. Bribe him, or don't", -1)
	_bomber_timer -= delta
	if _bomber_timer <= 0.0:
		_bomber_timer = Rules.BOMBER_EVERY
		if _find_npc(Npc.BOMBER) == null:
			_spawn_special(Npc.BOMBER)  # no announcement: watch for the hat
	var hour := hour_now()
	if (_last_hour < 12.0 and hour >= 12.0) or hour < _last_hour:
		for p in players:
			if p.active and p.who == Rules.FRANK:
				_call_plane(p.slot)
				break
	_last_hour = hour


func _call_plane(slot: int) -> void:
	var rival := leader(slot)
	if rival < 0:
		return
	var at := stalls[rival].position
	_note.rpc("%s o'clock. Something is falling out of the sky near %s" % ["Twelve", title(rival)], -1)
	_fx_plane.rpc(at, 4.5)
	_later.append({"t": 4.5, "call": func() -> void: explode(at, 7.0, 110.0, slot)})


func _set_hotspots(a: int, b: int) -> void:
	hotspot_ids = [a, b]
	hotspots = [Town.HOTSPOTS[a].at, Town.HOTSPOTS[b].at]


func hour_now() -> float:
	return fmod(Rules.START_HOUR + clock / Rules.DAY_SECONDS * 24.0, 24.0)


func _win(slot: int) -> void:
	winner = slot
	_fx.rpc("win", players[slot].position, slot)


func _restart() -> void:
	for s in stalls:
		if s.in_use:
			var p := players[s.slot]
			_seat(s.slot, p.who, p.is_bot)
			if not p.is_bot and s.slot != my_slot:
				var id: Variant = peers.find_key(s.slot)
				if id != null:
					_teleport.rpc_id(id, p.position)
	_new_match()


# --- Sync ----------------------------------------------------------------

@rpc("any_peer", "unreliable_ordered")
func _send_pose(at: Vector3, yaw: float, pitch: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and peers.has(id):
		var p := players[peers[id]]
		p.net_position = at
		p.net_yaw = yaw
		p.pitch = pitch


func _send_snapshot() -> void:
	var people := PackedFloat32Array()
	for p in players:
		people.append_array(p.pack())
	var world := PackedFloat32Array([clock, winner, hotspot_ids[0], hotspot_ids[1], truck.on, truck.at.x, truck.at.z, truck.yaw])
	var bins := 0
	for i in bin_cooldowns.size():
		bins |= int(bin_cooldowns[i] > 0.0) << i
	world.append(bins)
	for p in pickups:
		world.append_array(PackedFloat32Array([["crate", "weapon", "fast", "storage", "price", "mine"].find(p.kind), p.arg, p.at.x, p.at.z]))
	_apply_players.rpc(people)
	_apply_world.rpc(world)
	for s in stalls:
		_apply_stall.rpc(s.slot, s.pack())
	var crowd := PackedFloat32Array()
	for n in npcs:
		n.pack_into(crowd)
	_apply_crowd.rpc(crowd)


@rpc("authority", "unreliable_ordered", "call_remote", 1)
func _apply_players(d: PackedFloat32Array) -> void:
	if not playing:  # still in the lobby
		return
	var n := d.size() / players.size()
	for i in players.size():
		players[i].unpack(d.slice(i * n, (i + 1) * n))


@rpc("authority", "unreliable_ordered", "call_remote", 2)
func _apply_world(d: PackedFloat32Array) -> void:
	if not playing:  # still in the lobby
		return
	clock = d[0]
	winner = int(d[1])
	_set_hotspots(int(d[2]), int(d[3]))
	truck.on = d[4] > 0.5
	truck.at = Vector3(d[5], 0, d[6])
	truck.yaw = d[7]
	for i in bin_cooldowns.size():
		bin_cooldowns[i] = float((int(d[8]) >> i) & 1)
	pickups.clear()
	for k in range(9, d.size(), 4):
		pickups.append({"kind": ["crate", "weapon", "fast", "storage", "price", "mine"][int(d[k])], "arg": int(d[k + 1]), "at": Vector3(d[k + 2], 0, d[k + 3]), "owner": -1, "count": 0})


@rpc("authority", "unreliable", "call_remote", 3)
func _apply_stall(slot: int, d: PackedFloat32Array) -> void:
	if not playing:  # still in the lobby
		return
	stalls[slot].unpack(d)


@rpc("authority", "unreliable_ordered", "call_remote", 4)
func _apply_crowd(d: PackedFloat32Array) -> void:
	if not playing:  # still in the lobby
		return
	var seen := {}
	for k in range(0, d.size(), 6):
		var i := int(d[k]) % 64
		seen[i] = true
		npcs[i].unpack(d, k)
	for n in npcs:
		if not seen.has(n.index):
			n.state = Npc.OFF


@rpc("authority", "reliable")
func _knock(push: Vector3) -> void:
	players[my_slot].knock(push)


@rpc("authority", "reliable")
func _teleport(at: Vector3) -> void:
	players[my_slot].place(at)


func note(slot: int, words: String) -> void:
	if players[slot].is_bot:
		return
	if slot == my_slot:
		hud.message(words, slot)
	else:
		var id: Variant = peers.find_key(slot)
		if id != null:
			_note.rpc_id(id, words, slot)


@rpc("authority", "reliable", "call_local")
func _note(words: String, slot: int) -> void:
	if not playing:  # still in the lobby
		return
	hud.message(words, slot)


func _hitmark(slot: int) -> void:
	if slot == my_slot:
		hud.hit = 1.0
	elif not players[slot].is_bot:
		var id: Variant = peers.find_key(slot)
		if id != null:
			_hitmark_there.rpc_id(id)


@rpc("authority", "reliable")
func _hitmark_there() -> void:
	hud.hit = 1.0


# --- Effects, played on every computer -----------------------------------

func fx(what: String, at: Vector3, arg := 0.0) -> void:
	_fx.rpc(what, at, arg)


@rpc("authority", "reliable", "call_local")
func _fx(what: String, at: Vector3, arg: float) -> void:
	if not playing:  # still in the lobby
		return
	var n := int(arg)
	match what:
		"plate":
			sfx.play("ready", at, -4.0)
			if flat(at, stalls[my_slot].position) < 1.2:
				sfx.text(at + Vector3(0, 0.25, 0), Rules.quality_name(arg), Color(0.5, 1.0, 0.4) if arg > 0.95 else (Color(1.0, 0.9, 0.4) if arg > 0.45 else Color(1.0, 0.45, 0.3)))
		"cash":
			sfx.play("cash", at)
			if n > 0:
				sfx.play("yum", at, -6.0)
			sfx.text(at + Vector3(0, 2.3, 0), ("+$%d" if n >= 0 else "-$%d") % absi(n), Color(0.5, 1.0, 0.4) if n >= 0 else Color(1, 0.4, 0.3))
		"swing":
			players[n].show_swing(false)
			sfx.play("swing", at, -4.0)
		"boing", "whip":
			players[n].show_swing(true)
			sfx.play(what, at)
			if what == "whip" and n != my_slot:
				sfx.tracer(at - Vector3(0, 0.3, 0), at + players[n].aim() * 6.5)
		"hit":
			sfx.play("slap", at)
			sfx.play("ouch", at, -5.0, 0.25)
			sfx.burst(at, Color(0.8, 0.12, 0.08), 9, 3.0, 0.09, 0.5)
			mess.fling(at, "blood", 3, Vector3.UP * 1.5, 2.2)
			if n == my_slot:
				_wash = 1.0
				players[n].shake = 1.0
		"die":
			sfx.play("die", at)
			sfx.burst(at, Color(0.75, 0.1, 0.08), 18, 4.0, 0.12, 0.8)
			mess.fling(at, "blood", 9, Vector3.UP * 2.0, 3.0)
		"vomit":
			sfx.play("vomit", at)
			mess.fling(at, "puke", 10, Vector3.UP, 2.6)
		"puke", "poop":
			var out := Vector3(-sin(arg), 0, -cos(arg)) * (4.2 if what == "puke" else -2.2) + Vector3.UP * (1.4 if what == "puke" else 0.2)
			sfx.play("vomit" if what == "puke" else "squelch", at, -2.0, 0.2)
			mess.fling(at, what, 8, out, 1.1)
			mess.soak(at, what)
		"giblets":
			sfx.play("burst", at, 6.0)
			sfx.play("squelch", at, 2.0)
			mess.burst(at)
			var near := flat(at, players[my_slot].position)
			if near < 7.0:
				hud.splatter(roundi(9 - near), Color(0.55, 0.03, 0.03))
				players[my_slot].shake = maxf(players[my_slot].shake, 1.2)
		"splat", "dig", "dump", "spill":
			sfx.play({"dig": "pickup", "spill": "splat"}.get(what, what), at)
			sfx.burst(at, {"dig": Color(0.45, 0.4, 0.3), "spill": Color(0.5, 0.25, 0.12), "splat": Color(0.65, 0.6, 0.2), "dump": Color(0.6, 0.45, 0.3)}[what], 14, 2.6, 0.11, 0.7)
		"clang":
			sfx.play("clang", at)
			sfx.burst(at, Color(1.0, 0.8, 0.4), 8, 3.5, 0.06, 0.4)
		"burnt":
			sfx.play("bad", at, -4.0)
			sfx.burst(at, Color(0.1, 0.1, 0.1), 10, 1.0, 0.25, 1.0, -1.0)
		"win":
			sfx.play_flat("win", 0.0)
			hud.win_shown = 0.0
		_:
			sfx.play(what, at)


@rpc("authority", "reliable", "call_local")
func _fx_tracer(from: Vector3, to: Vector3) -> void:
	if not playing:  # still in the lobby
		return
	sfx.tracer(from, to)


@rpc("authority", "reliable", "call_local")
func _fx_shell(from: Vector3, velocity: Vector3) -> void:
	if not playing:  # still in the lobby
		return
	sfx.shell(from, velocity)


@rpc("authority", "reliable", "call_local")
func _fx_gas(at: Vector3, life: float) -> void:
	if not playing:  # still in the lobby
		return
	sfx.gas(at, life)
	if randf() < 0.5:
		sfx.play("splat", at, -8.0, 0.3)


@rpc("authority", "reliable", "call_local")
func _fx_plane(at: Vector3, seconds: float) -> void:
	if not playing:  # still in the lobby
		return
	sfx.plane(at, seconds)


@rpc("authority", "reliable", "call_local")
func _fx_explode(at: Vector3) -> void:
	if not playing:  # still in the lobby
		return
	sfx.explosion(at)
	if playing:
		players[my_slot].shake = maxf(players[my_slot].shake, clampf(2.2 - flat(at, players[my_slot].position) / 12.0, 0.0, 2.0))


@rpc("authority", "reliable", "call_local")
func _fx_spray(from: Vector3, dir: Vector3, power: float, slot: int) -> void:
	if not playing:  # still in the lobby
		return
	sfx.play("spray", from, 2.0)
	players[slot].show_swing(false)
	for i in 5:
		sfx.burst(from + dir * (0.8 + i * (0.5 + power)), Color(0.75, 0.5, 0.3) if i % 2 else Color(1.0, 0.95, 0.85), 10, 1.5 + power * 2.0, 0.2 + 0.05 * i, 0.6, 4.0)


# --- Drawing -------------------------------------------------------------

func _process(delta: float) -> void:
	var host_side := multiplayer.is_server()
	town.set_hour(hour_now() if playing else 16.8)
	for s in stalls:
		if not host_side:
			if s.carried and s.slot == my_slot:
				_push_cart(s, players[my_slot])
			else:
				s.follow(delta)
		s.refresh(delta)
	for p in players:
		if p.active and p.slot != my_slot and not p.is_bot:
			p.follow(delta)
		p.nick = title(p.slot)
		p.refresh(delta, sfx)
	for n in npcs:
		if not host_side and n.state != Npc.OFF:
			n.follow(delta)
		n.refresh(delta, stall_near(n.position) if n.state == Npc.QUEUE else null)
	if clock < _drawn_clock - 5.0:  # a new match starts clean
		mess.clear()
	_drawn_clock = clock
	_draw_pickups()
	_truck_node.visible = truck.on
	if truck.on:
		_truck_node.position = truck.at if host_side else _truck_node.position.lerp(truck.at, 1.0 - exp(-delta * 12.0))
		_truck_node.rotation.y = truck.yaw
		if not _engine.playing:
			_engine.play()
	else:
		_engine.stop()
	var dark := Town.darkness(hour_now())
	_crowd.volume_db = lerpf(-20.0, -34.0, dark) if playing else -26.0
	_night.volume_db = lerpf(-60.0, -20.0, dark) if playing else -60.0
	if not playing:
		return
	var me := players[my_slot]
	_wash = maxf(_wash - delta * 1.8, 0.0)
	var sick := me.state == Player.STUN
	_post.set_shader_parameter("wash", Vector3(0.45, 0.6, 0.1) if sick else Vector3(0.7, 0.03, 0.0))
	_post.set_shader_parameter("wash_amount", 0.75 if sick else maxf(_wash * 0.8, clampf(0.45 - me.hp / 100.0, 0.0, 0.45) + (0.5 if me.state == Player.DEAD else 0.0)))
	_find_focus(me)
	if prep_slot >= 0:
		prep_time += delta
		if not me.can_act() or flat(me.position, stalls[my_slot].position) > Rules.REACH:
			prep_slot = -1
		elif prep_amount() > (1.08 if me.who == Rules.FIZZ else 1.3):
			primary(false)
	_beep_when_ready()


## A quiet tick when something on the grill reaches its perfect window.
func _beep_when_ready() -> void:
	var s := stalls[my_slot]
	var info := Rules.CHARS[s.who]
	for i in Rules.SLOTS:
		var t: float = s.cook[i][0]
		var stage := 0 if t < info.from else (1 if t <= info.to else 2)
		if stage != _ready_beeps[i]:
			if stage == 1 and t >= 0.0:
				sfx.play("tick", s.position + Vector3.UP, 6.0)
			_ready_beeps[i] = stage


func _draw_pickups() -> void:
	var key := ""
	for p in pickups:
		key += "%s%d%s" % [p.kind, p.arg, p.at]
	if key != _pickup_key:
		_pickup_key = key
		for node in _pickup_nodes:
			node.queue_free()
		_pickup_nodes.clear()
		for p in pickups:
			var mesh := Props.weapon(p.arg) if p.kind == "weapon" else Props.mesh("crate:%d" % p.arg if p.kind == "crate" else p.kind)
			var node := Node3D.new()
			node.position = p.at
			add_child(node)
			var model := Geo.put(node, mesh, Vector3(0, 0.0 if p.kind in ["crate", "mine"] else 0.45, 0))
			if p.kind == "weapon":
				model.scale = Vector3.ONE * 1.6
			if p.kind != "mine" and not (p.kind == "crate" and p.arg == 1):
				var beam := Geo.new()
				beam.loft("grain", [[0, 0.3, 0.3], [0.02, 0.3, 0.3]], 10, Vector3(0, 0.05, 0), {"crate": Rules.TIER_COLORS[p.arg], "weapon": Color(0.9, 0.3, 0.25)}.get(p.kind, Color(0.4, 0.85, 1.0)))
				var ring := beam.attach(node)
				ring.scale = Vector3(1.7, 1, 1.7)
				ring.set_surface_override_material(0, Art.mat("grain", 0.0, 0.7))
			_pickup_nodes.append(node)
	var spin := Time.get_ticks_msec() * 0.0016
	for i in _pickup_nodes.size():
		if pickups[i].kind not in ["mine", "crate"]:
			var model: Node3D = _pickup_nodes[i].get_child(0)
			model.rotation.y = spin
			model.position.y = 0.42 + sin(spin * 1.7 + i) * 0.08


## Works out what the two buttons would do from where we stand and look.
func _find_focus(me: Player) -> void:
	focus = {}
	station = {}
	if not me.can_act() or winner >= 0:
		return
	var stall := stalls[my_slot]
	var info := Rules.CHARS[me.who]
	var from := me.camera.position
	var dir := me.aim()
	var d_cart := flat(me.position, stall.position)
	if d_cart < Rules.REACH and stall.usable() and me.carry == 0:
		var best := 1.0
		var spots: Array = []
		for i in Rules.SLOTS:
			var c: Array = stall.cook[i]
			var words: String = ("Pour (hold)" if me.who == Rules.FIZZ else ("Stretch dough (hold)" if info.prep else "Put on a " + info.raw)) if c[0] < 0.0 else ("Flip" if info.flip and c[1] < 0.0 and c[0] < info.burnt else ("Bin it" if c[0] >= info.burnt else "Take it off"))
			spots.append(["slot", i, stall.to_global(Props.slot_pos(i) - (Vector3(0, 0.04, -0.2) if me.who == Rules.FIZZ else Vector3.ZERO)), 0.2, words])
		for i in 2:
			spots.append(["top", i, stall.to_global(Props.top_pos(i) + Vector3(0, 0.1, 0)), 0.13, ("Remove " if stall.tray and int(stall.tray[0][2]) & (1 << i) else "Add ") + info.tops[i]])
		if not stall.tray.is_empty():
			for i in stall.tray.size():
				spots.append(["serve", 0, stall.to_global(Props.tray_pos(i) + Vector3(0, 0.06, 0)), 0.15, "Serve"])
			var customer := front_customer(my_slot)
			if customer:
				spots.append(["serve", 0, customer.position + Vector3(0, 1.4, 0), 0.45, "Serve"])
		for s: Array in spots:
			var to: Vector3 = s[2] - from
			var along := to.dot(dir)
			var miss: float = (to - dir * along).length() / s[3]
			if along > 0.0 and miss < best:
				best = miss
				station = {"act": s[0], "index": s[1], "text": s[4], "at": s[2]}
	var options: Array = []  # [score, focus]
	var offer := func(at: Vector3, reach: float, what: Dictionary, bonus := 0.0) -> void:
		var to := Vector3(at.x - me.position.x, 0, at.z - me.position.z)
		if to.length() < reach:
			options.append([to.length() + Vector3(dir.x, 0, dir.z).angle_to(to) * 1.5 - bonus, what])
	if me.carry > 0:
		offer.call(stall.position, Rules.REACH + 0.2, {"act": "deposit", "index": 0, "text": "Load the cart"}, 20.0)
	elif not stall.carried:
		if not stall.tray.is_empty() and front_customer(my_slot):
			offer.call(stall.position, Rules.REACH, {"act": "serve", "index": 0, "text": "Serve"}, 10.0)
		for i in Town.BINS.size():
			if bin_cooldowns[i] <= 0.0:
				offer.call(Town.BINS[i], 2.7, {"hold": "bin", "index": i, "text": "Dig for scraps (hold)"})
		for i in stalls.size():
			if i != my_slot and stalls[i].usable():
				var where: String = ["on the hot dogs", "in the broth", "on the naan", "in the drinks"][stalls[i].who]
				offer.call(stalls[i].position, Rules.REACH, {"hold": "pee", "index": i, "text": "Pee " + where + " (hold)", "alt": "Poo " + where + " (hold)"})
	for i in pickups.size():
		var p := pickups[i]
		if p.kind == "crate" and me.carry == 0 and not stall.carried:
			offer.call(p.at, 2.2, {"act": "pick", "index": i, "text": "Take %s ingredients" % Rules.TIER_NAMES[p.arg]}, 1.0)
		elif p.kind == "weapon":
			offer.call(p.at, 2.2, {"act": "pick", "index": i, "text": "Take " + Rules.WEAPON_NAMES[p.arg].to_lower()}, 1.0)
	for n in npcs:
		if n.state == Npc.DEAD and me.who == Rules.LEE and me.carry == 0:
			offer.call(n.position, 2.3, {"act": "body", "index": n.index, "text": "Collect mystery meat"}, 0.5)
		elif n.state == Npc.DEAD and me.who == Rules.RAJ and n.poison:
			offer.call(n.position, 2.3, {"act": "raise", "index": n.index, "text": "Smear curry on what is left"}, 0.5)
		elif n.kind == Npc.INSPECTOR and n.state == Npc.WANDER:
			offer.call(n.position, 2.8, {"act": "bribe", "index": n.index, "text": "Bribe the inspector ($%d)" % Rules.BRIBE}, 1.0)
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if options:
		focus = options[0][1]
