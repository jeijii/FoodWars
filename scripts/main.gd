extends Node3D
## Networking, rules and world simulation.
## The host simulates everything and sends snapshots; clients send where they stand and what they try to do.

const DICE := -1  # let luck decide what comes off
const SNAPSHOT_EVERY := 0.05
const TRUCK_SPEED := 5.0

var town: Town
var sfx: Sfx
var mess: Mess
var gore: Gore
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
const POWERUPS: Array[String] = ["fast", "storage", "price"]
const PICKUPS: Array[String] = ["crate", "weapon", "fast", "storage", "price", "mine", "bomb"]  # by number, for snapshots

var clock := 0.0
var hotspots: Array[Vector3] = []
var hotspot_ids: Array[int] = [0, 1]
var appetite: Array[float] = []  # by district, 0 = full, 1 = starving
var pickups: Array[Dictionary] = []  # {kind, arg, at, owner, count}
var bins: Array[int] = []  # how many times each can still be dug through
var cars: Array[Dictionary] = []  # {kind, lane, s: metres driven, v, stuck}; kind -1 is one that is not on the road
var truck := {"on": false, "at": Vector3.ZERO, "yaw": 0.0, "lane": 0, "s": 0.0, "stop": 0.0, "wait": 0.0, "still": false, "open": false, "crates": 0}
var target := -1  # who has the most money, and so a price on their cart
var tiers: Array[int] = []  # of augments, for each choice of this match. Host only
var tornado := {"on": false, "at": Vector3.ZERO, "goal": Vector3.ZERO, "left": 0.0}
var double_left := 0.0  # while everybody pays twice as much
var steam := {"at": Vector3.ZERO, "left": 0.0, "by": -1}  # Lee's ultimate. Every computer counts it down itself

# Local controls.
var prep_slot := -1
var prep_time := 0.0
var focus := {}  # what E would do right now
var replacing := ""  # what R would do to the food we are looking at
var station := {}  # what the left button would do right now

var _queues: Array = [[], [], [], []]
var _lines := {}  # slot -> [layout, where the cart is, where its queue stands]
var _clouds: Array[Dictionary] = []
var _traps := {}  # bin -> who put a bomb in it
var _puddles: Array[Dictionary] = []  # {at, t, beat, by}: curry on the ground
var _shells: Array[Dictionary] = []
var _later: Array[Dictionary] = []  # {t, call}
var _warned := [false, false, false, false]  # who everybody has been told is about to win
var _bot_level := 1
var _snapshot_timer := 0.0
var _hotspot_timer := 0.0
var _spawn_timer := 0.0
var _pickup_timer := 2.0
var _truck_timer := Rules.TRUCK_FIRST
var _restock_timer := 0.0
var _guns_timer := 0.0
var _car_timer := 0.0
var _turn := 0
var _emptied := -1  # the bin that ran out last
var _inspector_timer := 70.0
var _bomber_timer := 100.0
var _chaos_timer := Rules.CHAOS_FIRST
var _last_chaos := ""
var _was_open := true
var _tornado_node: Node3D
var _wind: AudioStreamPlayer3D
var _pickup_nodes: Array[Node3D] = []
var life := Life.new(self)  # what customers do besides eating
var squashed := 0  # how many were run over
var _horn_ago := 99.0
var _road_kill := false
var _pickup_key := ""
var _ghost: MeshInstance3D  # where the bomb would go
var _truck_node: MeshInstance3D
var _truck_doors: Array[MeshInstance3D] = []
var _truck_crates: Array[MeshInstance3D] = []
var _truck_glide := Glide.new()
var _truck_body: CollisionShape3D  # solid while it is parked
var _engine: AudioStreamPlayer3D
var _car_nodes: Array[MeshInstance3D] = []
var _car_hums: Array[AudioStreamPlayer3D] = []
var _post: ShaderMaterial
var _crowd: AudioStreamPlayer
var _night: AudioStreamPlayer
var _music: AudioStreamPlayer
var _ready_beeps: Array[int] = [0, 0, 0]
var _wash := 0.0
var _skip_lobby := false
var _leaving := false
var _drawn_clock := 0.0
var mouse_grabbed := false
var picker: Picker
static var quiet := Array(OS.get_cmdline_args()).any(func(a: String) -> bool: return a.begins_with("res://tests/"))


func _ready() -> void:
	if not quiet:
		Settings.read()
	Settings.make_buses()
	town = Town.new()
	add_child(town)
	sfx = Sfx.new()
	add_child(sfx)
	sfx.prepare()
	sfx.speaker = _speaker
	mess = Mess.new()
	mess.sfx = sfx
	add_child(mess)
	gore = Gore.new()
	gore.mess = mess
	add_child(gore)
	for i in Rules.MAX_PLAYERS:
		var player := Player.new()
		add_child(player)
		player.setup(i)
		player.landed.connect(_on_landed.bind(player))
		players.append(player)
		var stall := Stall.new()
		add_child(stall)
		stall.setup(i, sfx)
		stall.owns = player.owns
		stalls.append(stall)
	for i in Rules.NPC_POOL:
		var npc := Npc.new()
		add_child(npc)
		npc.setup(i)
		npcs.append(npc)
	_truck_node = Geo.put(self, Props.mesh("truck"))
	_truck_node.visible = false
	for i in 2:
		_truck_doors.append(Geo.put(_truck_node, Props.mesh("truck_door:%d" % i), Vector3(1.08 if i else -1.08, 0, 2.82)))
	for i in Rules.TRUCK_CRATES:
		_truck_crates.append(Geo.put(_truck_node, Props.mesh("crate:2"), Vector3(-0.45 + 0.9 * (i % 2), 1.1 + 0.36 * (i / 2), 2.3)))
	var body := StaticBody3D.new()
	_truck_body = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 2.6, 5.6)
	_truck_body.shape = box
	_truck_body.position.y = 1.3
	_truck_body.disabled = true
	body.add_child(_truck_body)
	_truck_node.add_child(body)
	_engine = sfx.loop(_truck_node, "engine_loop", 0.0)
	_tornado_node = Sfx.tornado(self)
	_wind = sfx.loop(_tornado_node, "wind_loop", 6.0)
	_wind.unit_size = 9.0
	_wind.max_distance = 70.0
	bins.resize(Town.BINS.size())
	bins.fill(0)
	for i in Rules.CARS:
		cars.append({"kind": -1, "lane": 0, "s": 0.0, "v": 0.0, "stuck": 0.0})
		var car := Geo.put(self, Props.mesh("car:%d" % (i % 7)))
		car.visible = false
		var solid := AnimatableBody3D.new()
		solid.sync_to_physics = false
		var hull := CollisionShape3D.new()
		hull.shape = BoxShape3D.new()
		hull.disabled = true
		solid.add_child(hull)
		car.add_child(solid)
		_car_nodes.append(car)
		_car_hums.append(sfx.loop(car, "car_loop", -80.0))
		_car_hums[-1].bus = "Street"
	appetite.resize(Town.HOTSPOTS.size())
	appetite.fill(1.0)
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
		menu.say(Text.of("menu.connecting")))
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	menu = Menu.new()
	menu.game = self
	picker = Picker.new()
	picker.game = self
	layer.add_child(picker)
	layer.add_child(menu)
	picker.dress(menu)
	for i in Person.LOOKS:
		Person._parts(Person.customer(i))
		Person._parts(Person.customer(i, true))
	for look: Dictionary in Person.CHARS + [Person.INSPECTOR, Person.BOMBER]:
		Person._parts(look)
	for name: String in ["crate:1", "crate:2", "crate:3", "giblet:0", "giblet:1", "giblet:2", "giblet:3", "giblet:4", "giblet:5", "car:0", "car:1", "car:2", "car:3", "car:4", "car:5", "car:6", "shell", "plane", "pistol", "rocket", "mine", "fast", "storage", "price", "rat", "bomb", "remote", "phone"]:
		Props.mesh(name)
	# Load everything now rather than hitching the first time it is needed.
	for file in ResourceLoader.list_directory("res://assets/textures"):
		if file.ends_with(".webp") and not Art.on_models(file.get_basename()):
			Art.tex(file.get_basename())
	# The first puff of smoke and the first floating word are slow too, so do them under the title screen's floor.
	var cellar := Vector3(0, -1.5, 0)
	sfx.burst(cellar, Color.WHITE)
	sfx.burst(cellar, Color.WHITE, 4, 1.0, 0.1, 0.5, 0.0, "grain")
	sfx.gas(cellar, 2.0)
	sfx.text(cellar, Rules.quality_name(1.0) + Rules.quality_name(0.8) + Rules.quality_name(0.5) + Rules.quality_name(0.0) + "+-$¢.0123456789", Color(1, 1, 1, 0.01))
	var samples := Node3D.new()
	add_child(samples)
	samples.position = cellar
	var bulb := OmniLight3D.new()  # things are prepared for lamplight separately
	bulb.omni_range = 1.5
	samples.add_child(bulb)
	for mesh: Mesh in [Props.mesh("ball"), Props.mesh("ball").duplicate()]:
		if samples.get_child_count() > 1:
			mesh.surface_set_material(0, Art.mat("splat0"))
		Geo.put(samples, mesh)
		var many := MultiMeshInstance3D.new()
		many.multimesh = MultiMesh.new()
		many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		many.multimesh.use_colors = true
		many.multimesh.mesh = mesh
		many.multimesh.instance_count = 1
		many.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
		many.multimesh.set_instance_color(0, Color.WHITE)
		samples.add_child(many)
	var somebody := Person.new()
	samples.add_child(somebody)
	somebody.build(Person.customer(0))
	for look: Dictionary in [Person.customer(0), Person.CHARS[0]]:  # the first death, too
		var dummy := Person.new()
		samples.add_child(dummy)
		dummy.build(look)
		var fallen := Ragdoll.new()
		samples.add_child(fallen)
		fallen.drop(dummy, look, Vector3.ZERO, 1 << Ragdoll.HEAD)
	get_tree().create_timer(1.0).timeout.connect(samples.queue_free)
	_crowd = _ambient("crowd_loop")
	_night = _ambient("night_loop")
	_music = _ambient("music_loop")
	_music.volume_db = -14.0
	get_viewport().size_changed.connect(func() -> void: Settings.picture(self))
	Settings.apply(self)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func() -> void:
		if _skip_lobby:
			_hello.rpc_id(1, menu.character, online.my_name())
		else:
			lobby.enter(online.my_name(), menu.character))
	multiplayer.connection_failed.connect(back_to_menu.bind(Text.of("connection.no_connection")))
	multiplayer.server_disconnected.connect(back_to_menu.bind(Text.of("connection.host_left")))


