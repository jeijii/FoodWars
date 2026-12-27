class_name Player
extends CharacterBody3D
## One of four fixed seats. The local seat reads input, bots are steered by the host, the rest follow snapshots.

const SPEED := 5.4
const SPRINT := 7.8
const CARRY_SPEED := 4.9
const PUSH_SPEED := 3.9
const JUMP := 5.0
const GRAVITY := 14.0
const LOOK := 0.0023
const EYE := 1.62
const DRIVE_SPEED := 11.5

enum { OK, DEAD, STUN, TIED, SWEPT }
enum { EMPTY, CRATE, WEAPON }
const CATCH_UP := 15.0  # how fast others close in on where the last update put them: a little slower than updates come
const BAG := 4  # number keys; the first is always bare hands and the tool of the trade

var slot := 0
var who := 0
var nick := ""
var active := false
var is_local := false
var is_bot := false

# Owned by the host.
var hp := Rules.HP
var state := OK
var state_time := 0.0
var bag: Array = [[EMPTY, 0, 0], [EMPTY, 0, 0], [EMPTY, 0, 0], [EMPTY, 0, 0]]  # what it is, which one, how many
var held := 0
## What is in hand right now. Setting one of these takes it in hand, in a free slot if there is one.
var carry: int:
	get: return bag[held][1] if bag[held][0] == CRATE else 0
	set(value): _take(CRATE, value)
var carry_count: int:
	get: return bag[held][2]
	set(value): bag[held][2] = value
var weapon: int:
	get: return bag[held][1] if bag[held][0] == WEAPON else 0
	set(value): _take(WEAPON, value)
var ammo: int:
	get: return bag[held][2]
	set(value): bag[held][2] = value
var ult := 0.0  # 0..100
var ult_time := 0.0  # while it lasts
var fuel := 100.0
var charge := -1.0  # seconds the ability has been held, -1 when it is not
var cooldown := 0.0
var swing_cooldown := 0.0
var hold_kind := ""
var hold_index := 0
var hold_time := 0.0
var hold_need := 1.0
var deaths := 0
var dose := 0.0
var attacker := -1
var hurt_ago := 99.0

# Steering, filled in by input or by the bot.
var wish := Vector3.ZERO
var sprint := false
var jump := false
var pitch := 0.0
var pushing := false
var drive_yaw := 0.0  # which way the truck points; the mouse only looks around
var drive_speed := 0.0
## At the wheel of the food truck, with a body of that size.
var driving := false:
	set(value):
		if value == driving:
			return
		driving = value
		drive_yaw = rotation.y
		drive_speed = 0.0
		var shape: CapsuleShape3D = _collider.shape
		shape.radius = 1.05 if value else 0.34
		shape.height = 5.2 if value else 1.8
		_collider.position.y = 1.05 if value else 0.9
		_collider.rotation = Vector3(PI / 2 if value else 0.0, 0, 0)
var cooking := false
var net_position := Vector3.ZERO
var net_yaw := 0.0
var pace := 0.0
var _glide := Glide.new()
var _seen: Node3D  # what others see of this player, drawn between two steps

var camera: Camera3D
var view: Viewmodel
var shake := 0.0
var _knock := Vector3.ZERO
var _collider: CollisionShape3D
var _person: Person
var _held: MeshInstance3D
var _crate: MeshInstance3D
var _tag: Label3D
var _built := -1
var _last := Vector3.ZERO
var _previous := Vector3.ZERO
var _steps := 0.0
var _bob := 0.0
var _ropes: MeshInstance3D
var _relief: Relief
var _drama := 0.0  # 0 = through the eyes, 1 = watching from outside
var _drama_from := Transform3D.IDENTITY


func setup(index: int) -> void:
	slot = index
	_collider = CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.8
	_collider.shape = shape
	_collider.position.y = 0.9
	add_child(_collider)
	_seen = Node3D.new()
	add_child(_seen)
	_person = Person.new()
	_seen.add_child(_person)
	_crate = Geo.put(_seen, null, Vector3(0, 0.98, -0.48))
	var g := Geo.new()
	for i in 6:
		g.loft("food", [[0, 0.3, 0.24], [0.05, 0.3, 0.24]], 9, Vector3(0, 0.75 + 0.12 * i, 0), Color(1.0, 0.85, 0.5), Vector2(4, 1), Vector3(0.1 * sin(i * 2.0), 0, 0.12 * cos(i * 3.0)), false)
	_ropes = g.attach(_seen)
	_tag = Label3D.new()
	_tag.font = Hud.font()
	_tag.font_size = 40
	_tag.outline_size = 12
	_tag.pixel_size = 0.006
	_tag.position.y = 2.15
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.modulate = Rules.COLORS[index].lightened(0.3)
	_seen.add_child(_tag)
	camera = Camera3D.new()
	camera.fov = 82.0
	camera.near = 0.04
	camera.far = 220.0
	camera.top_level = true
	add_child(camera)
	view = Viewmodel.new()
	camera.add_child(view)
	_relief = Relief.new()
	add_child(_relief)
	set_active(false)


