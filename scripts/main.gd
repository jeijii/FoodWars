extends Node3D
## Menu, map, networking and game rules.
## The host simulates everything and sends a snapshot; clients send their position and actions.

const SNAPSHOT_EVERY := 0.05
const BINS: Array[Vector3] = [Vector3(-12, 0, 0), Vector3(12, 0, 0), Vector3(0, 0, 14)]
const ENTRANCES: Array[Vector3] = [Vector3(0, 0, -22), Vector3(22, 0, 0), Vector3(0, 0, 22), Vector3(-22, 0, 0)]
const STARTS: Array[Vector3] = [Vector3(-6, 0, -6), Vector3(6, 0, -6), Vector3(-6, 0, 6), Vector3(6, 0, 6)]

var players: Array[Player] = []
var stalls: Array[Stall] = []
var customers: Array[Customer] = []
var peers := {}  # host only: peer id -> slot
var my_slot := -1
var winner := -1
var hotspot := Vector3.ZERO

var _hotspot_marker: MeshInstance3D
var _hotspot_timer := 0.0
var _customer_timer := 0.0
var _snapshot_timer := 0.0
var _menu: Control
var _address: LineEdit
var _status: Label
var _hud: Label


func _ready() -> void:
	# Render the 3D view at half size with hard pixels; the HUD stays sharp.
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	get_viewport().scaling_3d_scale = 0.5
	_build_map()
	_build_actors()
	_build_ui()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func() -> void: _menu.hide())
	multiplayer.connection_failed.connect(_back_to_menu.bind("Could not connect."))
	multiplayer.server_disconnected.connect(_back_to_menu.bind("The host left."))


# --- Setup ---------------------------------------------------------------

func _build_map() -> void:
	Town.build(self, BINS)
	_hotspot_marker = Box.mesh(self, Vector3(5, 0.05, 5), Vector3.ZERO, Color(0.95, 0.75, 0.3), "stripes", 1.0)
	Box.label(_hotspot_marker, Vector3(0, 4, 0), "BUSY SPOT")

	var overview := Camera3D.new()
	add_child(overview)
	overview.look_at_from_position(Vector3(0, 28, 30), Vector3.ZERO)
	overview.current = true


func _build_actors() -> void:
	for slot in Rules.MAX_PLAYERS:
		var player := Player.new()
		add_child(player)
		player.setup(slot)
		players.append(player)
		var stall := Stall.new()
		add_child(stall)
		stall.setup(slot)
		stalls.append(stall)
	for i in Rules.CUSTOMER_POOL:
		var customer := Customer.new()
		add_child(customer)
		customer.setup()
		customers.append(customer)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(16, 12)
	_hud.add_theme_constant_override("outline_size", 6)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_hud)
	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	layer.add_child(crosshair)

	_menu = CenterContainer.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_menu)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 320
	_menu.add_child(column)
	var title := Label.new()
	title.text = "FOODWARS"
	title.add_theme_font_size_override("font_size", 48)
	column.add_child(title)
	var host_button := Button.new()
	host_button.text = "Host a game"
	host_button.pressed.connect(host)
	column.add_child(host_button)
	_address = LineEdit.new()
	_address.placeholder_text = "Host's IP address"
	column.add_child(_address)
	var join_button := Button.new()
	join_button.text = "Join"
	join_button.pressed.connect(func() -> void: join(_address.text.strip_edges()))
	column.add_child(join_button)
	_status = Label.new()
	column.add_child(_status)


# --- Connection ----------------------------------------------------------

func host() -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(Rules.PORT, Rules.MAX_PLAYERS - 1) != OK:
		_status.text = "Could not host. Is a game already running on this PC?"
		return
	multiplayer.multiplayer_peer = peer
	_menu.hide()
	_add_player(1)
	_take_slot(peers[1], stalls[peers[1]].position)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func join(address: String) -> void:
	var peer := ENetMultiplayerPeer.new()
	if address.is_empty() or peer.create_client(address, Rules.PORT) != OK:
		_status.text = "Enter the host's IP address."
		return
	multiplayer.multiplayer_peer = peer
	_status.text = "Connecting..."


func _back_to_menu(message: String) -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	get_tree().reload_current_scene.call_deferred()
	push_warning(message)


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		_add_player(id)
		_take_slot.rpc_id(id, peers[id], stalls[peers[id]].position)