func _ambient(name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = sfx.stream(name)
	p.bus = "Music" if name == "music_loop" else "Street"
	p.volume_db = -80.0
	add_child(p)
	p.play()
	return p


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
	menu.say(Text.of("connection.opening"))
	online.host()


func _on_steam_hosted(peer: MultiplayerPeer) -> void:
	multiplayer.multiplayer_peer = peer
	lobby.open_room(menu.character, tidy(online.my_name()))


func tidy(text: String) -> String:
	return text.strip_edges().strip_escapes().left(16)


## Whose voice it is, for Sfx: that of whoever stands closest. Everybody keeps the same one.
func _speaker(at: Vector3) -> Array:
	var best := INF
	var voice := ["m1", 0.0]
	for p in players:
		if p.active and flat(p.position, at) < best:
			best = flat(p.position, at)
			voice = Person.CHAR_VOICES[p.who]
	for n in npcs:
		if n.state != Npc.OFF and flat(n.position, at) < best:
			best = flat(n.position, at)
			voice = Person.voice(n.look) if n.kind in [Npc.CUSTOMER, Npc.ZOMBIE] else ["m1", -1.5]
	return voice


func title(slot: int) -> String:
	return names[slot].to_upper() if names[slot] else Text.who(players[slot].who, "name")


## Plain connection by address. Only the network test uses this: one computer cannot be two Steam accounts.
func host(character := 0, bot_count := 0, level := 1) -> bool:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(Rules.PORT, Rules.MAX_PLAYERS - 1) != OK:
		menu.say(Text.of("connection.already_hosting"))
		return false
	multiplayer.multiplayer_peer = peer
	_begin(character, bot_count, level)
	return true


func join(address: String) -> void:
	var peer := ENetMultiplayerPeer.new()
	if address.is_empty() or peer.create_client(address, Rules.PORT) != OK:
		menu.say(Text.of("connection.no_address"))
		return
	multiplayer.multiplayer_peer = peer
	_skip_lobby = true
	menu.say(Text.of("menu.connecting"))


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
	town.unpark(_truck_node)
	tornado.on = false
	mess.clear()
	gore.clear()
	hud.end()
	picker.close()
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
	_drop_cart(p)
	_forget(p)
	stalls[slot].owns = p.owns
	stalls[slot].reset(p.who)
	stalls[slot].in_use = true
	stalls[slot].position = town.nearest_free(Town.STARTS[slot])
	stalls[slot].rotation.y = Town.facing(Town.STARTS[slot])
	p.respawn(stalls[slot].station())
	p.rotation.y = stalls[slot].rotation.y
	if bot:
		bots[slot] = Bot.new(self, slot, _bot_level)
	else:
		bots.erase(slot)


func _new_match() -> void:
	winner = -1
	target = -1
	_warned.fill(false)
	clock = 0.0
	pickups.clear()
	_clouds.clear()
	_shells.clear()
	_puddles.clear()
	_traps.clear()
	_later.clear()
	_fx_steam.rpc(Vector3.ZERO, 0.0, -1)
	truck.on = false
	town.unpark(_truck_node)
	_truck_timer = Rules.TRUCK_FIRST
	_guns_timer = 0.0
	_restock_timer = 0.0
	_emptied = -1
	for car in cars:
		car.kind = -1
	_inspector_timer = 70.0
	_bomber_timer = 100.0
	_chaos_timer = Rules.CHAOS_FIRST
	_was_open = true
	tornado.on = false
	double_left = 0.0
	for p in players:
		p.xp = 0.0
		_forget(p)
		p.settle()
	_roll_tiers()
	_queues = [[], [], [], []]
	bins.fill(0)
	for i in _bins_wanted():
		_fill_a_bin()
	appetite.fill(1.0)
	_hotspot_timer = 0.0
	var places := range(Town.HOTSPOTS.size())
	places.shuffle()
	_set_hotspots(places[0], places[1])
	for npc in npcs:
		npc.state = Npc.OFF
	for i in Rules.CUSTOMERS_FIRST * 2 / 3:
		_spawn_customer(_spot_near(Town.HOTSPOTS[i % Town.HOTSPOTS.size()].at))
	if Rules.powerups:
		for i in 3:
			_spawn_pickup()


func back_to_menu(message: String) -> void:
	if _leaving:  # closing the connection reports a lost host as well
		return
	_leaving = true
	online.leave()
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	Menu.message = message
	grab_mouse(false)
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
	_note.rpc(Text.of("notes.joined", {"name": title(best)}), best)


func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server() and playing and peers.has(id):
		var slot: int = peers[id]
		peers.erase(id)
		_note.rpc(Text.of("notes.left", {"name": title(slot)}), slot)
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
	players[slot].rotation.y = stalls[slot].rotation.y
	players[slot].pitch = -0.3
	players[slot].make_local()
	menu.close()
	hud.begin()
	grab_mouse(true)


# --- Input ---------------------------------------------------------------

## The game holds on to the mouse while you play. The tests only pretend to, so that they leave the real one alone.
func grab_mouse(on: bool) -> void:
	mouse_grabbed = on
	if not quiet:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and mouse_grabbed:  # back from another window
		grab_mouse(true)
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		Settings.quieten(what == NOTIFICATION_APPLICATION_FOCUS_IN)


func _unhandled_input(event: InputEvent) -> void:
	if not playing:
		return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var down: bool = (event.button_index == MOUSE_BUTTON_WHEEL_DOWN) != (Settings.choice("invert_wheel") == 1)
			send("select", posmod(players[my_slot].held + (1 if down else -1), Player.BAG))
			return
		if event.pressed and not mouse_grabbed:
			if not menu.visible:
				picker.close()
				grab_mouse(true)
			return
	var key := Settings.code(event)
	if key == 0 or event.is_echo():
		return
	if key == KEY_ESCAPE:
		if event.is_pressed():
			if picker.visible:
				picker.close()
				grab_mouse(true)
			elif not menu.visible and hud.put_away():
				pass
			else:
				menu.pause()
	elif not (event.is_pressed() and menu.visible):  # with the menu open, keys can only be let go
		for what: String in Settings.on(key):
			_do(what, event.is_pressed())


func _do(what: String, down: bool) -> void:
	match what:
		"click":
			if down and (hud.show_help or hud.show_map):  # whoever clicks wants to go on playing
				hud.put_away()
			else:
				primary(down)
		"attack", "move", "ult": _power_key(Augments.KEYS.find(what), down)
	if not down:
		if what in ["use", "use_2", "throw", "dump"]:
			send("release")
		return
	match what:
		"use": use()
		"use_2":
			if focus.has("alt"):
				send("hold", focus.index, 0.0, focus.alt_hold)
		"dump": send("hold", 0, 0.0, "dump")
		"cart": send("cart")
		"drop": send("drop")
		"slot_1", "slot_2", "slot_3", "slot_4":
			if picker.visible:
				picker.take(int(what) - 1)
			else:
				send("select", int(what) - 1)
		"augment": picker.toggle()
		"throw":
			if winner >= 0:
				send("restart")
			elif players[my_slot].gadget == Player.BOMB:
				send("bomb_throw")
			elif replacing:
				send("hold", 0, 0.0, "dump")
		"map": hud.show_map = not hud.show_map
		"lobby": send("lobby")
		"help": hud.show_help = not hud.show_help
		"music": _music.stream_paused = not _music.stream_paused
		"jump":
			if players[my_slot].state == Player.TIED:
				send("struggle")


func _power_key(key: int, down: bool) -> void:
	var me := players[my_slot]
	if key == me.key_of("jet"):
		me.jet_held = down and me.fuel >= 12.0
	if me.keys[key] >= 0:
		send("power" if down else "power_up", key)


func primary(down: bool) -> void:
	var me := players[my_slot]
	if not down:
		if prep_slot >= 0:
			send("slot", prep_slot, prep_amount())
			prep_slot = -1
		return
	if not me.can_act():
		return
	if me.gadget == Player.BOMB:
		var at := bomb_spot(me)
		send("bomb_place", 0, 1.0, "%.2f,%.2f" % [at.x, at.z])
		return
	if me.gadget == Player.REMOTE:
		me.view.poke()
		send("bomb_go")
		return
	if station.is_empty():
		if not _own_customer():
			send("attack")
		return
	me.view.poke()
	var stall := stalls[my_slot]
	if station.act == "slot" and stall.wants_prep(station.index):
		prep_slot = station.index
		prep_time = 0.0
	else:
		send(station.act, station.index, 1.0)


## Is the person in the crosshair queueing at our cart? Nobody means to punch those.
func _own_customer() -> bool:
	var me := players[my_slot]
	if me.held > 0 or flat(me.position, stalls[my_slot].position) > Rules.REACH:
		return false
	for n in npcs:
		if n.state == Npc.QUEUE and flat(n.position, stalls[my_slot].position) < 6.0:
			var to := n.position + Vector3(0, 1.0, 0) - me.eye()
			if Vector2(to.x, to.z).length() < 4.0 and absf(angle_difference(atan2(-to.x, -to.z), me.rotation.y)) < 0.35:
				return true
	return false


func prep_amount() -> float:
	return prep_time * (1.0 + Rules.FAST_BONUS * stalls[my_slot].ups[0]) / stalls[my_slot].info().prep_seconds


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
	if action == "power_up":
		_power_up(slot, index)
		return
	if action == "augment":
		_choose_augment(slot, index)
		return
	if action == "reroll":
		_reroll(slot, index)
		return
	if action == "landed":
		_smash(slot)
		return
	if action == "release":
		p.hold_kind = ""
		return
	if p.state != Player.OK:
		return
	var busy := pushed_by(slot) != null
	var near := not busy and flat(p.position, stall.position) <= Rules.REACH
	if action in ["select", "pick", "cart", "body", "hold"]:  # takes a hand
		p.gadget = Player.NOTHING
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
				_load(slot)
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
			if p.got("meat") and p.has_room() and body.state == Npc.DEAD and flat(p.position, body.position) < 2.6:
				body.state = Npc.OFF
				p.carry = Rules.T_MEAT
				p.carry_count = 8
				fx("splat", body.position)
				note(slot, Text.of("notes.body"))
		"raise":
			var body := npcs[clampi(index, 0, npcs.size() - 1)]
			if p.got("raise") and body.state == Npc.DEAD and body.poison and flat(p.position, body.position) < 2.6:
				body.spawn(Npc.ZOMBIE, body.position, body.look)
				body.state = Npc.HUNT
				body.timer = 30.0
				body.owner_slot = slot
				fx("groan", body.position)
				note(slot, Text.of("notes.raised"))
		"bribe":
			_bribe(slot, index)
		"drop":
			_drop_held(p)
		"select":
			if index >= 0 and index < Player.BAG and index != p.held and p.hold_kind.is_empty():
				p.held = index
				if not busy:
					fx("select", p.position + Vector3.UP)
		"attack":
			_attack(slot)
		"bomb_place", "bomb_throw":
			if p.gadget == Player.BOMB and not busy:
				_leave_bomb(p, action == "bomb_throw", kind)
		"bomb_go":
			if p.gadget == Player.REMOTE and p.armed:
				_set_off(p)
		"power":
			_power(slot, index)


## The crate in hand goes on the cart, as far as it fits. The ones in their pockets are theirs to keep for later.
func _load(slot: int) -> void:
	var p := players[slot]
	var stall := stalls[slot]
	if stall.total() >= stall.capacity():
		note(slot, Text.of("notes.cart_full"))
	else:
		var fits := mini(p.carry_count + Rules.STORAGE_BONUS * stall.ups[1] + (Rules.BULK if p.got("bulk") else 0), stall.capacity() - stall.total())
		stall.supply[p.carry] += fits
		if fits < p.carry_count:
			p.carry_count -= fits
		else:
			p.carry = 0
		fx("place", stall.position + Vector3.UP)
	p.held = 0  # both hands free, to cook


func _use_slot(slot: int, index: int, value: float) -> void:
	var stall := stalls[slot]
	var at := stall.to_global(Props.slot_pos(clampi(index, 0, 2)))
	match stall.use_slot(index, value):
		"place": fx("place", at)
		"flip": fx("flip", at)
		"done": fx("plate", at, stall.tray[-1][0])
		"burnt":
			fx("burnt", at)
			note(slot, Text.of("notes.ruined"))
		"empty": note(slot, Text.of("notes.out_of_food", {"raw": Text.who(stall.who, "raw")}))
		"full": note(slot, Text.of("notes.shelf_full"))


func _cart(slot: int, near: bool) -> void:
	var p := players[slot]
	var stall := pushed_by(slot)
	if stall:
		if not cart_fits(stall.position, stall.slot):
			note(slot, Text.of("notes.no_room"))
			return
		stall.pusher = -1
		stall.position.y = 0.0
		fx("place", stall.position)
		return
	if p.rat:
		return
	if near and not stalls[slot].flying and not stalls[slot].carried:
		stall = stalls[slot]
	elif stealable(p) >= 0:
		stall = stalls[stealable(p)]
		_unmask(p)
		note(stall.slot, Text.of("notes.cart_stolen", {"name": title(slot)}))
		if bots.has(stall.slot):
			bots[stall.slot].robbed(slot)
	else:
		return
	stall.pusher = slot
	p.held = 0
	p.hold_kind = ""
	_wrecked(stall, slot)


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
	var here := Town.district(stall.position)
	pay = maxi(1, roundi(pay * going_rate(here) * _worth(players[slot])))
	for other in players:  # somebody may want a share
		if other.active and other.slot != slot and other.got("racket"):
			var share := roundi(pay * Rules.RACKET)
			pay -= share
			if share > 0:
				_earn(other.slot, share)
				fx("cash", stalls[other.slot].position, share)
	_earn(slot, pay)
	_learn(slot, Rules.XP_PLATE + pay / 10.0 * Rules.XP_CENT + (Rules.XP_RIGHT if right else 0.0) + (Rules.XP_PERFECT if dish[0] > 0.95 else 0.0))
	var before := appetite[here]
	appetite[here] = maxf(before - Rules.APPETITE_PER_PLATE, 0.0)
	if before >= 0.3 and appetite[here] < 0.3:
		note(slot, Text.of("notes.district_full", {"place": Town.place_name(here)}))
	_queues[slot].erase(customer.index)
	customer.state = Npc.EAT
	customer.order = stall.who
	customer.aside = _side_of_queue(stall, customer.position)
	customer.stop()
	customer.owner_slot = slot
	customer.poison = dish[3] > 0
	customer.filth = dish[3]
	customer.spoiler = int(dish[5]) if dish.size() > 5 else -1
	customer.caught = false
	customer.grievance = _grievance(dish, right)
	customer.emote = Npc.E_HAPPY if customer.grievance < 0 else Npc.E_NONE
	customer.timer = 2.2 if customer.grievance < 0 else 1.5  # the first bite is enough
	fx("cash", customer.position, pay)
	if customer.kind == Npc.BOMBER:
		_bomber_fed(customer, slot, right and dish[0] > 0.7)


func _earn(slot: int, amount: int) -> void:
	stalls[slot].money += amount
	if stalls[slot].money >= Rules.WIN_MONEY and winner < 0:
		_win(slot)


## What augments do to the price of the next plate.
func _worth(p: Player) -> float:
	var times := 1.0
	for one: Array in [["slowfood", Rules.SLOW_FOOD], ["star", Rules.STAR], ["notdog", Rules.NOTDOG]]:
		if p.got(one[0]):
			times *= one[1]
	if p.got("tuesday"):
		p.sold += 1
		if p.sold % Rules.TUESDAY == 0:
			times *= 2.0
	return times


## What there is to complain about, or -1. A plate has: how good, what tier, what is on it, what is in it, and what went wrong on the heat.
func _grievance(dish: Array, right: bool) -> int:
	if dish[0] <= 0.45:
		var fault := int(dish[4]) if dish.size() > 4 else -1
		return fault if fault >= 0 else Npc.BAD
	if not right:
		return Npc.WRONG
	return Npc.MEH if dish[0] <= 0.7 else -1


func _complain(n: Npc, slot: int) -> void:
	n.state = Npc.COMPLAIN
	n.owner_slot = slot
	n.gripe = Npc.DOES[n.grievance].pick_random()
	n.timer = Npc.GRIPE_SECONDS[n.gripe]
	n.emote = Npc.E_MEH if n.grievance == Npc.MEH else Npc.E_ANGRY
	n.stop()
	fx("complain", n.position, n.grievance * 10 + randi() % Npc.REMARKS)


## The moments in it when something happens. All for show: it costs nothing.
func _tick_complaint(n: Npc, delta: float) -> void:
	var s := stalls[n.owner_slot]
	var reached := func(at: float) -> bool: return n.timer <= at and n.timer + delta > at
	if n.timer <= 0.0 or not s.in_use or flat(s.position, n.position) > 6.0:  # that is that
		n.grievance = -1
		n.state = Npc.WANDER
		n.hunger = randf_range(28.0, 50.0)
		n.stop()
		return
	n.face(s.position - n.position, delta)
	match n.gripe:
		Npc.SPIT:
			if reached.call(1.7):
				fx("spat", n.position, n.rotation.y)
			if reached.call(Npc.GRIPE_DROP[Npc.SPIT]):
				fx("dropped", n.position, n.order)
		Npc.THROW:
			if reached.call(Npc.GRIPE_DROP[Npc.THROW]):
				fx("threw", n.position, n.rotation.y)
		Npc.STOMP:
			if reached.call(Npc.GRIPE_DROP[Npc.STOMP]):
				fx("dropped", n.position, n.order)
			for at: float in [1.45, 1.0, 0.55]:
				if reached.call(at):
					fx("stomped", n.position)
		Npc.KICK:
			if n.timer > 0.9 and flat(n.position, s.position) > 1.2:
				n.position = n.position.move_toward(Vector3(s.position.x, 0, s.position.z), 2.0 * delta)
			if reached.call(0.9):
				fx("kicked", n.position.lerp(s.position, 0.4) + Vector3(0, 0.5, 0))
		Npc.RANT, Npc.FUME:
			if reached.call(1.5):
				fx("ranted", n.position)


## Out of the way of whoever is next.
func _side_of_queue(s: Stall, from: Vector3) -> Vector3:
	var best := Vector3.INF
	for side: float in [-1.0, 1.0]:  # the cook has a tool in the right hand
		for out: float in [1.2, 1.7]:
			var at := from + s.basis.x * side * out - s.basis.z * 0.2
			if town.is_free(at, true) and town.line_clear(from, at, true) and npcs.all(func(o: Npc) -> bool: return not o.alive() or flat(o.position, at) > 0.6):
				if best == Vector3.INF or flat(at, from) < flat(best, from):
					best = at
	return best


func _hold_seconds(slot: int, kind: String, index: int) -> float:
	var p := players[slot]
	var haste := Rules.DIGGER if p.got("digger") else 1.0
	if pushed_by(slot):
		return 0.0
	match kind:
		"bin":
			if p.has_room() and index >= 0 and index < bins.size() and bins[index] > 0 and flat(p.position, Town.BINS[index].at) < 2.8:
				return Rules.GRAB_SECONDS * haste
		"pee", "poo", "nest":
			if p.rat == (kind == "nest") and index >= 0 and index < stalls.size() and index != slot and stalls[index].usable() and flat(p.position, stalls[index].position) < _ruin_reach(p, kind):
				return {"pee": Rules.PEE_SECONDS, "poo": Rules.POO_SECONDS, "nest": Rules.NEST_SECONDS}[kind] * (Rules.LID if players[index].got("lid") else 1.0) * (Rules.BLADDER if p.got("bladder") else 1.0)
		"open":
			if _behind_truck(p) and not truck.open:
				return Rules.DOOR_SECONDS * haste
		"unload":
			if _behind_truck(p) and truck.open and truck.crates > 0 and p.has_room():
				return Rules.UNLOAD_SECONDS * haste
		"dump":
			if flat(p.position, stalls[slot].position) < Rules.REACH and stalls[slot].total() + stalls[slot].tray.size() > 0 and not stalls[slot].carried:
				return Rules.DUMP_SECONDS
	return 0.0


func _ruin_reach(p: Player, kind: String) -> float:
	return Rules.STREAM if kind == "pee" and p.got("stream") else Rules.REACH + 0.3


## What one meal ruined by this player would cost the owner of this cart.
func ruin_costs(p: Player, kind: String, s: Stall) -> int:
	return _fine(s, Rules.POO_FINE if kind == "poo" or p.got("burrito") else Rules.POISON_FINE)


## What sabotage costs somebody: more for whoever has the target on them, and never more than they have.
func _fine(s: Stall, amount: int) -> int:
	return mini(amount * (Rules.TARGET_LOSES if s.slot == target else 1), s.money)


func _hold_done(slot: int) -> void:
	var p := players[slot]
	match p.hold_kind:
		"bin":
			bins[p.hold_index] -= 1
			if bins[p.hold_index] == 0:
				_emptied = p.hold_index
			if _spring_trap(p, p.hold_index):
				p.hold_kind = ""
				return
			p.carry = Rules.T_SCRAPS
			p.carry_count = Rules.CRATE_SERVINGS
			fx("dig", Town.BINS[p.hold_index].at + Vector3.UP)
		"pee", "poo", "nest":
			var victim := stalls[p.hold_index]
			var filth := 2 if p.hold_kind == "poo" or p.got("burrito") else 1
			if filth > victim.filth:
				victim.filth = filth
				victim.spoiler = slot
			note(slot, Text.of({"pee": "notes.peed", "poo": "notes.pooed", "nest": "notes.nested"}[p.hold_kind]))
			if p.rat:
				_smell_a_rat(victim, slot)
		"open":
			truck.open = true
			fx("door", truck_back())
			_note.rpc(Text.of("notes.truck_opened", {"name": title(slot)}), slot)
		"unload":
			truck.crates -= 1
			p.carry = Rules.T_FRESH
			p.carry_count = Rules.CRATE_SERVINGS
			fx("pickup", p.position + Vector3.UP)
			if truck.crates == 0:  # nothing left to deliver
				truck.wait = minf(truck.wait, 2.0)
		"dump":
			stalls[slot].dump()
			fx("dump", stalls[slot].position + Vector3.UP)
			if p.carry > 0:
				_load(slot)
				note(slot, Text.of("notes.swapped"))
			else:
				note(slot, Text.of("notes.dumped"))
	p.hold_kind = ""


func _pick(slot: int, index: int) -> void:
	var p := players[slot]
	var item := pickups[index]
	if item.kind not in ["crate", "weapon"] or pushed_by(slot) or p.rat and item.kind == "crate":
		return
	if not p.has_room():
		if p.held == 0:
			note(slot, Text.of("notes.pockets_full"))
			return
		_drop_held(p)
		index = pickups.find(item)
	if item.kind == "crate":
		p.carry = item.arg
		p.carry_count = item.count
	else:
		p.weapon = item.arg
		p.ammo = item.count * (2 if p.got("ammo") and not item.has("used") else 1)
		note(slot, Text.of("notes.picked_up", {"weapon": Rules.weapon_name(item.arg)}))
	fx("pickup", item.at)
	pickups.remove_at(index)


## Puts what is in hand on the ground, for anyone to take.
func _drop_held(p: Player) -> void:
	var item: Array = p.bag[p.held]
	if item[0] == Player.EMPTY:
		return
	pickups.append({"kind": "crate" if item[0] == Player.CRATE else "weapon", "arg": item[1], "at": town.nearest_free(p.position + p.aim() * 1.1 + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))), "owner": -1, "count": item[2], "used": true})
	p.bag[p.held] = [Player.EMPTY, 0, 0]
	p.held = 0
	fx("place", p.position)


# --- Fighting, host only -------------------------------------------------

func _targets(from: Vector3, dir: Vector3, reach: float, half_angle: float, skip: int) -> Dictionary:
	var out := {"players": [], "npcs": [], "stalls": [], "truck": false}
	var ahead := Vector3(dir.x, 0, dir.z).normalized()
	var inside := func(at: Vector3, fat: float) -> bool:
		var to := Vector3(at.x - from.x, 0, at.z - from.z)
		return absf(at.y - from.y) < 2.8 and (to.length() < 0.5 or to.length() < reach + fat and ahead.angle_to(to) < half_angle + fat / maxf(to.length(), 0.6))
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
	if p.gadget > 0 or p.swing_cooldown > 0.0 or p.carry > 0 or pushed_by(slot) or p.block > 0.0 or p.spewing():
		return
	_unmask(p)
	if p.weapon > 0:
		_fire(slot)
		return
	if p.rat:
		_bite(slot)
		return
	p.swing_cooldown = Rules.MELEE_COOLDOWN
	fx("swing", p.eye(), slot)
	var dir := p.aim()
	var hit := _targets(p.position, dir, Rules.MELEE_RANGE, 0.55, slot)
	for q: Player in hit.players:
		if hurt(q, Rules.MELEE_DAMAGE, slot, dir * 3.5 + Vector3.UP * 1.5):
			_pick_pocket(slot, q.slot)
	for n: Npc in hit.npcs:
		if _shrug_off(n):
			continue
		hurt_npc(n, Rules.MELEE_DAMAGE, slot, false, "hit", dir * 4.0 + Vector3.UP * 1.5)
	if hit.players.is_empty() and hit.npcs.is_empty():
		for s: Stall in hit.stalls:
			s.launch(Vector3(dir.x, 0, dir.z).normalized() * 3.0 + Vector3.UP * 2.6, 1)
			_wrecked(s, slot)
			fx("clang", s.position + Vector3.UP)
		if hit.truck:
			_dent_truck()
		elif hit.stalls.is_empty():
			_maul(p.position + Vector3(dir.x, 0, dir.z).normalized() * 1.2, 1.1, dir * 3.0 + Vector3.UP * 2.5)


## The first punches only annoy a customer: no harm done, nobody runs, and they keep their place in the queue.
func _shrug_off(n: Npc) -> bool:
	if n.kind != Npc.CUSTOMER or n.state == Npc.FLEE or n.shrugs >= Rules.SHRUGS:
		return false
	n.shrugs += 1
	n.grudge = Rules.SHRUG_SECONDS
	if n.state != Npc.SICK:
		n.emote = Npc.E_ANGRY
	fx("annoyed", n.position + Vector3(0, 1.3, 0))
	return true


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
			if p.active and p.slot != slot and p.state != Player.DEAD and flat(at, p.position) < 0.5 and at.y > p.position.y - 0.1 and at.y < p.position.y + p.tall():
				hurt(p, 26.0, slot, dir * 2.5, "hit", _shot_off(at.y - p.position.y))
				_fx_tracer.rpc(from + Vector3(0, -0.12, 0), at)
				return
		for n in npcs:
			if n.alive() and flat(at, n.position) < 0.5 and at.y < 1.9:
				hurt_npc(n, 26.0, slot, false, "hit", dir * 5.0, _shot_off(at.y))
				_fx_tracer.rpc(from + Vector3(0, -0.12, 0), at)
				return
		if at.y < 0.6 and _maul(at, 0.7, dir * 4.0 + Vector3.UP * 2.0):
			break
		if truck.on and flat(at, truck.at) < 1.6 and at.y < 3.0:
			_dent_truck()
			break
		if wall or at.y < 0.02:
			break
	_fx_tracer.rpc(from + Vector3(0, -0.12, 0), end)


## `how` is the effect that goes with it. Returns false if it did not get through.
func hurt(p: Player, damage: float, by: int, push := Vector3.ZERO, how := "hit", cuts := DICE) -> bool:
	if p.state == Player.DEAD or not p.active or winner >= 0:
		return false
	if p.block > 0.0 and by != p.slot:
		_parry(p, damage, by, push)
		return false
	if p.rat and not _road_kill:  # it only costs them the tail
		damage = 0.0
		_unrat(p)
	p.hp -= damage
	if p.hp <= 0.0 and p.got("roach") and p.roach <= 0.0:
		p.hp = Rules.ROACH_HP
		p.roach = Rules.ROACH_EVERY
		note(p.slot, Text.of("notes.roach"))
		fx("powerup", p.position + Vector3.UP)
	p.hold_kind = ""
	p.charge = -1.0
	_unmask(p)
	var cart := pushed_by(p.slot)
	if cart and cart != stalls[p.slot]:  # thieves need both hands
		cart.pusher = -1
	p.hurt_ago = 0.0
	p.attacker = by
	push_player(p, push)
	fx(how, p.position + Vector3(0, 1.3, 0), p.slot)
	if by >= 0:
		_hitmark(by)
	if p.hp <= 0.0:
		_kill(p, by, push, _wounds(damage, how) if cuts == DICE else cuts)
	return true


## What comes off somebody who was killed with one hit of this size. Nothing does if they burned or drowned in something.
func _wounds(damage: float, how := "hit") -> int:
	var cuts := 0
	if how == "hit":
		var luck := clampf((damage - 8.0) / 45.0, 0.0, 0.8)
		for i in 2:
			if randf() < luck:
				cuts |= 1 << randi_range(Ragdoll.HEAD, Ragdoll.SHIN_R)
	return cuts