func set_active(value: bool) -> void:
	active = value
	visible = value
	if not value:
		driving = false
	_collider.disabled = not value


func make_local() -> void:
	is_local = true
	camera.current = true


func respawn(at: Vector3) -> void:
	driving = false
	hp = Rules.HP
	state = OK
	state_time = 0.0
	dose = 0.0
	charge = -1.0
	fuel = 100.0
	hold_kind = ""
	empty_bag()
	ult_time = 0.0
	hurt_ago = 99.0
	place(at)


func place(at: Vector3) -> void:
	position = at + Vector3(0, 0.05, 0)
	_previous = position
	_last = position
	net_position = position
	velocity = Vector3.ZERO
	_knock = Vector3.ZERO


func _take(kind: int, which: int) -> void:
	if which == 0:
		if bag[held][0] == kind:
			bag[held] = [EMPTY, 0, 0]
			held = 0
		return
	if held == 0 or bag[held][0] != EMPTY:
		var free := find(EMPTY)
		held = free if free > 0 else maxi(held, 1)
	bag[held] = [kind, which, 0]


## The first slot with one of these in it, or 0.
func find(kind: int) -> int:
	for i in range(1, BAG):
		if bag[i][0] == kind:
			return i
	return 0


func has_room() -> bool:
	return find(EMPTY) > 0


func empty_bag() -> void:
	held = 0
	for i in BAG:
		bag[i] = [EMPTY, 0, 0]


func crates() -> int:
	return bag.filter(func(b: Array) -> bool: return b[0] == CRATE).size()


func knock(push: Vector3) -> void:
	_knock += Vector3(push.x, 0, push.z)
	velocity.y = maxf(velocity.y, push.y)


func aim() -> Vector3:
	return Vector3(-sin(rotation.y) * cos(pitch), sin(pitch), -cos(rotation.y) * cos(pitch))


## Where to draw it, smooth between physics steps.
func seen_at() -> Vector3:
	return _previous.lerp(position, Engine.get_physics_interpolation_fraction()) if is_local else position


func heading() -> float:
	return drive_yaw if is_local and driving else rotation.y


func eye() -> Vector3:
	return position + Vector3(0, EYE, 0)


## Busy ruining somebody's food: 1 or 2, like the filth it leaves.
func relieving() -> int:
	return 0 if state != OK else (1 if hold_kind == "pee" else (2 if hold_kind == "poo" else 0))


func can_act() -> bool:
	return active and state == OK


func _unhandled_input(event: InputEvent) -> void:
	if is_local and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and state != DEAD:
		rotation.y -= event.relative.x * LOOK
		pitch = clampf(pitch - event.relative.y * LOOK, -1.45, 1.45)
		view.sway(event.relative)


func _read_input() -> void:
	var x := 0.0
	var z := 0.0
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		z = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		jump = Input.is_physical_key_pressed(KEY_SPACE)
		sprint = Input.is_physical_key_pressed(KEY_SHIFT)
	wish = (Basis(Vector3.UP, rotation.y) * Vector3(x, 0, z)).normalized()


func _physics_process(delta: float) -> void:
	if not active or not (is_local or is_bot):
		return
	_previous = position
	if driving:
		_drive(delta)
		return
	if state == SWEPT:
		_whirl(delta)
		return
	if is_local:
		_read_input()
	var top := SPRINT if sprint and hold_kind.is_empty() else SPEED
	if pushing:
		top = PUSH_SPEED
	elif carry > 0:
		top = CARRY_SPEED
	top *= 1.0 - 0.06 * maxi(crates() - 1, 0)
	if who == Rules.FIZZ and ult_time > 0.0:
		top *= 1.6
	if state != OK or not hold_kind.is_empty():
		wish = Vector3.ZERO
		jump = false
	elif charge >= 0.0:
		top *= 0.75
	var target := wish * top
	var grip := 11.0 if is_on_floor() else 3.0
	velocity.x = lerpf(velocity.x, target.x, 1.0 - exp(-delta * grip))
	velocity.z = lerpf(velocity.z, target.z, 1.0 - exp(-delta * grip))
	if is_on_floor():
		if jump and not pushing:
			velocity.y = JUMP
	else:
		velocity.y -= GRAVITY * delta
	var flat := velocity
	velocity.x += _knock.x
	velocity.z += _knock.z
	move_and_slide()
	velocity.x = flat.x
	velocity.z = flat.z
	_knock *= exp(-delta * 3.5)
	if position.y < -5.0:
		place(Vector3(0, 0, 4))