func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server() and peers.has(id):
		var slot: int = peers[id]
		peers.erase(id)
		players[slot].set_active(false)
		stalls[slot].reset()


func _add_player(id: int) -> void:
	for slot in Rules.MAX_PLAYERS:
		if slot not in peers.values():
			peers[id] = slot
			players[slot].set_active(true)
			players[slot].position = STARTS[slot] + Vector3(0, 0, 2)
			stalls[slot].reset()
			stalls[slot].in_use = true
			stalls[slot].position = STARTS[slot]
			stalls[slot].refresh()
			return


@rpc("authority", "reliable")
func _take_slot(slot: int, stall_position: Vector3) -> void:
	my_slot = slot
	players[slot].set_active(true)
	players[slot].position = stall_position + Vector3(0, 0, 2)
	players[slot].make_local(true)


# --- Actions -------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if my_slot < 0:
		return
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		KEY_1: send_action("grill", 0)
		KEY_2: send_action("grill", 1)
		KEY_3: send_action("grill", 2)
		KEY_E: send_action("serve")
		KEY_F: send_action("restock")
		KEY_G: send_action("cart")
		KEY_R: send_action("restart")


func send_action(action: String, index := 0) -> void:
	if multiplayer.is_server():
		_do_action(1, action, index)
	else:
		_request_action.rpc_id(1, action, index)


@rpc("any_peer", "reliable")
func _request_action(action: String, index: int) -> void:
	if multiplayer.is_server():
		_do_action(multiplayer.get_remote_sender_id(), action, index)


## Host only. Checks distance and ownership before changing anything.
func _do_action(id: int, action: String, index: int) -> void:
	if not peers.has(id):
		return
	var slot: int = peers[id]
	var stall := stalls[slot]
	var at := players[slot].position
	if action == "restart":
		if id == 1 and winner >= 0:
			_restart()
		return
	if winner >= 0:
		return
	var near_cart := _flat_distance(at, stall.position) <= Rules.REACH
	match action:
		"grill":
			if near_cart:
				stall.use_grill(index)
		"serve":
			var customer := _front_customer(slot)
			if near_cart and customer != null and stall.sell():
				customer.leave()
				if stall.money >= Rules.WIN_MONEY:
					winner = slot
		"restock":
			for bin in BINS:
				if _flat_distance(at, bin) <= Rules.REACH:
					stall.supply = Rules.SUPPLY_PER_RESTOCK
		"cart":
			if stall.carried:
				stall.carried = false
			elif near_cart:
				stall.carried = true
	stall.refresh()


func _restart() -> void:
	winner = -1
	for customer in customers:
		customer.active = false
		customer.refresh(false)
	for slot: int in peers.values():
		stalls[slot].reset()
		stalls[slot].in_use = true
		stalls[slot].position = STARTS[slot]
		stalls[slot].refresh()


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- Host simulation -----------------------------------------------------

func _physics_process(delta: float) -> void:
	if my_slot < 0 or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_snapshot_timer -= delta
	var send := _snapshot_timer <= 0.0
	if send:
		_snapshot_timer = SNAPSHOT_EVERY
	if not multiplayer.is_server():
		if send:
			_send_pose.rpc_id(1, players[my_slot].position, players[my_slot].rotation.y)
		return
	if winner < 0:
		_simulate(delta)
	if send and peers.size() > 1:
		_apply_snapshot.rpc(
			players.map(func(p: Player) -> Array: return [p.active, p.position, p.rotation.y]),
			stalls.map(func(s: Stall) -> Array: return s.pack()),
			hotspot, winner)
		# Sent separately so that each update fits in one network packet.
		_apply_customers.rpc(customers.map(func(c: Customer) -> Array: return c.pack()))