## Bullets take what they hit.
func _shot_off(height: float) -> int:
	if height > 1.45:
		return 1 << Ragdoll.HEAD
	if height > 0.95:
		return 1 << [Ragdoll.ARM_L, Ragdoll.FOREARM_L, Ragdoll.ARM_R, Ragdoll.FOREARM_R].pick_random() if randf() < 0.5 else 0
	return 1 << [Ragdoll.LEG_L, Ragdoll.SHIN_L, Ragdoll.LEG_R, Ragdoll.SHIN_R].pick_random()


## Nothing left but bits.
func _to_bits() -> int:
	var cuts := Ragdoll.GIB
	for i in range(1, Ragdoll.PIECES):
		if i not in [Ragdoll.FOREARM_L, Ragdoll.FOREARM_R, Ragdoll.SHIN_L, Ragdoll.SHIN_R] or randf() < 0.5:
			cuts |= 1 << i
	return cuts


## The dead can still be hit.
func _maul(at: Vector3, reach: float, push: Vector3) -> bool:
	for n in npcs:
		if n.state == Npc.DEAD and n.corpse and not n.poison and flat(n.position, at) < reach:
			_fx_maul.rpc(n.index, n.corpse.limb(), push)
			return true
	return false


## Lee's noodles were spinning: whoever it was gets it back.
func _parry(p: Player, damage: float, by: int, push: Vector3) -> void:
	if p.parried <= 0.0:
		p.parried = 0.2
		fx("parry", p.position + Vector3(0, 1.2, 0), p.slot)
		if by >= 0:
			note(p.slot, Text.of("notes.parried"))
	if by >= 0 and players[by].block <= 0.0:
		var back := Vector3(-push.x, 0, -push.z).normalized() * minf(push.length(), 9.0)
		hurt(players[by], minf(damage, Rules.PARRY_MAX), p.slot, back + Vector3.UP * minf(push.length(), 3.0))


func push_player(p: Player, push: Vector3) -> void:
	if push == Vector3.ZERO:
		return
	if p.got("boned"):
		push *= Rules.FAT
	if p.is_bot or p.slot == my_slot:
		p.knock(push)
	else:
		var id: Variant = peers.find_key(p.slot)
		if id != null:
			_knock.rpc_id(id, push)


## Starts a leap, a dash or a ride on a noodle, on the computer that moves this player.
func _send_flying(p: Player, how: String, velocity: Vector3, seconds := 0.0) -> void:
	if p.is_bot or p.slot == my_slot:
		p.fly(how, velocity, seconds)
	else:
		var id: Variant = peers.find_key(p.slot)
		if id != null:
			_fly.rpc_id(id, how, velocity, seconds)


@rpc("authority", "reliable")
func _fly(how: String, velocity: Vector3, seconds: float) -> void:
	players[my_slot].fly(how, velocity, seconds)


func _kill(p: Player, by: int, push := Vector3.ZERO, cuts := 0) -> void:
	p.state = Player.DEAD
	p.deaths += 1
	p.state_time = minf(Rules.RESPAWN_BASE + Rules.RESPAWN_STEP * (p.deaths - 1), Rules.RESPAWN_MAX)
	for i in range(1, Player.BAG):
		p.held = i
		_drop_held(p)
	p.held = 0
	_unmask(p)
	_unrat(p)
	p.settle()
	_dash_again(p)
	if pushed_by(p.slot):
		pushed_by(p.slot).launch(Vector3(randf_range(-2, 2), 3, randf_range(-2, 2)), 0)
	_fx_corpse.rpc(p.slot, -1, push * (Rules.FAT if p.got("boned") else 1.0) + Vector3(p.velocity.x, 0, p.velocity.z) * 0.7, cuts)
	fx("giblets" if cuts & Ragdoll.GIB else "die", p.position + Vector3.UP)
	var victim := title(p.slot)
	if by >= 0 and by != p.slot:
		_note.rpc(Text.of("notes.killed", {"name": title(by), "victim": victim}), by)
	else:
		_note.rpc(Text.of("notes.run_over" if _road_kill else "notes.died", {"victim": victim}), p.slot)


func hurt_npc(n: Npc, damage: float, by: int, burst := false, how := "hit", push := Vector3.ZERO, cuts := DICE) -> void:
	if not n.alive():
		return
	n.hp -= damage
	fx(how, n.position + Vector3(0, 1.3, 0), -1)
	if by >= 0:
		_hitmark(by)
	_leave_queue(n)
	if n.hp <= 0.0:
		_kill_npc(n, by, burst, push, _wounds(damage, how) if cuts == DICE else cuts)
	elif n.kind == Npc.CUSTOMER:
		n.state = Npc.FLEE
		n.emote = Npc.E_SCARED
		n.timer = 5.0
		n.stop()
	_scare(n.position, 7.0)


func _kill_npc(n: Npc, by: int, burst := false, push := Vector3.ZERO, cuts := 0) -> void:
	_leave_queue(n)
	n.state = Npc.DEAD
	n.timer = Rules.BODY_SECONDS
	n.shove = Vector3.ZERO
	n.emote = Npc.E_NONE
	n.poison = burst
	# Only so many can lie around. The oldest makes room.
	var dead := npcs.filter(func(o: Npc) -> bool: return o.state == Npc.DEAD and o != n)
	if dead.size() >= Rules.BODIES_MAX:
		dead.sort_custom(func(a: Npc, b: Npc) -> bool: return a.timer < b.timer if a.timer != b.timer else a.corpse == null and b.corpse != null)  # not one that is still falling
		dead[0].state = Npc.OFF
	_dash_again(n)
	_fx_corpse.rpc(-1, n.index, push, _to_bits() if burst else cuts)
	fx("giblets" if burst else "die", n.position + Vector3.UP)
	if n.kind == Npc.BOMBER:
		n.state = Npc.OFF
		explode(n.position, 5.5, 85.0, by)
	elif n.kind == Npc.INSPECTOR and by >= 0:
		_note.rpc(Text.of("notes.inspector_dead", {"name": title(by)}), by)


func explode(at: Vector3, radius: float, damage: float, by: int, sauce := false) -> void:
	_fx_explode.rpc(at, sauce)
	for p in players:
		var d := flat(p.position, at)
		if p.active and d < radius:
			var away := Vector3(p.position.x - at.x, 0, p.position.z - at.z).normalized()
			hurt(p, damage * (1.0 - 0.7 * d / radius), by, away * 11.0 * (1.2 - d / radius) + Vector3.UP * 7.0, "hit", _to_bits())
	for n in npcs:
		if n.alive() and flat(n.position, at) < radius:
			hurt_npc(n, damage * (1.0 - 0.6 * flat(n.position, at) / radius), by, true, "hit", Vector3(n.position.x - at.x, 0, n.position.z - at.z).normalized() * 7.0 + Vector3.UP * 4.0)
	for s in stalls:
		var d := flat(s.position, at)
		if s.in_use and not s.flying and d < radius + 0.5:
			var away := Vector3(s.position.x - at.x, 0, s.position.z - at.z).normalized()
			s.launch(away * 7.5 + Vector3.UP * 8.0, 8)
			_wrecked(s, by)
	if truck.on and flat(truck.at, at) < radius + 1.0:
		_dent_truck()
	_scare(at, 16.0)


func _scare(at: Vector3, radius: float) -> void:
	for n in npcs:
		if n.kind == Npc.CUSTOMER and n.state in [Npc.WANDER, Npc.QUEUE, Npc.EAT, Npc.COMPLAIN] and flat(n.position, at) < radius:
			_leave_queue(n)
			if n.state == Npc.EAT and n.poison:
				continue
			n.state = Npc.FLEE
			n.emote = Npc.E_SCARED
			n.timer = randf_range(3.0, 5.0)
			n.stop()
			if randf() < 0.3:
				fx("scream", n.position)


# --- Augments, host only --------------------------------------------------
# Whoever reaches a level picks one of three. Some always work, the others go on one of three keys.

## Which tier everybody gets at each level. Decided once, at the start of the match.
func _roll_tiers() -> void:
	tiers.clear()
	for odds: Array in Rules.TIER_ODDS:
		var roll := randi() % 100
		tiers.append(Augments.BRONZE if roll < odds[0] else (Augments.SILVER if roll < odds[0] + odds[1] else Augments.GOLD))


## Something they do not have, that is not on the table, and that they did not see last time either, as long as there is enough left.
func _draw_augment(p: Player, tier: int, mean := false) -> int:
	var left := Augments.pool(p.who, tier, p.is_bot).filter(func(i: int) -> bool: return i not in p.augs and i not in p.offer)
	for passed: Array[int] in [p.shown + p.seen, p.shown]:
		var fresh := left.filter(func(i: int) -> bool: return i not in passed)
		var some := fresh.filter(_is_mean) if mean else []
		if some:
			return some.pick_random()
		if fresh:
			return fresh.pick_random()
	return -1


func _is_mean(augment: int) -> bool:
	return Augments.ALL[augment].has("mean")


func _make_offer(p: Player) -> void:
	p.offer.clear()
	p.shown.clear()
	p.rerolled = 0
	for i in Rules.OFFERS:
		var one := _draw_augment(p, tiers[p.chosen], i == 0)  # something for sabotage, to begin with
		if one >= 0:
			p.offer.append(one)
	p.offer.shuffle()
	p.shown.assign(p.offer)


## Swaps one of the three for another. Once for each of them.
func _reroll(slot: int, place: int) -> void:
	var p := players[slot]
	if place < 0 or place >= p.offer.size() or p.rerolled & (1 << place):
		return
	var others := range(p.offer.size()).filter(func(i: int) -> bool: return i != place)
	var one := _draw_augment(p, tiers[p.chosen], not others.any(func(i: int) -> bool: return _is_mean(p.offer[i])))
	if one < 0:
		return
	p.rerolled |= 1 << place
	p.offer[place] = one
	p.shown.append(one)


func _choose_augment(slot: int, place: int) -> void:
	var p := players[slot]
	if place < 0 or place >= p.offer.size():
		return
	var one := p.offer[place]
	p.seen.assign(p.shown)
	p.offer.clear()
	p.chosen += 1
	var luck := Augments.ALL[one].has("wild")
	while Augments.ALL[one].has("wild"):
		var better := Augments.pool(p.who, Augments.ALL[one].tier + 1, p.is_bot).filter(func(i: int) -> bool: return i not in p.augs)
		one = better.pick_random()
	grant(slot, one)
	fx("powerup", p.position + Vector3.UP)
	_note.rpc(Text.of("notes.augment_luck" if luck else "notes.augment", {"name": title(slot), "augment": Augments.title(one)}), slot)


func grant(slot: int, augment: int) -> void:
	var p := players[slot]
	var list := p.augs.duplicate()
	list.append(augment)
	p.set_augs(list)


## Everything a cook left lying around goes with them.
func _forget(p: Player) -> void:
	p.forget()
	for bin: int in _traps.keys():
		if _traps[bin] == p.slot:
			_traps.erase(bin)
	for i in range(pickups.size() - 1, -1, -1):
		if pickups[i].kind == "bomb" and pickups[i].owner == p.slot:
			pickups.remove_at(i)


## One of the three keys goes down.
func _power(slot: int, key: int) -> void:
	if key < 0 or key > 2 or players[slot].keys[key] < 0:
		return
	var p := players[slot]
	var what := Augments.ALL[p.keys[key]]
	if pushed_by(slot) or p.block > 0.0 or p.leap > 0.0 or p.spewing():
		return
	if what.id == "bomb" and p.armed:  # out comes the remote, or away it goes
		p.gadget = Player.NOTHING if p.gadget == Player.REMOTE else Player.REMOTE
		p.held = 0
		fx("select", p.position + Vector3.UP)
		return
	if what.id == "bomb" and p.gadget == Player.BOMB:  # letting go puts it away, hanging on does not
		if p.charge < 0.0:
			p.charge = 0.0
			p.charging = key
		return
	if what.id == "rat" and p.rat:
		_unrat(p)
		return
	if what.id == "disguise" and p.guise > 0:
		_unmask(p)
		return
	if p.waits[key] > 0.0 or p.charge >= 0.0 or what.has("hands") and p.carry > 0:
		return
	var dir := p.aim()
	var ahead := Vector3(-sin(p.rotation.y), 0, -cos(p.rotation.y))
	p.waits[key] = what.wait
	match what.id:
		"bomb":
			p.waits[key] = 0.0
			p.gadget = Player.BOMB
			p.held = 0
			p.hold_kind = ""
			fx("select", p.position + Vector3.UP)
		"shaker":
			p.gadget = Player.NOTHING
			p.waits[key] = 0.0
			p.charge = 0.0
			p.charging = key
		"shot": _throw_dog(slot)
		"slap": _slap(slot)
		"hook": _hook(slot)
		"curry": _throw_curry(slot)
		"smash":
			# As far as the spot he is looking at.
			var far := Rules.SMASH_FAR if dir.y > -0.1 else clampf(Player.EYE * Vector2(dir.x, dir.z).length() / -dir.y, 1.5, Rules.SMASH_FAR)
			p.leap = 4.0
			_send_flying(p, "leap", ahead * far * Player.GRAVITY / (2.0 * Rules.SMASH_RISE) + Vector3.UP * Rules.SMASH_RISE)
			fx("leap", p.position, slot)
		"spin":
			p.block = Rules.SPIN_SECONDS
			fx("spin", p.position + Vector3.UP, slot)
		"jet":
			p.jet = p.fuel >= 12.0
		"slide":
			p.dash = Rules.DASH_SECONDS + 0.2  # the host sees guests a moment late
			_send_flying(p, "dash", ahead * Rules.DASH_SPEED, Rules.DASH_SECONDS)
			fx("dash", p.position + Vector3.UP * 0.9, slot)
		"plane", "steam", "vomit", "relieve":
			_note.rpc(Text.of("notes.power_used", {"name": title(slot), "augment": Text.of("augments." + what.id)}), slot)
			fx("ult", p.eye(), p.keys[key])
			match what.id:
				"plane": _call_plane(slot, sight(p, dir, Rules.PLANE_REACH).at)
				"steam": _fx_steam.rpc(p.position, Rules.STEAM_SECONDS, slot)
				_:
					p.spew = Rules.VOMIT_SECONDS if what.id == "vomit" else Rules.RELIEVE_SECONDS
					p.held = 0
					p.beat = 0.0
		"disguise":
			p.waits[key] = 0.0
			p.guise = 1 + randi() % Person.LOOKS
			p.held = 0
			fx("poof", p.position + Vector3.UP)
		"rat":
			p.waits[key] = 0.0
			p.rat = true
			p.hold_kind = ""
			if p.carry > 0:
				p.held = 0
			fx("poof", p.position + Vector3(0, 0.4, 0))
		"trap":
			if not _set_trap(slot):
				p.waits[key] = 0.0
		"snitch":
			if not _call_inspector(slot):
				p.waits[key] = 0.0
		"review":
			if not _bad_review(slot):
				p.waits[key] = 0.0
		"mariachi":
			if not _serenade(slot):
				p.waits[key] = 0.0
	if what.has("loud"):
		_unmask(p)


## And up again, which only matters to what is held.
func _power_up(slot: int, key: int) -> void:
	var p := players[slot]
	if key < 0 or key > 2 or p.keys[key] < 0:
		return
	var what := Augments.ALL[p.keys[key]]
	if what.id == "jet":
		p.jet = false
	if p.charge < 0.0 or p.charging != key:
		return
	var held := p.charge
	p.charge = -1.0
	if p.state != Player.OK:
		return
	if what.id == "shaker":
		p.waits[key] = what.wait
		_spray(slot, held)
	elif what.id == "bomb":
		p.gadget = Player.NOTHING
		fx("select", p.position + Vector3.UP)


## Where a bomb goes if they put it down now: what they look at, as far as their arm reaches, and always on the ground.
func bomb_spot(p: Player) -> Vector3:
	var from := p.eye()
	var query := PhysicsRayQueryParameters3D.create(from, from + p.aim() * 12.0, 1)
	var struck := get_world_3d().direct_space_state.intersect_ray(query)
	var at: Vector3 = from + p.aim() * 12.0
	if struck:
		at = struck.position + struck.normal * (0.22 if struck.normal.y < 0.7 else 0.0)
	var way := Vector3(at.x - p.position.x, 0, at.z - p.position.z).limit_length(Rules.BOMB_REACH)
	return Vector3(p.position.x, 0, p.position.z) + way


## Out of their hands: put down there, or thrown where they look. Either way it waits for the remote.
func _leave_bomb(p: Player, thrown: bool, where: String) -> void:
	p.gadget = Player.NOTHING
	p.charge = -1.0
	p.armed = true
	var bomb := {"kind": "bomb", "arg": 0, "at": bomb_spot(p), "owner": p.slot, "count": 0}
	if thrown:
		bomb.at = p.eye() + p.aim() * 0.3
		bomb.v = p.aim() * Rules.BOMB_THROW + Vector3.UP * 2.5
		bomb.t = 0.0
		fx("swing", p.eye(), p.slot)
	else:
		var spot := where.split_floats(",")  # what they saw, as they may have turned round since
		if spot.size() == 2:
			var at := Vector3(spot[0], 0, spot[1])
			if at.is_finite() and flat(at, p.position) < Rules.BOMB_REACH + 1.5:
				bomb.at = at
		fx("place", bomb.at)
	pickups.append(bomb)
	fx("beep", bomb.at)


## A thrown bomb bounces off things and comes to rest on the ground, never on something that could drive off.
func _tick_bomb(m: Dictionary, delta: float) -> void:
	m.t += delta
	m.v.y -= Player.GRAVITY * delta
	var next: Vector3 = m.at + m.v * delta
	var struck := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(m.at, next, 1))
	if struck and struck.position.y > 0.25:
		m.at = struck.position + struck.normal * 0.06
		m.v = m.v.bounce(struck.normal) * 0.4
		if struck.normal.y > 0.7:  # off the roof
			var out := Vector3(m.v.x, 0, m.v.z)
			out = out.normalized() if out.length() > 0.1 else Vector3.RIGHT
			m.v = out * 2.2 + Vector3.UP * 1.0
	else:
		m.at = next
	m.at.x = clampf(m.at.x, 0.5 - Town.HALF_X, Town.HALF_X - 0.5)
	m.at.z = clampf(m.at.z, 0.5 - Town.HALF_Z, Town.HALF_Z - 0.5)
	if m.at.y <= 0.0:
		m.at.y = 0.0
		if m.v.y < -2.0:
			fx("clang", m.at)
			m.v = Vector3(m.v.x * 0.5, -m.v.y * 0.3, m.v.z * 0.5)
		else:
			m.erase("v")
	elif m.t > 5.0:
		m.at = town.nearest_free(m.at)
		m.erase("v")


## The bomb goes off where it was left.
func _set_off(p: Player) -> void:
	p.armed = false
	p.gadget = Player.NOTHING
	p.waits[p.key_of("bomb")] = Augments.ALL[Augments.find("bomb")].wait
	for i in range(pickups.size() - 1, -1, -1):
		if pickups[i].kind == "bomb" and pickups[i].owner == p.slot:
			var at: Vector3 = pickups[i].at
			pickups.remove_at(i)
			explode(at, Rules.BOMB_RADIUS, Rules.BOMB_DAMAGE, p.slot)
			return


## Or in their hands, if they hang on to it.
func _tick_fuse(p: Player, before: float) -> void:
	if int(before * 6.0) != int(p.charge * 6.0):
		fx("beep", p.eye())
	if p.charge < Rules.BOMB_HOLD:
		return
	p.charge = -1.0
	p.gadget = Player.NOTHING
	p.waits[p.charging] = Augments.ALL[p.keys[p.charging]].wait
	explode(p.position, Rules.BOMB_RADIUS + 1.0, 120.0, p.slot)