## Round and round in the tornado, higher and higher.
func _whirl(delta: float) -> void:
	var middle: Vector3 = get_parent().tornado.at
	if Vector2(position.x - middle.x, position.z - middle.z).length() > 12.0:  # already dropped elsewhere; the news is on its way
		velocity = Vector3.ZERO
		return
	var up := 1.0 - clampf(state_time / Rules.SWEPT_SECONDS, 0.0, 1.0)
	var turn := up * 17.0 + slot * PI / 2
	var at := middle + Vector3(cos(turn), 0, sin(turn)) * (1.6 + 2.0 * up) + Vector3(0, 0.5 + 10.0 * up, 0)
	position = position.lerp(at, 1.0 - exp(-delta * 9.0))
	rotation.y += delta * 4.0
	velocity = Vector3.ZERO


func _drive(delta: float) -> void:
	var gas := 0.0
	var steer := 0.0
	if is_local and state == OK and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		gas = float(Input.is_physical_key_pressed(KEY_W)) - 0.5 * float(Input.is_physical_key_pressed(KEY_S))
		steer = float(Input.is_physical_key_pressed(KEY_A)) - float(Input.is_physical_key_pressed(KEY_D))
	drive_speed = move_toward(drive_speed, gas * DRIVE_SPEED, delta * (18.0 if gas * drive_speed < 0.0 else 8.0))
	var turn := steer * clampf(drive_speed / 5.0, -1.0, 1.0) * 1.6 * delta
	drive_yaw += turn
	rotation.y += turn
	_collider.rotation.y = drive_yaw - rotation.y
	var ahead := Vector3(-sin(drive_yaw), 0, -cos(drive_yaw))
	velocity = ahead * drive_speed + Vector3(0, velocity.y - GRAVITY * delta, 0)
	move_and_slide()
	if is_on_wall():
		var went := get_real_velocity().dot(ahead)
		if absf(went) < absf(drive_speed):
			drive_speed = lerpf(drive_speed, went, 0.3)


func follow(delta: float) -> void:
	if position.distance_to(net_position) > 7.0:
		position = net_position
	position = position.move_toward(net_position, pace * delta)
	rotation.y = lerp_angle(rotation.y, net_yaw, 1.0 - exp(-delta * 18.0))