func _simulate(delta: float) -> void:
	_hotspot_timer -= delta
	if _hotspot_timer <= 0.0:
		_hotspot_timer = Rules.HOTSPOT_MOVES_EVERY
		hotspot = Vector3(randf_range(-10, 10), 0.03, randf_range(-10, 10))
		_hotspot_marker.position = hotspot

	for slot: int in peers.values():
		var stall := stalls[slot]
		if stall.carried:
			var player := players[slot]
			var ahead := player.position - player.basis.z * 1.8
			stall.position = Vector3(clampf(ahead.x, -Rules.ARENA, Rules.ARENA), 0, clampf(ahead.z, -Rules.ARENA, Rules.ARENA))
			stall.rotation.y = player.rotation.y
		stall.cook(delta)
		stall.refresh()

	_customer_timer -= delta
	if _customer_timer <= 0.0:
		_customer_timer = Rules.CUSTOMER_EVERY
		_spawn_customer()

	for i in customers.size():
		var customer := customers[i]
		if not customer.active:
			continue
		if customer.stall >= 0:
			var stall := stalls[customer.stall]
			customer.patience -= delta
			if customer.patience <= 0.0 or not stall.in_use or stall.carried:
				customer.leave()
			else:
				customer.walk(_queue_spot(i), delta)
		elif customer.walk(customer.home, delta):
			customer.active = false
		customer.refresh(customer.stall >= 0)


## Stalls closer to the busy spot attract more customers.
func _spawn_customer() -> void:
	var weights := {}
	var total := 0.0
	for slot: int in peers.values():
		if not stalls[slot].carried and _queue(slot).size() < Rules.QUEUE_MAX:
			weights[slot] = 1.0 / pow(1.0 + _flat_distance(stalls[slot].position, hotspot) / 8.0, 2)
			total += weights[slot]
	for customer in customers:
		if customer.active or weights.is_empty():
			continue
		var pick := randf() * total
		for slot: int in weights:
			pick -= weights[slot]
			if pick <= 0.0:
				customer.arrive(ENTRANCES.pick_random(), slot)
				return
		return


func _queue(slot: int) -> Array[Customer]:
	return customers.filter(func(c: Customer) -> bool: return c.active and c.stall == slot)


## Customers line up on the side of the cart away from its owner's grill.
func _queue_spot(index: int) -> Vector3:
	var slot := customers[index].stall
	var place := _queue(slot).find(customers[index])
	var stall := stalls[slot]
	return stall.position - stall.basis.z * (1.4 + 0.9 * place)


## The first customer in line, if they have reached the cart.
func _front_customer(slot: int) -> Customer:
	for customer in _queue(slot):
		if _flat_distance(customer.position, stalls[slot].position) <= 2.0:
			return customer
	return null


# --- Sync ----------------------------------------------------------------

@rpc("any_peer", "unreliable_ordered")
func _send_pose(at: Vector3, yaw: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and peers.has(id):
		players[peers[id]].position = at
		players[peers[id]].rotation.y = yaw


@rpc("authority", "unreliable_ordered")
func _apply_snapshot(player_data: Array, stall_data: Array, spot: Vector3, won: int) -> void:
	for i in players.size():
		if i == my_slot:
			continue
		players[i].set_active(player_data[i][0])
		players[i].position = player_data[i][1]
		players[i].rotation.y = player_data[i][2]
	for i in stalls.size():
		stalls[i].unpack(stall_data[i])
	hotspot = spot
	_hotspot_marker.position = spot
	winner = won


@rpc("authority", "unreliable_ordered", "call_remote", 1)
func _apply_customers(data: Array) -> void:
	for i in customers.size():
		customers[i].unpack(data[i])


# --- HUD -----------------------------------------------------------------

func _process(_delta: float) -> void:
	if my_slot < 0:
		_hud.text = ""
		return
	var stall := stalls[my_slot]
	var lines: Array[String] = ["$%d / $%d    sausages: %d    cooked: %s" % [
		stall.money, Rules.WIN_MONEY, stall.supply, ", ".join(stall.tray) if stall.tray else "none"]]
	for i in stall.grill.size():
		var time: float = stall.grill[i]
		lines.append("[%d] %s" % [i + 1, "empty" if time < 0.0 else "%s %.1fs" % [Rules.quality(time), time]])
	lines.append("1-3 grill   E bun and serve   F restock at a scraps bin   G push/drop cart   Esc mouse")
	if multiplayer.is_server():
		var found := Array(IP.get_local_addresses()).filter(func(a: String) -> bool: return a.begins_with("100."))
		lines.append("Friends join: %s" % (found[0] if found else "install Tailscale, or use your LAN IP"))
	if winner >= 0:
		lines.append("PLAYER %d WINS!%s" % [winner + 1, "  Press R to play again." if multiplayer.is_server() else ""])
	_hud.text = "\n".join(lines)