func _unmask(p: Player) -> void:
	if p.guise == 0:
		return
	p.guise = 0
	p.waits[p.key_of("disguise")] = Augments.ALL[Augments.find("disguise")].wait
	fx("poof", p.position + Vector3.UP)


func _unrat(p: Player) -> void:
	if not p.rat:
		return
	p.rat = false
	p.waits[p.key_of("rat")] = Augments.ALL[Augments.find("rat")].wait
	fx("poof", p.position + Vector3(0, 0.4, 0))


## Ankles. Customers want nothing more to do with this place. With nobody in the way, the food on a cart will do.
func _bite(slot: int) -> void:
	var p := players[slot]
	p.swing_cooldown = Rules.MELEE_COOLDOWN
	var dir := p.aim()
	fx("bite", p.eye(), slot)
	var hit := _targets(p.position, dir, Rules.BITE_REACH, 0.8, slot)
	for q: Player in hit.players:
		if hurt(q, Rules.BITE_DAMAGE, slot, dir * 1.5):
			_pick_pocket(slot, q.slot)
	for n: Npc in hit.npcs:
		hurt_npc(n, 3.0, slot, false, "annoyed")
	if hit.players.is_empty() and hit.npcs.is_empty():
		for s: Stall in hit.stalls:
			if s.eat(Rules.GNAW):
				fx("gnaw", s.position + Vector3.UP)
				_smell_a_rat(s, slot)


## Bots leave rats alone, until one of them notices who is at their food.
func _smell_a_rat(s: Stall, by: int) -> void:
	if bots.has(s.slot):
		bots[s.slot].bitten(by)


func _pick_pocket(slot: int, from: int) -> void:
	if players[slot].got("sticky"):
		var lost := _rob(stalls[from], Rules.STICKY)
		if lost > 0:
			fx("cash", players[from].position, -lost)


## Money that somebody loses to sabotage is gone: it makes nobody else any richer. Returns how much.
func _rob(s: Stall, amount: int) -> int:
	var lost := _fine(s, amount)
	s.money -= lost
	return lost


## One star. The richest of the others gets no customers for a while.
func _bad_review(slot: int) -> bool:
	var rival := leader(slot)
	if rival < 0:
		return false
	stalls[rival].shunned = clock + Rules.REVIEW_SECONDS
	_send_queue_away(rival)
	note(rival, Text.of("notes.reviewed", {"seconds": int(Rules.REVIEW_SECONDS)}))
	note(slot, Text.of("notes.review_sent", {"name": title(rival)}))
	return true


## Somebody who ate what a rival did to the food is no more. That costs the cook.
func _blown_up(n: Npc) -> void:
	var s := stalls[n.owner_slot]
	var by := n.spoiler
	var lost := _rob(s, Rules.POO_FINE if n.filth == 2 else Rules.POISON_FINE)
	if bots.has(s.slot):
		bots[s.slot].suspect()
	note(s.slot, Text.of("notes.exploded", {"fine": Rules.cash(lost)}))
	if by < 0 or not players[by].active:
		return
	note(by, Text.of("notes.your_work", {"name": title(s.slot), "fine": Rules.cash(lost)}))
	if not players[by].got("outbreak") or n.caught:
		return
	var near := npcs.filter(func(o: Npc) -> bool: return o != n and o.kind == Npc.CUSTOMER and o.state in [Npc.WANDER, Npc.QUEUE, Npc.FLEE] and o.stairs <= 0.0 and flat(o.position, n.position) < Rules.OUTBREAK_REACH)
	near.sort_custom(func(a: Npc, b: Npc) -> bool: return flat(a.position, n.position) < flat(b.position, n.position))
	for o: Npc in near.slice(0, Rules.OUTBREAK):
		_leave_queue(o)
		o.stop()
		o.state = Npc.SICK
		o.timer = Npc.SICK_SECONDS
		o.emote = Npc.E_SICK
		o.poison = true
		o.filth = n.filth
		o.owner_slot = n.owner_slot
		o.spoiler = by
		o.caught = true


## Puts the target on whoever is ahead, and lets everybody know when somebody has nearly won.
func _tick_race() -> void:
	var first := leader()
	if first < 0 or stalls.filter(func(s: Stall) -> bool: return s.in_use).size() < 2:
		target = -1
		return
	var held := target >= 0 and stalls[target].in_use
	if stalls[first].money < Rules.TARGET_FROM:
		target = -1
	elif first != target and (not held or stalls[first].money >= stalls[target].money + Rules.TARGET_LEAD):
		target = first
		_note.rpc(Text.of("notes.target", {"name": title(first)}), first)
	for s in stalls:
		var share := float(s.money) / Rules.WIN_MONEY if s.in_use else 0.0
		if share >= Rules.ALMOST and not _warned[s.slot]:
			_warned[s.slot] = true
			_about_to_win.rpc(s.slot)
		elif share < Rules.ALMOST_AGAIN:
			_warned[s.slot] = false


@rpc("authority", "reliable", "call_local")
func _about_to_win(slot: int) -> void:
	var how := {"name": title(slot), "money": Rules.cash(roundi(Rules.WIN_MONEY * Rules.ALMOST))}
	if slot == my_slot:
		_announce(Text.of("events.almost_you", how), Text.of("events.almost_you_small", how))
	else:
		_announce(Text.of("events.almost", how), Text.of("events.almost_small", how))


## The trash somebody is standing next to, or -1.
func _bin_by(p: Player) -> int:
	var best := -1
	for i in bins.size():
		var far := flat(p.position, Town.BINS[i].at)
		if far < 2.8 and (best < 0 or far < flat(p.position, Town.BINS[best].at)):
			best = i
	return best


## Whoever digs in this one next is in for a surprise. An empty one will do: it goes off when there is something in it again.
func _set_trap(slot: int) -> bool:
	var p := players[slot]
	var bin := _bin_by(p)
	if bin < 0 or _traps.get(bin, -1) == slot:
		note(slot, Text.of("notes.trap_where" if bin < 0 else "notes.trap_again"))
		return false
	_disarm(bin)  # if a rival had the same idea
	_traps[bin] = slot
	p.trap = bin
	note(slot, Text.of("notes.trap_set" if bins[bin] > 0 else "notes.trap_set_empty"))
	fx("select", p.position + Vector3.UP)
	return true


## Returns true if that was the last thing they dug up for now.
func _spring_trap(p: Player, bin: int) -> bool:
	var by: int = _traps.get(bin, p.slot)
	if by == p.slot:
		return false
	_disarm(bin)
	note(by, Text.of("notes.trap_sprung", {"name": title(p.slot)}))
	explode(Town.BINS[bin].at, Rules.TRAP_RADIUS, Rules.TRAP_DAMAGE, by)
	return true


func _disarm(bin: int) -> void:
	if _traps.has(bin):
		var p := players[_traps[bin]]
		if p.trap == bin:
			p.trap = -1
		_traps.erase(bin)


## Somebody has made a phone call about the richest of the others.
func _call_inspector(slot: int) -> bool:
	var rival := leader(slot)
	if rival < 0:
		return false
	var n := _find_npc(Npc.INSPECTOR)
	if n == null or n.state != Npc.WANDER:
		n = _spawn_special(Npc.INSPECTOR)
	if n == null:
		return false
	n.stall = rival
	n.pause = 2.0
	n.stop()
	_note.rpc(Text.of("notes.inspector"), -1)
	return true


## Every customer around forgets what they were queueing for.
func _serenade(slot: int) -> bool:
	var p := players[slot]
	if not stalls[slot].usable():
		return false
	fx("mariachi", p.position + Vector3.UP)
	var crowd := npcs.filter(func(n: Npc) -> bool: return n.kind == Npc.CUSTOMER and n.state in [Npc.WANDER, Npc.QUEUE] and n.stall != slot and n.stairs <= 0.0 and flat(n.position, p.position) < Rules.MARIACHI_REACH)
	crowd.sort_custom(func(a: Npc, b: Npc) -> bool: return flat(a.position, p.position) < flat(b.position, p.position))
	for n: Npc in crowd:
		if _queues[slot].size() >= Rules.QUEUE_MAX:
			break
		_leave_queue(n)
		_join_queue(n, slot)
		n.emote = Npc.E_HAPPY
	return true


## What anybody with augments has going on all the time.
func _tick_augments(p: Player, delta: float) -> void:
	for k in 3:
		p.waits[k] = maxf(p.waits[k] - delta, 0.0)
	if p.offer.is_empty() and p.chosen < mini(p.level() - 1, tiers.size()):
		_make_offer(p)
	p.roach = maxf(p.roach - delta, 0.0)
	if p.got("kit") and not stalls[p.slot].carried and not stalls[p.slot].flying:
		p.kit += delta
		if p.kit >= Rules.KIT_EVERY:
			p.kit = 0.0
			var at := town.nearest_free(stalls[p.slot].station() + stalls[p.slot].basis.x * 1.3)
			pickups.append({"kind": "crate", "arg": Rules.T_FRESH, "at": at, "owner": -1, "count": Rules.CRATE_SERVINGS})
			fx("place", at)
			note(p.slot, Text.of("notes.delivered"))


## The cart somebody has hold of: usually their own.
func pushed_by(slot: int) -> Stall:
	for s in stalls:
		if s.in_use and s.pusher == slot:
			return s
	return null


## A cart that this player could walk off with, or -1.
func stealable(p: Player) -> int:
	if p.got("thief") and not p.rat:
		for s in stalls:
			if s.slot != p.slot and s.usable() and flat(s.position, p.position) < Rules.REACH:
				return s.slot
	return -1


## Where somebody who died comes back: out of the subway or round a corner, not at their cart, and away from everybody else.
func _way_back(p: Player) -> Vector3:
	var ways: Array = [Npc.doorway(0), Npc.doorway(1)] + Array(Town.EXITS)
	ways = ways.filter(func(at: Vector3) -> bool: return flat(at, stalls[p.slot].position) > Rules.RESPAWN_AWAY)
	ways.shuffle()
	var best: Vector3 = ways[0]
	var most := -1.0
	for at: Vector3 in ways:
		var room := 999.0
		for o in players:
			if o != p and o.active and o.state != Player.DEAD:
				room = minf(room, flat(o.position, at))
		if room > most:
			most = room
			best = at
	return town.nearest_free(best)


## Points towards the next level.
func _learn(slot: int, points: float) -> void:
	var p := players[slot]
	var before := p.level()
	p.xp += points
	if p.level() > before:
		fx("level", p.position + Vector3(0, 1.4, 0), p.level())
		_note.rpc(Text.of("notes.level", {"name": title(slot), "level": p.level()}), slot)


## What somebody is looking at: {at, what}. `what` is null if there is nothing that close.
func sight(p: Player, dir: Vector3, reach: float, through_own_cart := false) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(p.eye(), p.eye() + dir * reach)
	var skip: Array[RID] = []
	for q in players:
		skip.append(q.get_rid())
	if through_own_cart:
		skip.append(stalls[p.slot].body.get_rid())
	query.exclude = skip
	var struck := get_world_3d().direct_space_state.intersect_ray(query)
	if struck.is_empty():
		return {"at": query.to, "what": null}
	return {"at": struck.position, "what": (struck.collider as Node).get_parent()}


## Everybody close to a line, nearest first.
func _along(from: Vector3, to: Vector3, width: float, skip: int) -> Array:
	var found: Array = []
	var crowd: Array[Node3D] = []
	for q in players:
		if q.active and q.slot != skip and q.state != Player.DEAD:
			crowd.append(q)
	for n in npcs:
		if n.alive():
			crowd.append(n)
	for somebody: Node3D in crowd:
		if flat(Geometry3D.get_closest_point_to_segment(somebody.position + Vector3.UP, from, to), somebody.position) > width + 1.0:
			continue
		for height: float in [0.4, 1.0, 1.6]:
			var at := somebody.position + Vector3(0, height, 0)
			if at.distance_to(Geometry3D.get_closest_point_to_segment(at, from, to)) < width:
				found.append([from.distance_to(at), somebody])
				break
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return found.map(func(f: Array) -> Node3D: return f[1])


## Frank's other sausage. A small one, but you do drop what you are doing.
func _throw_dog(slot: int) -> void:
	var p := players[slot]
	var from := p.eye() + p.aim() * 0.5
	var v := p.aim() * Rules.SHOT_SPEED
	_shells.append({"at": from, "v": v, "by": slot, "t": 0.0, "dog": true})
	_fx_dog.rpc(from, v, slot)


func _dog_lands(at: Vector3, v: Vector3, by: int) -> void:
	fx("glizzy", at)
	var push := v.normalized() * 4.0 + Vector3.UP * 2.0
	for q in players:
		if q.active and q.slot != by and q.state != Player.DEAD and flat(q.position, at) < 0.9 and absf(q.position.y + 1.0 - at.y) < 1.3:
			hurt(q, Rules.SHOT_DAMAGE, by, push, "glizzied")
			_drop_cart(q)
			return
	for n in npcs:
		if n.alive() and flat(n.position, at) < 0.9 and at.y < 2.2:
			hurt_npc(n, Rules.SHOT_DAMAGE, by, false, "annoyed", push)
			return


## Frank's sausage: everyone in front of him goes flying.
func _slap(slot: int) -> void:
	var p := players[slot]
	var dir := p.aim()
	fx("boing", p.eye(), slot)
	var hit := _targets(p.position, dir, Rules.SLAP_REACH, 1.1, slot)
	var push := Vector3(dir.x, 0, dir.z).normalized() * 12.0 + Vector3.UP * 5.0
	for q: Player in hit.players:
		hurt(q, Rules.SLAP_DAMAGE, slot, push)
	for n: Npc in hit.npcs:
		hurt_npc(n, Rules.SLAP_DAMAGE, slot, false, "hit", push)
		n.shove = push
	for s: Stall in hit.stalls:
		s.launch(push * 0.5, 3)
		_wrecked(s, slot)
		fx("clang", s.position + Vector3.UP)
	if hit.truck:
		_dent_truck()


func _on_landed(p: Player) -> void:
	if p.slot == my_slot:
		send("landed")
	elif p.is_bot and multiplayer.is_server():
		_smash(p.slot)


## Frank comes down.
func _smash(slot: int) -> void:
	var p := players[slot]
	if p.leap <= 0.0:
		return
	p.leap = 0.0
	if p.state != Player.OK:
		return
	fx("slam", p.position, slot)
	var force := func(at: Vector3) -> float: return 1.0 - 0.55 * flat(at, p.position) / Rules.SMASH_RADIUS
	var away := func(at: Vector3) -> Vector3: return Vector3(at.x - p.position.x, 0, at.z - p.position.z).normalized()
	for q in players:
		if q.active and q != p and absf(q.position.y - p.position.y) < 2.0 and flat(q.position, p.position) < Rules.SMASH_RADIUS:
			hurt(q, Rules.SMASH_DAMAGE * force.call(q.position), slot, away.call(q.position) * 13.0 * force.call(q.position) + Vector3.UP * 6.0)
	for n in npcs:
		if n.alive() and p.position.y < 2.0 and flat(n.position, p.position) < Rules.SMASH_RADIUS:
			var push: Vector3 = away.call(n.position) * 13.0 * force.call(n.position)
			hurt_npc(n, Rules.SMASH_DAMAGE * force.call(n.position), slot, false, "hit", push + Vector3.UP * 5.0)
			n.shove = push
	for s in stalls:
		if s.in_use and s.slot != slot and not s.flying and p.position.y < 2.0 and flat(s.position, p.position) < Rules.SMASH_RADIUS:
			s.launch(away.call(s.position) * 5.0 + Vector3.UP * 6.0, 4)
			_wrecked(s, slot)
			fx("clang", s.position + Vector3.UP)
	if truck.on and truck_gap(p.position) < 2.0:
		_dent_truck()
	_scare(p.position, 9.0)


## Lee's noodle brings people to him, and him to everything else.
func _hook(slot: int) -> void:
	var p := players[slot]
	var from := p.eye()
	var seen := sight(p, p.aim(), Rules.HOOK_REACH)
	var end: Vector3 = seen.at
	var caught := _along(from, end, 0.6, slot)
	if caught:
		var prey: Node3D = caught[0]
		end = prey.position + Vector3.UP
		var to := Vector3(p.position.x - prey.position.x, 0, p.position.z - prey.position.z)
		var pull := to.normalized() * maxf(to.length() - 1.7, 0.0) * Rules.PUSH_FADE
		if prey is Player:
			var q: Player = prey
			var behind := Vector3(-sin(q.rotation.y), 0, -cos(q.rotation.y)).dot(-to.normalized()) > 0.45
			if hurt(q, Rules.HOOK_DAMAGE, slot) and q.state != Player.DEAD:
				_drop_cart(q)
				push_player(q, pull / (Rules.FAT if q.got("boned") else 1.0) + Vector3.UP * (3.0 + maxf(p.position.y - q.position.y, 0.0) * 2.0))
				if behind and q.state == Player.OK:
					q.state = Player.TIED
					q.state_time = Rules.HOOK_TIED
					note(slot, Text.of("notes.tied"))
		else:
			hurt_npc(prey as Npc, Rules.HOOK_DAMAGE, slot)
			(prey as Npc).shove = pull
	elif seen.what is Stall and seen.what.slot != slot:
		var s: Stall = seen.what
		if s.in_use and not s.flying:
			s.launch((p.position - s.position).normalized() * 5.0 + Vector3.UP * 4.0, 2)
			_wrecked(s, slot)
			fx("clang", s.position + Vector3.UP)
	elif seen.what:
		var way := end - (p.position + Vector3.UP)
		_send_flying(p, "hook", way.normalized() * Rules.HOOK_SPEED, maxf(way.length() - 0.5, 0.0) / Rules.HOOK_SPEED)
	else:
		p.waits[p.key_of("hook")] *= 0.4  # hit nothing at all
	_fx_hook.rpc(slot, end)


## Raj's ladle. Works out where it comes down, then leaves the puddle there.
func _throw_curry(slot: int) -> void:
	var p := players[slot]
	var from := p.eye() + p.aim() * 0.4 - Vector3(0, 0.2, 0)
	var speed := p.aim() * 13.0 + Vector3.UP * 2.5
	var at := from
	var v := speed
	var time := 0.0
	var space := get_world_3d().direct_space_state
	while time < 2.5:
		var next := at + v * 0.04
		var query := PhysicsRayQueryParameters3D.create(at, next)
		query.exclude = [p.get_rid()]
		var struck := space.intersect_ray(query)
		time += 0.04
		if struck:
			at = struck.position if struck.normal.y > 0.7 and not struck.collider is Player and not struck.collider.get_parent() is Stall else town.nearest_free(at)
			break
		if npcs.any(func(n: Npc) -> bool: return n.alive() and next.y < 1.8 and flat(n.position, next) < 0.6):
			at = Vector3(next.x, 0, next.z)
			break
		at = next
		v.y -= Player.GRAVITY * 0.04
	_fx_lob.rpc(from, speed, time, slot)
	_later.append({"t": time, "call": _pour.bind(at, slot)})


func _pour(at: Vector3, slot: int) -> void:
	_puddles.append({"at": at, "t": Rules.CURRY_SECONDS, "beat": 0.5, "by": slot})
	_fx_puddle.rpc(at, Rules.CURRY_SECONDS)
	for q in players:
		if q.active and q.slot != slot and absf(q.position.y - at.y) < 1.5 and flat(q.position, at) < 1.3:
			hurt(q, Rules.CURRY_DAMAGE, slot, Vector3.ZERO, "burn")
	for s in stalls:
		if s.in_use and s.slot != slot and flat(s.position, at) < Rules.CURRY_RADIUS + 1.0:
			_wrecked(s, slot)