func refresh(delta: float, sfx: Sfx) -> void:
	if not active:
		return
	if _built != who:
		_built = who
		_person.build(Person.CHARS[who])
		_held = Geo.put(_person.hand, null, Vector3(0, -0.02, 0))
		view.build(who)
	var here := _glide.between(position, rotation.y) if is_local or is_bot else transform
	_seen.transform = transform.affine_inverse() * here if is_bot else Transform3D.IDENTITY
	var moved := Vector2(here.origin.x - _last.x, here.origin.z - _last.z).length()
	var speed := moved / maxf(delta, 0.0001)
	_last = here.origin
	_steps += moved
	if _steps > 1.9:
		_steps = 0.0
		if position.y < 0.2 and not driving:
			sfx.play("step", position, -10.0, 0.2)
	var business := relieving()
	var cart: Stall = get_parent().stalls[hold_index] if business else null
	_person.visible = (not is_local or business > 0) and not driving
	_tag.visible = not is_local and state != DEAD
	_tag.text = nick
	_tag.position.y = 3.6 if driving else 2.15
	_crate.visible = carry > 0 and not is_local
	if carry > 0:
		_crate.mesh = Props.mesh("crate:%d" % carry)
	_ropes.visible = state == TIED and not is_local
	if not is_local or business:
		_person.speed = lerpf(_person.speed, minf(speed, 9.0), 1.0 - exp(-delta * 12.0))
		_person.look_pitch = pitch
		_person.pose = Person.WALK
		if state == DEAD: _person.pose = Person.DEAD
		elif state == STUN: _person.pose = Person.STUN
		elif state == TIED: _person.pose = Person.TIED
		elif state == SWEPT: _person.pose = Person.SCARED
		elif pushing: _person.pose = Person.PUSH
		elif carry > 0: _person.pose = Person.CARRY
		elif not hold_kind.is_empty() or cooking: _person.pose = Person.COOK
		if business:
			_person.pose = Person.PEE if business == 1 else Person.POO
			_person.speed = 0.0
			_person.look_pitch = -0.5 if business == 1 else 0.15
		_person.animate(delta)
		if _held:
			_held.visible = carry == 0 and not pushing and business == 0
			_held.mesh = Props.mesh("longsausage") if who == Rules.FRANK and ult_time > 0.0 else (Props.weapon(weapon) if weapon > 0 else Props.hand_tool(who))
			_held.rotation.x = -PI / 2 + 0.3
	_person.drop_trousers(business == 2)
	if business:
		_relief.perform(delta, business, hold_time / hold_need, position, _person, cart, sfx)
	elif _relief.stop():
		_person.transform = Transform3D.IDENTITY
	if not is_local:
		return
	# First person camera: smooth between physics steps, bob, shake, and flop over when dead.
	shake = maxf(shake - delta * 2.5, 0.0)
	_bob += minf(speed, 9.0) * delta * 1.55
	var amount := clampf(speed / 6.0, 0.0, 1.0) if is_on_floor() else 0.0
	var at := seen_at()
	var height := EYE if state != DEAD else 0.35
	camera.position = at + Vector3(0, height + sin(_bob * 2.0) * 0.035 * amount, 0)
	camera.rotation = Vector3(pitch + randf_range(-1, 1) * shake * 0.05, rotation.y + randf_range(-1, 1) * shake * 0.05,
		cos(_bob) * 0.006 * amount + (1.2 if state == DEAD else 0.0) + (sin(Time.get_ticks_msec() * 0.004) * 0.12 if state == STUN else 0.0))
	camera.fov = lerpf(camera.fov, 90.0 if sprint and speed > 6.0 else 82.0, 1.0 - exp(-delta * 8.0))
	view.refresh(delta, self, _bob, amount)
	# Step outside to watch the performance. Moving the mouse circles round it.
	_drama = move_toward(_drama, 1.0 if business or driving else 0.0, delta * 3.5)
	if business:
		var middle: Vector3 = _person.global_position.lerp(cart.to_global(Props.target(cart.who)), 0.45)
		middle.y = _person.global_position.y + 0.8 if business == 2 else 1.15
		var back := Vector3(0, 0, 1).rotated(Vector3.UP, rotation.y + (1.25 if business == 1 else 1.6))
		var wanted := middle + back * 2.5 + Vector3(0, 0.35 - pitch * 0.8, 0)
		var query := PhysicsRayQueryParameters3D.create(middle, wanted)
		query.exclude = [get_rid()]
		var wall := get_world_3d().direct_space_state.intersect_ray(query)
		if wall and not wall.collider.get_parent() is Stall:
			wanted = middle.lerp(wall.position, 0.88)
		_drama_from = Transform3D(Basis.looking_at(middle - wanted), wanted)
	elif driving:
		var cab := at + Vector3(0, 2.3, 0)
		var behind := cab + Vector3(0, 0, 1).rotated(Vector3.UP, rotation.y) * 7.5 + Vector3(0, clampf(1.6 - pitch * 6.0, -1.5, 7.0), 0)
		var query := PhysicsRayQueryParameters3D.create(cab, behind)
		query.exclude = [get_rid()]
		var wall := get_world_3d().direct_space_state.intersect_ray(query)
		if wall:
			behind = cab.lerp(wall.position, 0.9)
		_drama_from = Transform3D(Basis.looking_at(cab - behind), behind)
	if _drama > 0.0:
		var k := smoothstep(0.0, 1.0, _drama)
		camera.global_transform = Transform3D(Basis(camera.global_basis.get_rotation_quaternion().slerp(_drama_from.basis.get_rotation_quaternion(), k)), camera.global_position.lerp(_drama_from.origin, k))
		view.visible = false


func show_swing(ability: bool) -> void:
	if is_local:
		view.swing(ability)
	else:
		_person.swing()


func pack() -> PackedFloat32Array:
	return PackedFloat32Array([active, who, position.x, position.y, position.z, rotation.y, pitch, hp, state, state_time, held, ult, ult_time, fuel, charge, cooldown,
		pushing, cooking, hold_time / hold_need if not hold_kind.is_empty() else -1.0, relieving() + hold_index * 4, driving] + bag[1] + bag[2] + bag[3])


func unpack(d: PackedFloat32Array) -> void:
	if active != (d[0] > 0.5):
		set_active(d[0] > 0.5)
	who = int(d[1])
	net_position = Vector3(d[2], d[3], d[4])
	pace = position.distance_to(net_position) * CATCH_UP
	if not is_local:
		net_yaw = d[5]
		pitch = d[6]
	hp = d[7]
	state = int(d[8])
	state_time = d[9]
	held = int(d[10])
	ult = d[11]
	ult_time = d[12]
	for i in range(1, BAG):
		bag[i] = [int(d[18 + i * 3]), int(d[19 + i * 3]), int(d[20 + i * 3])]
	fuel = d[13]
	charge = d[14]
	cooldown = d[15]
	pushing = d[16] > 0.5
	driving = d[20] > 0.5
	cooking = d[17] > 0.5
	hold_kind = ["busy", "pee", "poo"][int(d[19]) % 4] if d[18] >= 0.0 else ""
	hold_index = int(d[19]) / 4 if int(d[19]) % 4 else 0
	hold_need = 1.0
	hold_time = maxf(d[18], 0.0)