func _tick_puddles(delta: float) -> void:
	for i in range(_puddles.size() - 1, -1, -1):
		var c := _puddles[i]
		c.t -= delta
		c.beat -= delta
		var burns: bool = c.beat <= 0.0
		if burns:
			c.beat = 0.5
		for p in players:
			if p.active and p.slot != c.by and p.state != Player.DEAD and absf(p.position.y - c.at.y) < 0.6 and flat(p.position, c.at) < Rules.CURRY_RADIUS and not p.got("stomach"):
				p.slow = 0.35
				if burns:
					hurt(p, Rules.CURRY_BURN * 0.5, c.by, Vector3.ZERO, "burn")
		for n in npcs:
			if n.alive() and c.at.y < 0.6 and not (n.kind == Npc.ZOMBIE and n.owner_slot == c.by) and flat(n.position, c.at) < Rules.CURRY_RADIUS:
				n.slow = 0.35
				if burns:
					hurt_npc(n, Rules.CURRY_BURN * 0.5, c.by, false, "burn")
		if c.t <= 0.0:
			_puddles.remove_at(i)


## Tito lets go of the salsa bottle.
func _spray(slot: int, shaken: float) -> void:
	var p := players[slot]
	var power := Rules.shaken(shaken)
	var dir := p.aim()
	var ahead := Vector3(dir.x, 0, dir.z).normalized()
	_fx_spray.rpc(p.eye() + dir * 0.4 - Vector3(0, 0.15, 0), dir, power, slot)
	var hit := _targets(p.position, dir, 3.5 + 5.0 * power, 0.42, slot)
	var push := ahead * Rules.fly_distance(shaken) * Rules.PUSH_FADE + Vector3.UP * (2.5 + 6.5 * power)
	var damage := 6.0 + 30.0 * power
	for q: Player in hit.players:
		hurt(q, damage, slot, push)
	for n: Npc in hit.npcs:
		hurt_npc(n, damage, slot, false, "hit", push)
		n.shove = push
	for s: Stall in hit.stalls:
		s.launch(ahead * (3.0 + 9.0 * power) + Vector3.UP * (2.0 + 4.0 * power), roundi(6 * power))
		_wrecked(s, slot)
	if hit.truck:
		_dent_truck()
	push_player(p, -ahead * 8.0 * power)


## Everyone Tito slides through gets hurt once.
func _tick_dash(p: Player, delta: float) -> void:
	for somebody: Node3D in p.dashed.keys():
		p.dashed[somebody] -= delta
		if p.dashed[somebody] <= 0.0:
			p.dashed.erase(somebody)
	if p.dash <= 0.0:
		return
	p.dash -= delta
	var ahead := Vector3(-sin(p.rotation.y), 0, -cos(p.rotation.y))
	for somebody: Node3D in _along(p.position + Vector3.UP, p.position + Vector3.UP + ahead * 0.3, 1.0, p.slot):
		if p.dashed.has(somebody):
			continue
		p.dashed[somebody] = Rules.DASH_MEMORY
		if somebody is Player:
			hurt(somebody as Player, Rules.DASH_DAMAGE, p.slot, ahead * 5.0 + Vector3.UP * 3.0)
		else:
			hurt_npc(somebody as Npc, Rules.DASH_DAMAGE, p.slot, false, "hit", ahead * 7.0 + Vector3.UP * 3.0)
			(somebody as Npc).shove = ahead * 5.0


## Somebody died. If Tito slid into them just now, the next slide is free.
func _dash_again(dead: Node3D) -> void:
	for p in players:
		var k := p.key_of("slide")
		if p.dashed.erase(dead) and k >= 0 and p.waits[k] > 0.0:
			p.waits[k] = 0.0
			note(p.slot, Text.of("notes.dash_again"))
			fx("powerup", p.position + Vector3.UP)


## Raj's vomit and Tito's jet: a straight line through everyone, ten times a second.
func _tick_spew(p: Player, delta: float) -> void:
	p.beat -= delta
	if p.beat > 0.0 or not p.spewing():
		return
	p.beat += 0.1
	var sick := p.who == Rules.RAJ
	var dir := p.aim()
	var ahead := Vector3(dir.x, 0, dir.z).normalized()
	var seen := sight(p, dir, Rules.VOMIT_REACH if sick else Rules.PEE_REACH, true)
	var damage := (Rules.VOMIT_DAMAGE if sick else Rules.PEE_DAMAGE) * 0.1
	var push := ahead * (0.8 if sick else Rules.PEE_PUSH)
	for somebody: Node3D in _along(p.eye(), seen.at, 0.75, p.slot):
		if somebody is Player:
			hurt(somebody as Player, damage, p.slot, push, "puked" if sick else "peed")
		else:
			hurt_npc(somebody as Npc, damage, p.slot, false, "puked" if sick else "peed", push * 2.0)
			(somebody as Npc).shove += push * (1.0 if sick else 1.4)
	if int(p.spew * 2.0) == int((p.spew + 0.1) * 2.0):
		return
	if seen.what is Stall and seen.what.in_use and not seen.what.flying:  # twice a second
		var s: Stall = seen.what
		s.launch(ahead * (2.0 if sick else 4.5) + Vector3.UP * 2.5, 1)
		_wrecked(s, p.slot)
	elif seen.what == _truck_node:
		_dent_truck()


## Is this player in the steam, without being the one who made it?
func steamed(p: Player) -> bool:
	return steam.left > 0.0 and p.slot != steam.by and flat(p.position, steam.at) < Rules.STEAM_RADIUS


func _drop_cart(p: Player) -> void:
	var cart := pushed_by(p.slot)
	if cart:
		cart.pusher = -1


# --- Queues, host only ---------------------------------------------------

func queue(slot: int) -> Array:
	return _queues[slot]


func _leave_queue(n: Npc) -> void:
	if n.stall >= 0 and n.kind != Npc.INSPECTOR and not (n.kind == Npc.BOMBER and n.state == Npc.HUNT):
		_queues[n.stall].erase(n.index)
		n.stall = -1


## Somebody hit a cart, or walked off with it. The queue leaves, and if it was a rival, some of the takings are gone.
func _wrecked(s: Stall, by: int) -> void:
	_send_queue_away(s.slot)
	if by < 0 or by == s.slot or clock < s.spared:
		return
	var fine := _rob(s, Rules.CART_FINE * (Rules.TILL if players[by].got("till") else 1))
	if fine <= 0:
		return
	s.spared = clock + Rules.CART_FINE_SECONDS
	fx("cash", s.position, -fine)
	note(s.slot, Text.of("notes.cart_hit", {"name": title(by), "fine": Rules.cash(fine)}))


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


## What a district pays compared with the menu.
func going_rate(district: int) -> float:
	return lerpf(Rules.APPETITE_LOW, Rules.APPETITE_HIGH, appetite[district]) * (Rules.RUSH if district in hotspot_ids else 1.0) * (2.0 if double_left > 0.0 else 1.0)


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
			_send_pose.rpc_id(1, me.position, me.rotation.y, me.pitch, me.ducking)
		return
	if winner < 0:
		_simulate(delta)
	if send_now and peers.size() > 1:
		_send_snapshot()


func _simulate(delta: float) -> void:
	clock += delta
	_tick_race()
	for i in range(_later.size() - 1, -1, -1):
		_later[i].t -= delta
		if _later[i].t <= 0.0:
			var what: Callable = _later[i].call
			_later.remove_at(i)
			what.call()
	for i in appetite.size():
		appetite[i] = minf(appetite[i] + delta / Rules.APPETITE_SECONDS, 1.0)
	_hotspot_timer += delta
	if _hotspot_timer > Rules.HOTSPOT_SECONDS:
		_hotspot_timer = 0.0
		var fresh := range(Town.HOTSPOTS.size()).filter(func(i: int) -> bool: return i not in hotspot_ids)
		_set_hotspots(hotspot_ids[1], fresh.pick_random())
		appetite[hotspot_ids[1]] = 1.0
		_note.rpc(Text.of("notes.rush", {"place": Town.place_name(hotspot_ids[1]).trim_prefix("THE ")}), -1)
	for slot: int in bots:
		(bots[slot] as Bot).tick(delta)
	for p in players:
		if p.active:
			_tick_player(p, delta)
	for s in stalls:
		if not s.in_use:
			continue
		if s.carried:
			_push_cart(s, players[s.pusher])
		if s.swept != 0.0:
			_whirl_cart(s, delta)
		var was_flying := s.flying
		s.tick(delta, town)
		if was_flying and not s.flying:
			s.position = _landing_spot(s)
	_tick_clouds(delta)
	_tick_puddles(delta)
	_tick_shells(delta)
	_tick_people(delta)
	_tick_pickups(delta)
	_tick_truck(delta)
	_tick_events(delta)
	_tick_chaos(delta)
	_tick_bins(delta)
	_tick_guns(delta)
	_tick_cars(delta)


func _push_cart(s: Stall, p: Player) -> void:
	s.position = _before(p, p.position)
	s.rotation.y = p.rotation.y


## Where a cart is while it is being pushed by someone standing there.
func _before(p: Player, at: Vector3) -> Vector3:
	var ahead := Vector3(-sin(p.rotation.y), 0, -cos(p.rotation.y))
	var reach := 1.6
	while reach > 0.5 and not town.is_free(at + ahead * (reach + 0.5)):
		reach -= 0.2
	return Vector3(at.x, 0, at.z) + ahead * reach


func _tick_player(p: Player, delta: float) -> void:
	_tick_augments(p, delta)
	p.swing_cooldown = maxf(p.swing_cooldown - delta, 0.0)
	p.hurt_ago += delta
	p.dose = maxf(p.dose - delta * 0.4, 0.0)
	p.pushing = pushed_by(p.slot) != null
	p.cooking = flat(p.position, stalls[p.slot].station()) < 1.0 and not queue(p.slot).is_empty()
	p.spew = maxf(p.spew - delta, 0.0)
	p.block = maxf(p.block - delta, 0.0)
	p.parried = maxf(p.parried - delta, 0.0)
	p.slow = maxf(p.slow - delta, 0.0)
	p.leap = maxf(p.leap - delta, 0.0)
	_tick_dash(p, delta)
	if p.state != Player.OK:
		p.jet = false
		p.state_time -= delta
		if p.state_time <= 0.0:
			if p.state == Player.DEAD:
				var back := _way_back(p)
				p.respawn(back)
				_move(p, back)
			elif p.state == Player.SWEPT:
				p.state = Player.OK
				_move(p, _far_from(p.position) + Vector3(0, 13, 0))
				fx("scream", p.position)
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
		if not p.shaking():
			_tick_fuse(p, before)
		elif int(before / 0.22) != int(p.charge / 0.22):
			fx("shake", p.eye())
	if p.spew > 0.0:
		_tick_spew(p, delta)
	if p.jet:
		p.fuel -= delta * Rules.JET_BURN
		p.beat -= delta
		if p.fuel <= 0.0 or p.pushing:
			p.fuel = maxf(p.fuel, 0.0)
			p.jet = false
		elif p.beat <= 0.0 and p.position.y < 3.5:
			p.beat = 0.35
			_clouds.append({"at": p.position, "t": 5.0, "by": p.slot})
			_fx_gas.rpc(Vector3(p.position.x, 0, p.position.z), 5.0)
			_scare(p.position, 4.0)
	else:
		p.fuel = minf(p.fuel + delta * Rules.JET_REFILL, 100.0)
	# Power-ups are collected by walking over them.
	for i in range(pickups.size() - 1, -1, -1):
		var item := pickups[i]
		if item.kind in POWERUPS and flat(item.at, p.position) < 1.1:
			var which := POWERUPS.find(item.kind)
			var ups := stalls[p.slot].ups
			ups[which] = mini(ups[which] + 1, Rules.POWERUP_MAX)
			note(p.slot, Text.of("notes.power_" + item.kind))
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
			if c.by != p.slot and not p.got("stomach") and p.position.y < 2.5 and flat(c.at, p.position) < 1.9:
				p.dose += delta * 1.4
				if p.dose > 1.3:
					p.dose = 0.0
					p.state = Player.STUN
					p.state_time = 2.8
					p.hold_kind = ""
					p.attacker = c.by
					p.hurt_ago = 0.0
					_drop_cart(p)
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
			if s.has("dog"):
				_dog_lands(s.at, s.v, s.by)
				continue
			explode(Vector3(s.at.x, 0.2, s.at.z), 5.0, 90.0, s.by)


## Whoever is seen the least at the moment.
func _fresh_face() -> int:
	var seen: Array[int] = []
	seen.resize(Person.LOOKS)
	seen.fill(0)
	for n in npcs:
		if n.state != Npc.OFF:
			seen[n.look] += 1
	var fewest: int = seen.min()
	return range(Person.LOOKS).filter(func(i: int) -> bool: return seen[i] == fewest).pick_random()


func _spawn_customer(at: Vector3) -> Npc:
	for n in npcs:
		if n.state == Npc.OFF:
			var eat := 0
			var all := 0
			for o in npcs:
				if o.kind == Npc.CUSTOMER and o.alive():
					all += 1
					eat += int(o.buyer)
			n.spawn(Npc.CUSTOMER, at, _fresh_face())
			n.buyer = eat <= all * Rules.BUYERS
			return n
	return null


func _tick_people(delta: float) -> void:
	town.searches = 2
	for s in stalls:
		if s.in_use and not s.carried and not s.flying:
			town.park(s, s.position, s.rotation.y, Vector2(1.45, 0.85))
		else:
			town.unpark(s)
	_make_way()
	var open := Rules.is_open(hour_now())
	if open != _was_open:
		_was_open = open
		_announce.rpc(Text.of("events.opening" if open else "events.closing"), Text.of("events.opening_small" if open else "events.closing_small"))
	var here := 0
	for n in npcs:
		if n.kind == Npc.CUSTOMER and n.state not in [Npc.OFF, Npc.DEAD, Npc.LEAVE]:
			here += 1
		if not open and n.kind in [Npc.CUSTOMER, Npc.BOMBER] and n.state in [Npc.WANDER, Npc.QUEUE]:
			_leave_queue(n)
			n.state = Npc.LEAVE
			n.emote = Npc.E_NONE
			n.stop()
	_spawn_timer -= delta
	if open and _spawn_timer <= 0.0:
		_spawn_timer = lerpf(1.4, 0.5, Rules.rush(clock))
		if here < roundi(lerpf(Rules.CUSTOMERS_FIRST, Rules.CUSTOMERS, Rules.rush(clock))):
			var way := randi() % 10
			var n := _spawn_customer(town.nearest_free(Npc.doorway(way)))
			if n:
				n.stairs = 1.0 if way < 7 else 0.0
				n.rotation.y = atan2(Town.SUBWAY_DOWN[way % 2].x, 0.0) if way < 7 else 0.0
	for n in npcs:
		if n.state == Npc.OFF:
			continue
		n.slow = maxf(n.slow - delta, 0.0)
		if n.state == Npc.DEAD:
			if n.corpse and n.corpse.moving and not n.poison:  # it is where the body rolled
				var at := n.corpse.middle()
				n.position = Town.inside(at, 1.0)
		elif n.shove.length_squared() > 1.0:  # sent flying
			var steps := ceili(n.shove.length() * delta / 0.4)
			for i in steps:
				n.position = _slide(n.position, Vector3(n.shove.x, 0, n.shove.z) * delta / steps)
			n.shove *= exp(-delta * Rules.PUSH_FADE)
			if n.alive() and n.shove.length() > 4.0:
				n.stop()
				continue
		match n.kind:
			Npc.CUSTOMER: _tick_customer(n, delta)
			Npc.INSPECTOR: _tick_inspector(n, delta)
			Npc.BOMBER: _tick_bomber(n, delta)
			Npc.ZOMBIE: _tick_zombie(n, delta)
	life.tick(delta)


## Keeps people from walking through each other and through carts: who has to step aside for whom. A third of them at a time is often enough.
func _make_way() -> void:
	var spots := PackedVector2Array()
	for n in npcs:
		if n.alive():
			spots.append(Vector2(n.position.x, n.position.z))
	_turn = (_turn + 1) % 3
	for i in range(_turn, npcs.size(), 3):
		var n := npcs[i]
		if not n.alive():
			continue
		var push := Vector3.ZERO
		var x := n.position.x
		var z := n.position.z
		for o in spots:
			if absf(x - o.x) < 0.7 and absf(z - o.y) < 0.7:
				var d := Vector3(x - o.x, 0, z - o.y)
				push += (d + d.cross(Vector3.UP) * 0.7).normalized() * (0.75 - minf(d.length(), 0.75)) * 3.0  # everybody keeps to the right
		for s in stalls:
			if s.in_use and s.carried:  # they walk round the ones that are parked
				var d := n.position - s.position
				d.y = 0
				if d.length() < 1.35:
					push += d.normalized() * 3.0 + s.basis.x * signf(d.dot(s.basis.x) + 0.01) * 1.2
		n.room = push


func _tick_customer(n: Npc, delta: float) -> void:
	n.timer -= delta
	if n.grudge > 0.0:
		n.grudge -= delta
		if n.grudge <= 0.0:
			n.shrugs = 0
			if n.emote == Npc.E_ANGRY:
				n.emote = Npc.E_NONE
	var room := n.room if n.alive() else Vector3.ZERO
	match n.state:
		Npc.WANDER:
			if n.stairs > 0.0:
				n.stairs = maxf(n.stairs - delta / 1.8, 0.0)
				return
			if n.scene > 0:  # busy, see Life
				return
			n.hunger -= delta
			if n.hunger <= 0.0 and n.buyer:
				n.hunger = randf_range(0.6, 1.4)
				if randf() < 0.3 + appetite[Town.district(n.position)] and _find_stall(n):
					return
			if n.pause > 0.0:
				n.pause -= delta
				if n.pause <= 0.0 and n.kind == Npc.CUSTOMER and randf() < 0.6 and life.begin(n):
					return
				if not town.is_free(n.position, true):  # somebody put a cart here
					n.pause = 0.0
				if room.length() > 0.4:
					n.position = _slide(n.position, room * delta)
				return
			if n._goal == Vector3.INF:
				n._goal = _spot_near(_hungry_place() if n.buyer or randf() < 0.4 else n.position)  # no hurry
				n._path.clear()
			if n.walk(town, n._goal, Rules.CUSTOMER_SPEED, delta, room):
				n.pause = randf_range(1.0, 5.0)
				n.emote = Npc.E_NONE
				n.stop()
				if n.kind == Npc.CUSTOMER and randf() < 0.75:
					life.begin(n)
		Npc.QUEUE:
			var s := stalls[n.stall]
			var lost := n.timer <= 0.0 and flat(n.position, s.position) > 5.0  # there is no getting there
			if not s.usable() or n.patience <= 0.0 or lost:
				var fed_up := n.patience <= 0.0 and s.usable() and n.kind == Npc.CUSTOMER
				_leave_queue(n)
				if fed_up:
					n.grievance = Npc.SLOW
					_complain(n, s.slot)
					return
				n.state = Npc.WANDER
				n.emote = Npc.E_NONE
				n.hunger = randf_range(5.0, 12.0)
				n.stop()
				return
			var place: int = _queues[n.stall].find(n.index)
			var spot: Vector3 = _line(s)[clampi(place, 0, Rules.QUEUE_MAX - 1)]
			if flat(n.position, spot) > 0.3:
				n.walk(town, spot, Rules.CUSTOMER_SPEED * 1.25, delta, room * 0.4)
			else:
				n.stop()
				n.face(s.position - n.position, delta)
			if flat(n.position, s.position) < 5.0:
				n.patience -= delta * (1.0 if place == 0 else 0.7)
		Npc.EAT:
			if n.aside != Vector3.INF and flat(n.position, n.aside) > 0.25:
				n.walk(town, n.aside, 1.8, delta)
			elif n.owner_slot >= 0:
				n.face(stalls[n.owner_slot].position - n.position, delta)
			if n.timer <= 0.0:
				if n.poison:
					n.state = Npc.SICK
					n.timer = Npc.SICK_SECONDS
					fx("gurgle", n.position + Vector3.UP)
					n.emote = Npc.E_SICK
				elif n.grievance >= 0:
					_complain(n, n.owner_slot)
				else:
					var cook := n.owner_slot
					n.state = Npc.WANDER
					n.hunger = randf_range(28.0, 50.0)
					n.stop()
					if cook >= 0 and players[cook].got("moreish") and stalls[cook].usable() and _queues[cook].size() < Rules.QUEUE_MAX and randf() < 0.5:
						_join_queue(n, cook)  # seconds
				n.stop()
		Npc.COMPLAIN:
			_tick_complaint(n, delta)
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
				_kill_npc(n, -1, true, Vector3.UP * 4.0)
				_scare(n.position, 10.0)
				if n.owner_slot >= 0 and stalls[n.owner_slot].in_use:
					_blown_up(n)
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
			if n.stairs > 0.0 or n.walk(town, town.nearest_free(Npc.doorway(n.way_out)), Rules.CUSTOMER_SPEED * 1.7, delta, room):
				n.stairs += delta / 1.8
				if n.way_out < 7:
					n.face(Town.SUBWAY_DOWN[n.way_out % 2], delta)
				if n.stairs >= 1.0 or n.way_out >= 7:
					n.state = Npc.OFF
		Npc.DEAD:
			if n.timer <= 0.0:
				n.state = Npc.OFF


## Crowds go where the rush is, or anywhere people still have an appetite.
func _hungry_place() -> Vector3:
	if randf() < 0.4:
		return hotspots[randi() % 2]
	var best := randi() % appetite.size()
	var other := randi() % appetite.size()
	return Town.HOTSPOTS[other if appetite[other] > appetite[best] else best].at


## Somewhere on the pavement around there.
func _spot_near(at: Vector3) -> Vector3:
	return town.nearest_free(at + Vector3(randf_range(-14, 14), 0, randf_range(-2.4, 2.4)), true)


## Where the queue at a cart stands: straight out from the counter, and round the corner when there is a wall or another cart.
func _line(s: Stall) -> Array:
	var known: Array = _lines.get(s.slot, [])
	if known and known[0] == town.layout and flat(known[1], s.position) < 0.05:
		return known[2]
	var spots: Array[Vector3] = [s.queue_spot(0)]
	if not town.is_free(spots[0], true):
		spots[0] = town.nearest_free(spots[0], true)
		for turn: float in [0.5, -0.5, 0.9, -0.9, 1.4, -1.4]:
			var at := s.position + (-s.basis.z).rotated(Vector3.UP, turn) * (1.5 if absf(turn) < 1.0 else 1.9)
			if town.is_free(at, true):
				spots[0] = at
				break
	var way := (spots[0] - s.position).normalized()
	while spots.size() < Rules.QUEUE_MAX:
		var before: Vector3 = spots[-1]
		var next := Vector3.INF
		for road: bool in [false, true]:  # not in the road, if there is any other way
			for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.1, -2.1, 2.7, -2.7]:
				var to := way.rotated(Vector3.UP, turn)
				var at := before + to * 0.85
				if next == Vector3.INF and town.is_free(at, true) and town.line_clear(before, at, true) and (road or not Town.on_road(at)) and spots.all(func(o: Vector3) -> bool: return flat(o, at) > 0.75):
					next = at
					way = to
		spots.append(next if next != Vector3.INF else before)
	_lines[s.slot] = [town.layout, s.position, spots]
	return spots


func _slide(at: Vector3, move: Vector3) -> Vector3:
	return at + move if town.is_free(at + move) else at


## Hungry people look for a cart they can see from here. Closer and shorter queues win.
func _find_stall(n: Npc) -> bool:
	var best := -1
	var best_score := 0.0
	for s in stalls:
		if not s.usable() or clock < s.shunned or _queues[s.slot].size() >= Rules.QUEUE_MAX or (s.total() == 0 and s.tray.is_empty()):
			continue
		var d := flat(s.position, n.position)
		var loud := Rules.MEGAPHONE if players[s.slot].got("megaphone") else 1.0
		if d > Rules.HUNGRY_RANGE * loud:
			continue
		var score: float = loud * (1.0 + 0.25 * s.best_tier()) * randf_range(0.6, 1.0) / (4.0 + d + 3.0 * _queues[s.slot].size())
		if score > best_score:
			best_score = score
			best = s.slot
	if best < 0:
		return false
	_join_queue(n, best)
	return true


func _join_queue(n: Npc, slot: int) -> void:
	n.stall = slot
	n.state = Npc.QUEUE
	n.patience = lerpf(Rules.PATIENCE_FIRST, Rules.CUSTOMER_PATIENCE, Rules.rush(clock))
	n.order = randi() % 4
	n.emote = Npc.E_NONE
	n.timer = 25.0  # to get there
	n.stop()
	_queues[slot].append(n.index)


func _find_npc(kind: int) -> Npc:
	for n in npcs:
		if n.kind == kind and n.alive():
			return n
	return null


func _spawn_special(kind: int) -> Npc:
	for n in npcs:
		if n.state == Npc.OFF:
			n.spawn(kind, town.nearest_free(Town.EXITS.pick_random()), _fresh_face())
			return n
	return null


func _tick_inspector(n: Npc, delta: float) -> void:
	n.timer -= delta
	var room := n.room if n.alive() else Vector3.ZERO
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
						_note.rpc(Text.of("notes.shut_down", {"name": title(s.slot)}), s.slot)
					else:
						n.emote = Npc.E_HAPPY
					n.state = Npc.LEAVE
					n.stop()


func _bribe(slot: int, index: int) -> void:
	var n := npcs[clampi(index, 0, npcs.size() - 1)]
	if n.kind != Npc.INSPECTOR or n.state != Npc.WANDER or flat(n.position, players[slot].position) > 3.0:
		return
	if stalls[slot].money < Rules.BRIBE:
		note(slot, Text.of("notes.bribe_price", {"price": Rules.cash(Rules.BRIBE)}))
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
	note(slot, Text.of("notes.bribed", {"name": title(rival)}))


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
		note(slot, Text.of("notes.bomber_liked", {"name": title(target)}))
	else:
		note(slot, Text.of("notes.bomber_hated"))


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
		at = town.somewhere()
		if stalls.all(func(s: Stall) -> bool: return not s.in_use or flat(s.position, at) > 8.0):
			break
	at = town.nearest_free(at)
	var roll := randf()
	var item := {"kind": POWERUPS.pick_random(), "arg": 0, "at": at, "owner": -1, "count": 0}
	if roll < 0.48:
		item.kind = "weapon"
		item.arg = [Rules.W_PISTOL, Rules.W_PISTOL, Rules.W_MINE, Rules.W_ROCKET].pick_random()
		item.count = Rules.WEAPON_AMMO[item.arg]
	pickups.append(item)


func _tick_pickups(delta: float) -> void:
	_pickup_timer -= delta
	if _pickup_timer <= 0.0:
		_pickup_timer = Rules.PICKUP_EVERY
		if Rules.powerups:
			_spawn_pickup()
	for i in range(pickups.size() - 1, -1, -1):
		var m := pickups[i]
		if m.has("v"):
			_tick_bomb(m, delta)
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
			truck = {"on": true, "at": Town.on_lane(0, 0.0).origin, "yaw": 0.0, "lane": 0, "s": 0.0, "stop": randf_range(75.0, 135.0), "wait": Rules.TRUCK_STOP, "still": false, "open": false, "crates": Rules.TRUCK_CRATES}
			_note.rpc(Text.of("notes.truck_here"), -1)
			fx("horn", truck.at)
		return
	var was: Vector3 = truck.at
	_drive_route(delta)
	var way: Vector3 = truck.at - was
	truck.still = truck.on and way.length() < 0.001
	if truck.still:
		town.park(_truck_node, truck.at, truck.yaw, Vector2(1.5, 3.2))
	else:
		town.unpark(_truck_node)
		if truck.open:  # the driver never looks in the mirror
			truck.open = false
			fx("door", truck_back())
	# Do not stand in front of it.
	var speed := way.length() / delta
	if not truck.on or speed < 2.5 or speed > 40.0:
		return
	var nose: Vector3 = truck.at + way.normalized() * 2.6
	if truck.get("mad", 0.0) > 0.0:
		_run_over(truck.at, truck.yaw, 2.9, 1.3)
	for p in players:
		if p.active and p.state != Player.DEAD and flat(p.position, nose) < 1.3 and p.hurt_ago > 0.7:
			hurt(p, 20.0, -1, (p.position - truck.at).normalized() * 9.0 + Vector3.UP * 5.0)
	for s in stalls:
		if s.in_use and not s.flying and flat(s.position, nose) < 1.8:
			s.launch((s.position - truck.at).normalized() * 7.0 + Vector3.UP * 5.0, 3)
			_wrecked(s, -1)
			fx("clang", s.position + Vector3.UP)
	for n in npcs:
		if n.alive() and flat(n.position, nose) < 1.3:
			n.position = _slide(n.position, (n.position - truck.at).normalized().rotated(Vector3.UP, 1.0) * 0.12)


## Along the street, stopping once to make a delivery, round at the far end, and back the same way on the other side.
func _drive_route(delta: float) -> void:
	var long := Town.lane_curve().get_baked_length()
	if truck.wait > 0.0 and truck.s >= truck.stop:
		truck.wait -= delta
		return
	truck.mad = maxf(truck.get("mad", 0.0) - delta, 0.0)
	var blocked := _ahead(truck.at, truck.yaw, 2.9, 1.3, 7.0, truck.mad <= 0.0)
	if blocked.gap < 1.2:
		_honk(truck, blocked, delta)
		return
	truck.stuck = 0.0
	if cars.any(func(c: Dictionary) -> bool: return c.kind >= 0 and c.lane == truck.lane and c.s > truck.s and c.s - truck.s < 7.0):
		return
	if flat(truck.at, Town.on_lane(truck.lane, truck.s).origin) < 1.5:  # it swings out in the bends
		truck.s += TRUCK_SPEED * delta
	if truck.lane == 0 and truck.s > long - 54.0:  # turns round on the avenue
		truck.lane = 1
		truck.s = 54.0
		truck.stop = randf_range(75.0, 135.0)
		truck.wait = Rules.TRUCK_STOP
	elif truck.s >= long:
		truck.on = false
		return
	var to := Town.on_lane(truck.lane, truck.s)
	truck.at = (truck.at as Vector3).move_toward(to.origin, TRUCK_SPEED * 1.4 * delta)
	truck.yaw = lerp_angle(truck.yaw, to.basis.get_euler().y, 1.0 - exp(-delta * 4.0))


## How far it is to the side of the truck.
func truck_gap(at: Vector3) -> float:
	var local := (at - (truck.at as Vector3)).rotated(Vector3.UP, -truck.yaw)
	return Vector2(maxf(absf(local.x) - 1.1, 0.0), maxf(absf(local.z) - 2.8, 0.0)).length()


## Where to stand to get at what is in it.
func truck_back() -> Vector3:
	return truck.at + Vector3(0, 0, 3.5).rotated(Vector3.UP, truck.yaw)


## Close enough to the doors, with both hands free? It has to stand still.
func _behind_truck(p: Player) -> bool:
	return truck.on and truck.still and not p.pushing and flat(p.position, truck_back()) < 1.7


func _dent_truck() -> void:
	fx("clang", truck.at + Vector3(0, 1.5, 0))


func _tick_events(delta: float) -> void:
	if Rules.inspector:
		_inspector_timer -= delta
	if _inspector_timer <= 0.0:
		_inspector_timer = Rules.INSPECTOR_EVERY
		if _was_open and _find_npc(Npc.INSPECTOR) == null and _spawn_special(Npc.INSPECTOR) != null:
			_note.rpc(Text.of("notes.inspector"), -1)
	if Rules.bomber:
		_bomber_timer -= delta
	if _bomber_timer <= 0.0:
		_bomber_timer = Rules.BOMBER_EVERY
		if _was_open and _find_npc(Npc.BOMBER) == null:
			_spawn_special(Npc.BOMBER)  # no announcement: watch for the hat


# --- The street, host only ------------------------------------------------

func _bins_wanted() -> int:
	return players.filter(func(p: Player) -> bool: return p.active).size() + Rules.BINS_EXTRA


## Something turns up in one of the empty bins, away from everybody and not in the one that was just emptied.
func _fill_a_bin() -> void:
	var empty := range(bins.size()).filter(func(i: int) -> bool: return bins[i] == 0 and i != _emptied)
	var far := empty.filter(func(i: int) -> bool:
		return players.all(func(p: Player) -> bool: return not p.active or flat(p.position, Town.BINS[i].at) > Rules.RESTOCK_AWAY))
	if far:
		empty = far
	empty = empty.filter(_clear_of)
	var trapped := empty.filter(func(i: int) -> bool: return _traps.has(i))
	if trapped:  # somebody is waiting for this
		empty = trapped
	if empty:
		var i: int = empty.pick_random()
		bins[i] = Town.FULL[Town.BINS[i].kind]


## Nothing stands where there would suddenly be a heap of rubbish.
func _clear_of(bin: int) -> bool:
	var at: Vector3 = Town.BINS[bin].at
	return Town.BINS[bin].kind not in Town.SOFT or stalls.all(func(s: Stall) -> bool: return not s.in_use or flat(s.position, at) > 2.9) \
		and players.all(func(p: Player) -> bool: return not p.active or flat(p.position, at) > 1.8) and pickups.all(func(p: Dictionary) -> bool: return flat(p.at, at) > 1.5)


func _tick_bins(delta: float) -> void:
	if bins.count(0) <= bins.size() - _bins_wanted():
		_restock_timer = Rules.RESTOCK_SECONDS
		return
	_restock_timer -= delta
	if _restock_timer <= 0.0:
		_restock_timer = Rules.RESTOCK_SECONDS
		_fill_a_bin()


## Later on somebody hides a gun now and then. Nobody is told, and it lies there without any lights around it.
func _tick_guns(delta: float) -> void:
	if clock < Rules.GUNS_FROM:
		return
	_guns_timer -= delta
	if _guns_timer > 0.0:
		return
	_guns_timer = Rules.GUNS_EVERY
	if pickups.filter(func(p: Dictionary) -> bool: return p.kind == "weapon").size() >= Rules.GUNS_LYING:
		return
	var kinds := [Rules.W_PISTOL, Rules.W_PISTOL, Rules.W_MINE, Rules.W_ROCKET].filter(func(k: int) -> bool: return clock >= Rules.GUN_FROM[k])
	var spots := Town.HIDEOUTS.filter(func(at: Vector3) -> bool:
		return players.all(func(p: Player) -> bool: return not p.active or flat(p.position, at) > 12.0) and pickups.all(func(p: Dictionary) -> bool: return flat(p.at, at) > 3.0))
	if spots:
		var kind: int = kinds.pick_random()
		pickups.append({"kind": "weapon", "arg": kind, "at": town.nearest_free(spots.pick_random()), "owner": -1, "count": Rules.WEAPON_AMMO[kind]})


## The nearest thing on the road in front of a car: {gap, what}. `half` is from its middle to its nose, `side` to its flank.
func _ahead(at: Vector3, yaw: float, half: float, side: float, far: float, people := true) -> Dictionary:
	var way := Vector3(-sin(yaw), 0, -cos(yaw))
	var best := {"gap": far, "what": null}
	var look := func(what: Node3D, size: float) -> void:
		var d := what.position - at
		var along := d.x * way.x + d.z * way.z
		if along > 0.0 and along - half - size < best.gap and absf(d.x * way.z - d.z * way.x) < side + size:
			best.gap = along - half - size
			best.what = what
	if people:
		for p in players:
			if p.active and p.state != Player.DEAD and p.position.y < 1.5:
				look.call(p, 0.35)
		for n in npcs:
			if n.alive() and absf(n.position.z) < Town.KERB + 0.5:
				look.call(n, 0.3)
	for c in stalls:
		if c.in_use and not c.flying:
			look.call(c, 0.9)
	return best


## Whoever is under the front of it now is in pieces.
func _run_over(at: Vector3, yaw: float, half: float, side: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var under := func(who: Node3D) -> bool:
		var d := (who.position - at) * turn
		return absf(d.x) < side + 0.2 and d.z < 1.2 - half and d.z > -half - 0.45
	var push := turn * Vector3(randf_range(-2, 2), 4.5, -7.0)
	for p in players:
		if p.active and p.state != Player.DEAD and p.position.y < 1.2 and p.hurt_ago > 0.7 and under.call(p):
			_road_kill = true
			squashed += int(hurt(p, 400.0, -1, push, "hit", _to_bits()) and p.state == Player.DEAD)
			_road_kill = false
	for n in npcs:
		if n.alive() and n.stairs <= 0.0 and under.call(n):
			squashed += 1
			hurt_npc(n, 400.0, -1, true, "hit", push)


## One horn is plenty for the whole street.
func _horn(at: Vector3) -> void:
	if _horn_ago >= Rules.HORN_EVERY:
		_horn_ago = 0.0
		fx("horn", at + Vector3.UP)


## Drivers here use the horn once and wait a little. Then a cart is pushed off the road, and people are run over.
func _honk(car: Dictionary, blocked: Dictionary, delta: float) -> void:
	if blocked.what == null:  # behind another car
		return
	var before: float = car.get("stuck", 0.0)
	car.stuck = before + delta
	var at: Vector3 = car.at if car.has("at") else Town.on_lane(car.lane, car.s).origin
	if before < 1.2 and car.stuck >= 1.2:
		_horn(at)
	if car.stuck <= (0.2 if car.get("wild", false) else Rules.CAR_PATIENCE):
		return
	car.stuck = 0.0
	if blocked.what is not Stall:
		car.mad = Rules.CAR_MAD
	else:
		var cart: Stall = blocked.what
		cart.launch(Vector3(0, 4.5, 6.5 * (1.0 if cart.position.z >= 0.0 else -1.0)), 1)
		_wrecked(cart, -1)
		fx("clang", cart.position + Vector3.UP)


func _tick_cars(delta: float) -> void:
	_horn_ago += delta
	var driving := cars.filter(func(c: Dictionary) -> bool: return c.kind >= 0)
	_car_timer -= delta
	if _car_timer <= 0.0:
		_car_timer = randf_range(3.0, 8.0)
		var wanted := roundi(lerpf(Rules.CARS_FIRST, Rules.CARS, Rules.rush(clock))) if Rules.is_open(hour_now()) else Rules.CARS_FIRST
		var lane := randi() % 2
		if driving.size() < wanted and driving.all(func(c: Dictionary) -> bool: return c.lane != lane or c.s > 14.0) and not (truck.on and truck.lane == lane and truck.s < 14.0):
			for c in cars:
				if c.kind < 0:
					c.merge({"kind": [5, 5, 5, 0, 1, 2, 3, 4, 6].pick_random(), "lane": lane, "s": 0.0, "v": Rules.CAR_SPEED, "stuck": 0.0, "mad": 0.0, "wild": randf() < Rules.CAR_WILD, "warned": false}, true)
					break
	var long := Town.lane_curve().get_baked_length()
	for c in driving:
		var here := Town.on_lane(c.lane, c.s)
		var half := Town.car_size(c.kind).z / 2.0
		var yaw := here.basis.get_euler().y
		var wild: bool = c.get("wild", false)
		c.mad = maxf(c.get("mad", 0.0) - delta, 0.0)
		var cares: bool = not wild and c.mad <= 0.0
		var blocked := _ahead(here.origin, yaw, half, 1.05, 11.0, cares)
		if not cares and c.v > 1.0:
			_run_over(here.origin, yaw, half, 1.05)
		if wild and not c.get("warned", false) and _ahead(here.origin, yaw, half, 1.05, 18.0).what is Player:  # all the warning you get
			c.warned = true
			_horn(here.origin)
		for o in driving:
			if o != c and o.lane == c.lane and o.s > c.s and o.s - c.s - half - 2.45 < blocked.gap:
				blocked = {"gap": o.s - c.s - half - 2.45, "what": null}
		if truck.on:
			var d: Vector3 = truck.at - here.origin
			var way := -here.basis.z
			var along := d.dot(way)
			if along > 0.0 and absf(d.dot(here.basis.x)) < 2.2 and along - half - 5.0 < blocked.gap:  # with room behind it to get at the doors
				blocked = {"gap": along - half - 5.0, "what": null}
		var pace := clampf((blocked.gap - 1.3) * 1.7, 0.0, Rules.CAR_SPEED * (Rules.CAR_WILD_SPEED if wild else 1.0))
		c.v = move_toward(c.v, pace, delta * (22.0 if pace < c.v else 4.0))
		if c.v < 0.3 and blocked.gap < 2.5:
			_honk(c, blocked, delta)
		else:
			c.stuck = 0.0
		if c.v > 3.5 and blocked.gap < 0.15:  # stepped out right in front of it
			if blocked.what is Player and blocked.what.hurt_ago > 1.0:
				hurt(blocked.what, 15.0, -1, -here.basis.z * 7.0 + Vector3.UP * 4.0)
				_horn(here.origin)
			c.v = 0.0
		c.s += c.v * delta
		if c.s >= long:
			c.kind = -1


# --- Chaos, host only ----------------------------------------------------

func _tick_chaos(delta: float) -> void:
	double_left = maxf(double_left - delta, 0.0)
	if tornado.on:
		_tick_tornado(delta)
	if Rules.disasters:
		_chaos_timer -= delta
	if _chaos_timer > 0.0 or tornado.on:
		return
	_chaos_timer = randf_range(Rules.CHAOS_MIN, Rules.CHAOS_MAX)
	var odds := {"tornado": 4, "rockets": 2, "weapons": 2}
	if Rules.is_open(hour_now()):
		if Rules.until_change(clock) > 20.0:
			odds.payday = 2
	else:
		odds.zombies = 4
	odds.erase(_last_chaos)
	var pot: Array[String] = []
	for what: String in odds:
		for i: int in odds[what]:
			pot.append(what)
	start_chaos(pot.pick_random())


func start_chaos(what: String) -> void:
	_last_chaos = what
	match what:
		"tornado":
			var from: Vector3 = Town.EXITS.pick_random()
			tornado = {"on": true, "at": from, "goal": Vector3(randf_range(-30, 30), 0, randf_range(-10, 10)), "left": Rules.TORNADO_SECONDS}
			_announce.rpc(Text.of("events.tornado"), Text.of("events.tornado_small"))
		"rockets":
			_announce.rpc(Text.of("events.rockets"), Text.of("events.rockets_small"))
			for i in 16:
				_later.append({"t": 1.0 + 0.7 * i, "call": _drop_rocket})
		"weapons":
			var spot := randi() % Town.HOTSPOTS.size()
			_announce.rpc(Text.of("events.weapons"), Text.of("events.weapons_small", {"place": Town.place_name(spot).trim_prefix("THE ")}))
			for i in 5:
				var kind: int = [Rules.W_ROCKET, Rules.W_PISTOL, Rules.W_MINE, Rules.W_PISTOL, Rules.W_ROCKET][i]
				var at: Vector3 = town.nearest_free(Town.HOTSPOTS[spot].at + Vector3(3.0, 0, 0).rotated(Vector3.UP, TAU * i / 5.0))
				pickups.append({"kind": "weapon", "arg": kind, "at": at, "owner": -1, "count": Rules.WEAPON_AMMO[kind]})
				fx("clang", at + Vector3.UP)
		"payday":
			double_left = Rules.DOUBLE_SECONDS
			_announce.rpc(Text.of("events.payday"), Text.of("events.payday_small", {"seconds": int(Rules.DOUBLE_SECONDS)}))
		"zombies":
			_announce.rpc(Text.of("events.zombies"), Text.of("events.zombies_small"))
			for i in 6:
				var n := _spawn_special(Npc.ZOMBIE)
				if n:
					n.state = Npc.HUNT
					n.timer = randf_range(28.0, 36.0)
					n.owner_slot = -1
					fx("groan", n.position)


func _tick_tornado(delta: float) -> void:
	tornado.left -= delta
	if tornado.left <= 0.0:
		tornado.on = false
		return
	var to: Vector3 = tornado.goal - tornado.at
	if to.length() < 2.0:  # it seems to like carts
		var next: Stall = stalls.filter(func(s: Stall) -> bool: return s.in_use).pick_random()
		tornado.goal = Vector3(next.position.x, 0, next.position.z) if randf() < 0.6 else Vector3(randf_range(-44, 44), 0, randf_range(-12, 12))
		return
	var side := Vector3(-to.z, 0, to.x).normalized() * sin(tornado.left * 1.3) * 0.6
	tornado.at += (to.normalized() + side).normalized() * Rules.TORNADO_SPEED * delta
	for p in players:
		if p.active and p.state not in [Player.DEAD, Player.SWEPT] and p.position.y < 6.0 and flat(p.position, tornado.at) < Rules.TORNADO_REACH:
			_drop_cart(p)
			p.state = Player.SWEPT
			p.state_time = Rules.SWEPT_SECONDS
			p.hold_kind = ""
			p.charge = -1.0
			fx("scream", p.position)
	for s in stalls:
		if s.in_use and s.swept == 0.0 and not s.flying and flat(s.position, tornado.at) < Rules.TORNADO_REACH:
			_send_queue_away(s.slot)
			s.launch(Vector3.ZERO, 3)
			s.swept = Rules.SWEPT_SECONDS
			fx("clang", s.position + Vector3.UP)
			_note.rpc(Text.of("notes.cart_flying", {"name": title(s.slot)}), s.slot)
	for n in npcs:
		if n.alive() and flat(n.position, tornado.at) < Rules.TORNADO_REACH * 0.8:
			_leave_queue(n)
			n.position = _far_from(n.position)
			if n.kind == Npc.CUSTOMER:
				n.state = Npc.FLEE
				n.emote = Npc.E_SCARED
				n.timer = 5.0
			n.stop()
	if int(tornado.left) != int(tornado.left + delta):
		_scare(tornado.at, 14.0)
	if truck.on and flat(truck.at, tornado.at) < 3.5:
		truck.lane = randi() % 2
		truck.s = randf_range(70.0, 140.0)
		truck.at = Town.on_lane(truck.lane, truck.s).origin


## Carts go round too, then come down in another part of town.
func _whirl_cart(s: Stall, delta: float) -> void:
	if s.swept < 0.0:
		s.swept = minf(s.swept + delta, 0.0)
		return
	s.swept -= delta
	var up := 1.0 - maxf(s.swept, 0.0) / Rules.SWEPT_SECONDS
	var turn := up * 13.0 + s.slot * 1.9 + 0.8
	var at: Vector3 = tornado.at + Vector3(cos(turn), 0, sin(turn)) * (1.5 + 2.4 * up) + Vector3(0, 9.0 * up, 0)
	s.position = s.position.lerp(at, 1.0 - exp(-delta * 9.0))
	s.rotation.y += delta * 7.0
	if s.swept <= 0.0:
		s.swept = -5.0
		s.velocity = Vector3.ZERO
		s.position = _far_from(s.position, s.slot) + Vector3(0, 13, 0)


## Somewhere else entirely, with room for a cart if it is for one.
func _far_from(at: Vector3, cart := -1) -> Vector3:
	var spot := at
	for i in 30:
		spot = town.somewhere()
		if flat(spot, at) > 25.0 and (cart < 0 or cart_fits(spot, cart)):
			break
	return spot


func _drop_rocket() -> void:
	var near: Player = players.filter(func(p: Player) -> bool: return p.active).pick_random()
	var at := near.position if randf() < 0.5 else Vector3(randf_range(-40, 40), 0, randf_range(-40, 40))
	at += Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
	var v := Vector3(randf_range(-2, 2), -15, 2.0)
	var from := Vector3(at.x, 36, at.z) - Vector3(v.x, 0, v.z) * 2.4
	_shells.append({"at": from, "v": v, "by": -1, "t": 0.0})
	_fx_shell.rpc(from, v)


## Big letters on everyone's screen.
@rpc("authority", "reliable", "call_local")
func _announce(big: String, small: String) -> void:
	if not playing:
		return
	hud.announce(big, small)
	sfx.play_flat("alert", -2.0)


## Frank's flying hot dog. It lands on the ground, whatever he was looking at.
func _call_plane(slot: int, at: Vector3) -> void:
	at = town.nearest_free(at)
	_fx_plane.rpc(at, Rules.PLANE_SECONDS)
	_later.append({"t": Rules.PLANE_SECONDS, "call": func() -> void: explode(at, Rules.PLANE_RADIUS, Rules.PLANE_DAMAGE, slot, true)})


func _set_hotspots(a: int, b: int) -> void:
	hotspot_ids = [a, b]
	hotspots = [Town.HOTSPOTS[a].at, Town.HOTSPOTS[b].at]


func hour_now() -> float:
	return Rules.hour_at(clock)


func _win(slot: int) -> void:
	winner = slot
	_fx.rpc("win", players[slot].position, slot)


func _restart() -> void:
	for s in stalls:
		if s.in_use:
			var p := players[s.slot]
			_seat(s.slot, p.who, p.is_bot)
			_move(p, p.position)
	_new_match()


# --- Sync ----------------------------------------------------------------

@rpc("any_peer", "unreliable_ordered")
func _send_pose(at: Vector3, yaw: float, pitch: float, ducking: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and peers.has(id):
		var p := players[peers[id]]
		p.net_position = at
		p.pace = p.position.distance_to(at) * Player.CATCH_UP
		p.net_yaw = yaw
		p.pitch = pitch
		p.ducking = ducking


func _send_snapshot() -> void:
	var people := PackedFloat32Array()
	for p in players:
		people.append_array(p.pack())
	var world := PackedFloat32Array([clock, winner, hotspot_ids[0], hotspot_ids[1], truck.on, truck.at.x, truck.at.z, truck.yaw, int(truck.still) + 2 * int(truck.open), truck.crates, truck.wait,
		tornado.on, tornado.at.x, tornado.at.z, double_left, target])
	world.append_array(PackedFloat32Array(appetite))
	for i in range(0, bins.size(), 8):  # eight to a number, two bits each
		var some := 0
		for k in mini(8, bins.size() - i):
			some |= bins[i + k] << (k * 2)
		world.append(some)
	for c in cars:
		world.append(c.kind * 2 + c.lane if c.kind >= 0 else -1)
		world.append(c.s)
	for p in pickups:
		world.append_array(PackedFloat32Array([PICKUPS.find(p.kind), p.arg, p.at.x, p.at.y, p.at.z]))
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
	truck.still = int(d[8]) % 2 == 1
	truck.open = d[8] > 1.5
	truck.crates = int(d[9])
	truck.wait = d[10]
	tornado.on = d[11] > 0.5
	tornado.at = Vector3(d[12], 0, d[13])
	double_left = d[14]
	target = int(d[15])
	var k := 16
	for i in appetite.size():
		appetite[i] = d[k + i]
	k += appetite.size()
	for i in bins.size():
		bins[i] = (int(d[k + i / 8]) >> (i % 8 * 2)) & 3
	k += ceili(bins.size() / 8.0)
	for c in cars:
		c.kind = int(d[k]) / 2 if d[k] >= 0.0 else -1
		c.lane = int(d[k]) % 2 if d[k] >= 0.0 else 0
		c.s = d[k + 1]
		k += 2
	pickups.clear()
	while k + 4 < d.size():
		pickups.append({"kind": PICKUPS[int(d[k])], "arg": int(d[k + 1]), "at": Vector3(d[k + 2], d[k + 3], d[k + 4]), "owner": -1, "count": 0})
		k += 5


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


## Puts a player somewhere else, on their own computer too.
func _move(p: Player, at: Vector3) -> void:
	p.place(at)
	var id: Variant = peers.find_key(p.slot)
	if id != null and p.slot != my_slot:
		_teleport.rpc_id(id, at)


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
			sfx.text(at + Vector3(0, 2.3, 0), ("+" if n >= 0 else "-") + Rules.cash(absi(n)), Color(0.5, 1.0, 0.4) if n >= 0 else Color(1, 0.4, 0.3))
		"swing":
			players[n].show_swing(false)
			sfx.play("swing", at, -4.0)
			if randf() < 0.35:
				sfx.play("grunt", at, -4.0)
		"boing":
			players[n].show_swing(true)
			sfx.play(what, at)
			sfx.play("swing", at)
			sfx.play("grunt", at)
		"select":
			sfx.play("tick", at, -6.0)
		"level":
			sfx.play("powerup", at, 2.0)
			sfx.burst(at, Color(1.0, 0.85, 0.3), 16, 3.0, 0.1, 0.7)
			sfx.text(at + Vector3(0, 0.8, 0), Text.of("hud.level", {"level": n}), Color(1.0, 0.85, 0.3))
		"horn":
			sfx.play("horn", at, 4.0)
		"leap":
			sfx.play("strain", at, 2.0)
			sfx.burst(at, Color(0.6, 0.55, 0.45), 12, 2.5, 0.35, 0.7, 1.0)
		"slam":
			sfx.play("slam", at, 7.0)
			sfx.ring(at, Rules.SMASH_RADIUS)
			var near := flat(at, players[my_slot].position)
			players[my_slot].shake = maxf(players[my_slot].shake, clampf(1.8 - near / 9.0, 0.0, 1.6))
		"spin":
			sfx.play("spin", at, 3.0)
		"parry":
			sfx.play("parry", at, 4.0)
			sfx.burst(at + players[n].aim() * 0.7, Color(1.0, 0.92, 0.6), 16, 5.0, 0.1, 0.35, 2.0)
		"dash":
			sfx.play("splash", at, 4.0)
			var way := Vector3(-sin(players[n].rotation.y), 0, -cos(players[n].rotation.y))
			for i in 9:
				sfx.burst(at + way * i, Color(0.95, 0.8, 0.35, 0.9), 9, 2.6, 0.2, 0.5, 9.0)
		"burn":
			sfx.play("burn", at, -2.0)
			sfx.burst(at - Vector3(0, 1.0, 0), Color(0.95, 0.55, 0.12), 7, 1.8, 0.14, 0.5, 2.0)
			if n == my_slot:
				_wash = maxf(_wash, 0.45)
		"puked", "peed":
			var sick := what == "puked"
			mess.fling(at, "puke" if sick else "pee", 2, Vector3.UP * 1.5, 2.0)
			if n == my_slot:
				hud.splatter(1, Color(0.6, 0.62, 0.16) if sick else Color(0.95, 0.85, 0.3, 0.6))
				_wash = maxf(_wash, 0.3)
				players[n].shake = maxf(players[n].shake, 0.5)
		"ult":
			sfx.play("powerup", at, 6.0)
			sfx.burst(at, Color(1.0, 0.85, 0.3), 30, 5.0, 0.16, 0.8)
			if flat(at, players[my_slot].position) > 0.5:
				sfx.text(at + Vector3(0, 1.0, 0), Augments.title(n), Color(1.0, 0.85, 0.3))
		"hit":
			sfx.play("slap", at)
			sfx.play("ouch", at, -3.0)
			sfx.burst(at, Color(0.8, 0.12, 0.08), 9, 3.0, 0.09, 0.5)
			mess.fling(at, "blood", 3, Vector3.UP * 1.5, 2.2)
			if n == my_slot:
				_wash = 1.0
				players[n].shake = 1.0
		"glizzy":
			sfx.play("slap", at, 2.0)
			sfx.play("squelch", at, -4.0)
			sfx.land(at)
			sfx.burst(at, Color(0.85, 0.36, 0.2), 8, 2.5, 0.09, 0.5)
		"glizzied":
			sfx.play("ouch", at, -3.0)
			if n == my_slot:
				prep_slot = -1  # there goes that one
				_wash = 0.5
				players[n].shake = 0.8
		"bite":
			players[n].show_swing(false)
			sfx.play("squelch", at, -2.0, 3.0)
		"gnaw":
			sfx.play("squelch", at, -2.0, 3.0)
			sfx.burst(at, Color(0.6, 0.45, 0.3), 14, 2.6, 0.11, 0.7)
		"poof":
			sfx.play("splat", at, -8.0)
			sfx.burst(at, Color(0.9, 0.9, 0.88), 22, 2.2, 0.4, 0.7, -0.5)
		"mariachi":
			sfx.play("win", at, 4.0)
			sfx.burst(at + Vector3.UP, Color(1.0, 0.8, 0.25), 24, 4.0, 0.14, 1.0, 1.0)
		"annoyed":
			sfx.play("slap", at, -8.0)
			sfx.play("ouch", at, -10.0)
		"die":
			sfx.play("die", at)
			sfx.burst(at, Color(0.75, 0.1, 0.08), 18, 4.0, 0.12, 0.8)
			mess.fling(at, "blood", 9, Vector3.UP * 2.0, 3.0)
		"vomit":
			sfx.play("vomit", at)
			mess.fling(at, "puke", 10, Vector3.UP, 2.6)
		"puke", "poop":
			var out := Vector3(-sin(arg), 0, -cos(arg)) * (4.2 if what == "puke" else -2.2) + Vector3.UP * (1.4 if what == "puke" else 0.2)
			sfx.play("vomit" if what == "puke" else "squelch", at, -2.0, 2.0)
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
		"splat", "dig", "dump":
			sfx.play(what, at)
			sfx.burst(at, {"dig": Color(0.45, 0.4, 0.3), "splat": Color(0.65, 0.6, 0.2), "dump": Color(0.6, 0.45, 0.3)}[what], 14, 2.6, 0.11, 0.7)
		"chat":
			sfx.play("chat", at + Vector3.UP * 1.5, -5.0)
		"laugh":
			sfx.play("laugh", at + Vector3.UP * 1.5, -3.0)
		"squabble":
			sfx.play("grunt", at + Vector3.UP * 1.5, -2.0)
		"knocked":
			sfx.play("slap", at + Vector3.UP)
			sfx.play("ouch", at + Vector3.UP)
		"complain":
			var what_for := Npc.GRIEVANCES[n / 10]
			if n / 10 == Npc.MEH:
				sfx.play("groan", at + Vector3.UP, -3.0)
			else:
				sfx.play("grunt", at + Vector3.UP, -3.0)
			if flat(at, players[my_slot].position) < 14.0:
				sfx.text(at + Vector3(0, 1.1, 0), Text.of("complaints.%s_%d" % [what_for, n % 10 + 1]), Color(1.0, 0.72, 0.35))
		"ranted":
			sfx.play("grunt", at + Vector3.UP, -2.0, 2.0)
		"spat", "threw":
			var way := Vector3(-sin(arg), 0, -cos(arg))
			var cart := stall_near(at)
			var left_over: String = Mess.LEFTOVERS[cart.who]
			if what == "spat":
				sfx.play("squirt", at, -4.0)
				mess.fling(at + way * 0.3 + Vector3(0, 1.45, 0), left_over, 5, way * 2.2 + Vector3.UP, 0.7)
			else:
				sfx.play("swing", at, -4.0)
				sfx.play("splat", cart.position + Vector3.UP, -2.0)
				mess.fling(at + way * 0.4 + Vector3(0, 1.4, 0), left_over, 12, way * 5.5 + Vector3.UP * 1.6, 0.9)
				if cart.slot == my_slot and flat(players[my_slot].position, cart.position) < Rules.REACH and players[my_slot].aim().dot(way) < 0.0:
					hud.splatter(1, Mess.COLORS[left_over])
		"dropped":
			sfx.play("plop", at, -2.0)
			var ahead := at + (stall_near(at).position - at).normalized() * 0.4
			mess.fling(ahead + Vector3(0, 0.6, 0), Mess.LEFTOVERS[clampi(n, 0, 3)], 5, Vector3.DOWN, 0.9)
		"stomped":
			sfx.play("step", at, 2.0)
			sfx.play("squelch", at, -8.0)
		"kicked":
			sfx.play("clang", at, -3.0)
			sfx.burst(at, Color(1.0, 0.8, 0.4), 5, 2.5, 0.05, 0.3)
		"door":
			sfx.play("clang", at, -6.0)
			sfx.play("slam", at, -8.0)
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
func _fx_dog(from: Vector3, velocity: Vector3, slot: int) -> void:
	if not playing:  # still in the lobby
		return
	players[slot].show_swing(false)
	sfx.play("swing", from)
	sfx.toss(from, velocity)


@rpc("authority", "reliable", "call_local")
func _fx_gas(at: Vector3, life: float) -> void:
	if not playing:  # still in the lobby
		return
	sfx.gas(at, life)
	if randf() < 0.5:
		sfx.play("splat", at, -8.0, 3.0)


@rpc("authority", "reliable", "call_local")
func _fx_hook(slot: int, to: Vector3) -> void:
	if not playing:  # still in the lobby
		return
	var p := players[slot]
	p.show_swing(true)
	sfx.play("whip", p.eye(), 2.0)
	sfx.rope(p.eye() - Vector3(0, 0.3, 0) + p.aim() * 0.5, to)


@rpc("authority", "reliable", "call_local")
func _fx_lob(from: Vector3, velocity: Vector3, seconds: float, slot: int) -> void:
	if not playing:  # still in the lobby
		return
	players[slot].show_swing(false)
	sfx.play("swing", from)
	sfx.lob(from, velocity, seconds)


@rpc("authority", "reliable", "call_local")
func _fx_puddle(at: Vector3, seconds: float) -> void:
	if not playing:  # still in the lobby
		return
	sfx.play("splat", at, 5.0)
	sfx.puddle(at, Rules.CURRY_RADIUS, seconds)


@rpc("authority", "reliable", "call_local")
func _fx_steam(at: Vector3, seconds: float, slot: int) -> void:
	steam = {"at": at, "left": seconds, "by": slot}
	if not playing or seconds <= 0.0:
		return
	sfx.play("steam", at, 8.0)
	sfx.steam(at, Rules.STEAM_RADIUS, seconds, slot == my_slot)


@rpc("authority", "reliable", "call_local")
func _fx_plane(at: Vector3, seconds: float) -> void:
	if not playing:  # still in the lobby
		return
	sfx.plane(at, seconds)
	sfx.target(at, Rules.PLANE_RADIUS, seconds)
	hud.plane = [at, seconds]


## Somebody drops dead: a player or one of the crowd.
@rpc("authority", "reliable", "call_local")
func _fx_corpse(slot: int, index: int, push: Vector3, cuts: int) -> void:
	if not playing:  # still in the lobby
		return
	if slot >= 0:
		players[slot].fall(gore, push, cuts)
	else:
		npcs[index].fall(gore, push, cuts)


@rpc("authority", "reliable", "call_local")
func _fx_maul(index: int, limb: int, push: Vector3) -> void:
	var body := npcs[index].corpse
	if not playing or body == null:
		return
	body.hit(push)
	if limb > 0:
		body.sever(limb, push)
	sfx.play("squelch", body.middle(), 0.0, 2.0)
	sfx.burst(body.middle(), Color(0.7, 0.08, 0.06), 8, 2.5, 0.09, 0.5)


@rpc("authority", "reliable", "call_local")
func _fx_explode(at: Vector3, sauce: bool) -> void:
	if not playing:  # still in the lobby
		return
	sfx.explosion(at, sauce)
	if sauce:
		mess.sauce(at)
	gore.blast(at, 6.0)
	if playing:
		players[my_slot].shake = maxf(players[my_slot].shake, clampf(2.2 - flat(at, players[my_slot].position) / 12.0, 0.0, 2.0))


@rpc("authority", "reliable", "call_local")
func _fx_spray(from: Vector3, dir: Vector3, power: float, slot: int) -> void:
	if not playing:  # still in the lobby
		return
	sfx.play("spray", from, 2.0)
	players[slot].show_swing(false)
	for i in 5:
		sfx.burst(from + dir * (0.8 + i * (0.5 + power)), Color(0.8, 0.12, 0.05) if i % 2 else Color(1.0, 0.42, 0.1), 10, 1.5 + power * 2.0, 0.2 + 0.05 * i, 0.6, 4.0)


# --- Drawing -------------------------------------------------------------

func _process(delta: float) -> void:
	var host_side := multiplayer.is_server()
	town.set_hour(hour_now() if playing else 16.8)
	for s in stalls:
		if not host_side:
			if s.pusher == my_slot:
				_push_cart(s, players[my_slot])
			else:
				s.follow(delta)
		if s.pusher == my_slot:
			s.show_at(Transform3D(Basis(Vector3.UP, players[my_slot].rotation.y), _before(players[my_slot], players[my_slot].seen_at())))
		else:
			s.show_at(s.between() if host_side else s.transform)
		s.refresh(delta)
	for p in players:
		if p.active and p.slot != my_slot and not p.is_bot:
			p.follow(delta)
		p.nick = title(p.slot)
		p.refresh(delta, sfx)
	for n in npcs:
		if not host_side and n.state != Npc.OFF:
			n.follow(delta)
		n.refresh(delta, stall_near(n.position) if n.state == Npc.QUEUE else null, host_side)
	if clock < _drawn_clock - 5.0:  # a new match starts clean
		mess.clear()
		gore.clear()
	_drawn_clock = clock
	steam.left = maxf(steam.left - delta, 0.0)
	_draw_pickups()
	_tornado_node.visible = tornado.on
	if tornado.on:
		if not _wind.playing:
			_wind.play()
			_tornado_node.position = tornado.at
		_tornado_node.position = _tornado_node.position.lerp(tornado.at, 1.0 - exp(-delta * 12.0))
		Sfx.spin(_tornado_node)
		var close := flat(players[my_slot].position, tornado.at) if playing else 99.0
		if close < 16.0:
			players[my_slot].shake = maxf(players[my_slot].shake, 0.5 * (1.0 - close / 16.0))
	else:
		_wind.stop()
	_truck_node.visible = truck.on
	_truck_body.disabled = not truck.on or not truck.still
	if truck.on:
		if host_side:
			_truck_node.transform = _truck_glide.between(truck.at, truck.yaw)
		else:
			_truck_node.position = truck.at if flat(_truck_node.position, truck.at) > 7.0 else _truck_node.position.lerp(truck.at, 1.0 - exp(-delta * 12.0))
			_truck_node.rotation.y = lerp_angle(_truck_node.rotation.y, truck.yaw, 1.0 - exp(-delta * 12.0))
		for i in 2:
			_truck_doors[i].rotation.y = lerpf(_truck_doors[i].rotation.y, (1.9 if i else -1.9) if truck.open else 0.0, 1.0 - exp(-delta * 9.0))
		for i in _truck_crates.size():
			_truck_crates[i].visible = i < truck.crates
		if not _engine.playing:
			_engine.play()
	else:
		_engine.stop()
	for i in bins.size():
		town.show_bin(i, bins[i] if playing else Town.FULL[Town.BINS[i].kind])
	_draw_cars(delta, host_side)
	var dark := Town.darkness(hour_now())
	_crowd.volume_db = lerpf(-20.0, -34.0, dark) if playing else -26.0
	_night.volume_db = lerpf(-60.0, -20.0, dark) if playing else -60.0
	if not playing:
		return
	var me := players[my_slot]
	_wash = maxf(_wash - delta * 1.8, 0.0)
	var sick := me.state == Player.STUN
	_post.set_shader_parameter("wash", Vector3(0.45, 0.6, 0.1) if sick else Vector3(0.7, 0.03, 0.0))
	_post.set_shader_parameter("wash_amount", 0.75 if sick else maxf(_wash * 0.8, clampf(0.45 - me.hp / 100.0, 0.0, 0.45 if me.state != Player.DEAD else 0.15) + (0.0 if me.state == Player.DEAD else 0.0)))
	_find_focus(me)
	_draw_ghost(me)
	me.view.carving = prep_slot >= 0 and Rules.CHARS[me.who].has("prep_last")
	if prep_slot >= 0:
		prep_time += delta
		if not me.can_act() or flat(me.position, stalls[my_slot].position) > Rules.REACH:
			prep_slot = -1
		elif prep_amount() > 1.3:
			primary(false)
	_beep_when_ready()


func _draw_cars(delta: float, host_side: bool) -> void:
	for i in cars.size():
		var c := cars[i]
		var node := _car_nodes[i]
		var on: bool = c.kind >= 0 and playing
		var hull: CollisionShape3D = node.get_child(0).get_child(0)
		if _car_hums[i].playing != on:
			_car_hums[i].playing = on
		if node.visible != on or on and node.get_meta("kind", -1) != c.kind:
			node.visible = on
			hull.disabled = not on
			if on:
				node.set_meta("kind", c.kind)
				node.set_meta("s", c.s)
				node.mesh = Props.mesh("car:%d" % c.kind)
				var size := Town.car_size(c.kind)
				(hull.shape as BoxShape3D).size = size
				hull.position.y = size.y / 2
		if not on:
			continue
		var seen: float = node.get_meta("s")
		var before := seen
		seen = c.s if absf(c.s - seen) > 8.0 else lerpf(seen, c.s, 1.0 - exp(-delta * (30.0 if host_side else 9.0)))
		node.set_meta("s", seen)
		node.transform = Town.on_lane(c.lane, seen)
		var pace := clampf(absf(seen - before) / maxf(delta, 0.001) / 8.0, 0.0, 1.0)  # engines rise and fall with the speed
		var hum := _car_hums[i]
		hum.volume_db = lerpf(hum.volume_db, lerpf(-12.0, -3.0, pace), 1.0 - exp(-delta * 4.0))
		hum.pitch_scale = lerpf(hum.pitch_scale, Sfx.semitones(lerpf(-5.0, 1.0, pace) + i % 5 - 2.0), 1.0 - exp(-delta * 3.0))


## A quiet tick when something on the grill reaches its perfect window.
func _beep_when_ready() -> void:
	var s := stalls[my_slot]
	var info := s.info()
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
		key += "%s%d%s" % [p.kind, p.arg, p.at if p.kind != "bomb" else ""]  # that one may be in the air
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
			var model := Geo.put(node, mesh, Vector3(0, {"crate": 0.0, "mine": 0.0, "bomb": 0.16}.get(p.kind, 0.45), 0))
			if p.kind == "weapon":  # just lying there
				model.scale = Vector3.ONE * 1.3
				model.position.y = 0.09
				model.rotation = Vector3(0, p.at.x * 3.0, PI / 2)
			if p.kind not in ["mine", "weapon", "bomb"] and not (p.kind == "crate" and p.arg == 1):
				var beam := Geo.new()
				beam.loft("grain", [[0, 0.3, 0.3], [0.02, 0.3, 0.3]], 10, Vector3(0, 0.05, 0), Rules.TIER_COLORS[p.arg] if p.kind == "crate" else Color(0.4, 0.85, 1.0))
				var ring := beam.attach(node)
				ring.scale = Vector3(1.7, 1, 1.7)
				ring.set_surface_override_material(0, Art.mat("grain", 0.0, 0.7))
			_pickup_nodes.append(node)
	var spin := Time.get_ticks_msec() * 0.0016
	for i in _pickup_nodes.size():
		if pickups[i].kind == "bomb":
			var node := _pickup_nodes[i]
			var to: Vector3 = pickups[i].at
			node.position = to if node.position.distance_to(to) > 6.0 else node.position.lerp(to, 1.0 - exp(-get_process_delta_time() * 22.0))
			node.get_child(0).rotation.x = -Time.get_ticks_msec() * 0.012 if to.y > 0.02 else 0.0
		if pickups[i].kind not in ["mine", "crate", "weapon", "bomb"]:
			var model: Node3D = _pickup_nodes[i].get_child(0)
			model.rotation.y = spin
			model.position.y = 0.42 + sin(spin * 1.7 + i) * 0.08


## The bomb as it would stand if we put it down now, for our eyes only.
func _draw_ghost(me: Player) -> void:
	var on := me.gadget == Player.BOMB and me.can_act() and not me.pushing and winner < 0
	if on and _ghost == null:
		_ghost = Geo.put(self, Props.mesh("bomb"))
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glass.albedo_color = Color(0.45, 1.0, 0.55, 0.42)
		_ghost.material_override = glass
		_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _ghost == null:
		return
	_ghost.visible = on
	if on:
		var beat := Time.get_ticks_msec() * 0.004
		_ghost.position = bomb_spot(me) + Vector3(0, 0.26 + 0.05 * sin(beat), 0)
		_ghost.rotation.y = beat * 0.35


func _with_cost(what: String, money: int) -> String:
	return Text.of("prompts.ruin_costs", {"what": what, "money": Rules.cash(money)}) if money > 0 else what


## Works out what the two buttons would do from where we stand and look.
func _find_focus(me: Player) -> void:
	focus = {}
	station = {}
	replacing = ""
	if not me.can_act() or winner >= 0:
		return
	var stall := stalls[my_slot]
	var info := stall.info()
	var from := me.camera.position
	var dir := me.aim()
	var d_cart := flat(me.position, stall.position)
	if d_cart < Rules.REACH and stall.usable() and me.carry == 0 and not me.pushing and me.gadget == 0:
		var best := 1.0
		var spots: Array = []
		for i in Rules.SLOTS:
			var c: Array = stall.cook[i]
			var words := Text.of("prompts." + (("stretch" if info.prep and not info.has("prep_last") else "put_on") if c[0] < 0.0 else ("flip" if info.flip and c[1] < 0.0 and c[0] < info.burnt else ("bin_it" if c[0] >= info.burnt else ("carve" if info.has("prep_last") else "take_off")))), {"raw": Text.who(me.who, "raw")})
			spots.append(["slot", i, stall.to_global(Props.slot_pos(i)), 0.2, words])
		for i in 2:
			spots.append(["top", i, stall.to_global(Props.top_pos(i) + Vector3(0, 0.1, 0)), 0.13, Text.of("prompts.remove" if stall.tray and int(stall.tray[0][2]) & (1 << i) else "prompts.add", {"topping": Text.who(me.who, "topping_%d" % (i + 1))})])
		if not stall.tray.is_empty():
			for i in stall.tray.size():
				spots.append(["serve", 0, stall.to_global(Props.tray_pos(i) + Vector3(0, 0.06, 0)), 0.15, Text.of("prompts.serve")])
			var customer := front_customer(my_slot)
			if customer:
				spots.append(["serve", 0, customer.position + Vector3(0, 1.4, 0), 0.45, Text.of("prompts.serve")])
		for s: Array in spots:
			var to: Vector3 = s[2] - from
			var along := to.dot(dir)
			var miss: float = (to - dir * along).length() / s[3]
			if along > 0.0 and miss < best:
				best = miss
				station = {"act": s[0], "index": s[1], "text": s[4], "at": s[2]}
	# Looking at our own food: the pots, the grill, the tub or a finished plate.
	if d_cart < Rules.REACH and not me.pushing and me.gadget == 0 and not stall.carried and not stall.flying and stall.total() + stall.tray.size() > 0:
		var food: Array[Vector3] = [Vector3(0.76, 1.03, 0.33), Vector3(-0.2, 1.1, 0.0)]
		for i in Rules.SLOTS:
			food.append(Props.slot_pos(i))
		for i in stall.tray.size():
			food.append(Props.tray_pos(i))
		for at in food:
			var to := stall.to_global(at) - from
			var along := to.dot(dir)
			if along > 0.0 and (to - dir * along).length() < 0.26:
				replacing = Text.of("prompts.swap_food" if me.carry > 0 else "prompts.replace_food")
	var options: Array = []  # [score, focus]
	var offer := func(at: Vector3, reach: float, what: Dictionary, bonus := 0.0) -> void:
		var to := Vector3(at.x - me.position.x, 0, at.z - me.position.z)
		if to.length() < reach:
			options.append([to.length() + Vector3(dir.x, 0, dir.z).angle_to(to) * 1.5 - bonus, what])
	if me.carry > 0 and not stall.carried:
		offer.call(stall.position, Rules.REACH + 0.2, {"act": "deposit", "index": 0, "text": Text.of("prompts.load", {"food": Rules.tier_name(me.carry)})}, 20.0)
	if not me.pushing:
		if not stall.tray.is_empty() and front_customer(my_slot):
			offer.call(stall.position, Rules.REACH, {"act": "serve", "index": 0, "text": Text.of("prompts.serve")}, 10.0)
		for i in bins.size():
			if bins[i] > 0 and me.has_room():
				offer.call(Town.BINS[i].at, 2.6, {"hold": "bin", "index": i, "text": Text.of("prompts.dig", {"count": bins[i]})})
		for i in stalls.size():
			if i != my_slot and stalls[i].usable() and me.rat:
				offer.call(stalls[i].position, Rules.REACH, {"hold": "nest", "index": i, "text": _with_cost(Text.of("prompts.nest"), ruin_costs(me, "nest", stalls[i]))})
			elif i != my_slot and stalls[i].usable():
				var whose: String = Rules.CHARS[stalls[i].who].id
				var says := func(kind: String) -> String:
					return _with_cost(Text.of(("prompts.pee_" if kind == "pee" else "prompts.poo_") + whose), ruin_costs(me, kind, stalls[i]))
				var to := Vector3(stalls[i].position.x - me.position.x, 0, stalls[i].position.z - me.position.z)
				if to.length() < Rules.REACH:
					offer.call(stalls[i].position, Rules.REACH, {"hold": "pee", "index": i, "text": says.call("pee"), "alt": says.call("poo"), "alt_hold": "poo"})
				elif Vector3(dir.x, 0, dir.z).angle_to(to) < 0.3:  # from over here, if they can
					offer.call(stalls[i].position, _ruin_reach(me, "pee") - 0.3, {"hold": "pee", "index": i, "text": says.call("pee")})
	if _behind_truck(me):
		if not truck.open:
			options.append([-5.0, {"hold": "open", "index": 0, "text": Text.of("prompts.open_truck")}])
		elif truck.crates > 0 and me.has_room():
			options.append([-5.0, {"hold": "unload", "index": 0, "text": Text.of("prompts.unload", {"count": truck.crates})}])
	for i in pickups.size():
		var p := pickups[i]
		if p.kind == "crate" and not me.pushing and not me.rat:
			offer.call(p.at, 2.2, {"act": "pick", "index": i, "text": Text.of("prompts.take_food", {"food": Rules.tier_name(p.arg)})}, 1.0)
		elif p.kind == "weapon":
			offer.call(p.at, 2.2, {"act": "pick", "index": i, "text": Text.of("prompts.take_weapon", {"weapon": Rules.weapon_name(p.arg).to_lower()})}, 1.0)
	for n in npcs:
		if n.state == Npc.DEAD and me.got("meat") and me.has_room():
			offer.call(n.position, 2.3, {"act": "body", "index": n.index, "text": Text.of("prompts.body")}, 0.5)
		elif n.state == Npc.DEAD and me.got("raise") and n.poison:
			offer.call(n.position, 2.3, {"act": "raise", "index": n.index, "text": Text.of("prompts.raise")}, 0.5)
		elif n.kind == Npc.INSPECTOR and n.state == Npc.WANDER:
			offer.call(n.position, 2.8, {"act": "bribe", "index": n.index, "text": Text.of("prompts.bribe", {"price": Rules.cash(Rules.BRIBE)})}, 1.0)
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if options:
		focus = options[0][1]
