class_name Stall
extends Node3D
## A food cart. The host owns every value; clients copy them from snapshots and only draw.

const GRAVITY := 16.0

var slot := 0
var who := 0
var in_use := false
var carried := false
var money := 0
var spared := 0.0  # until this time on the clock, more hits cost the owner nothing. Host only
var supply: Array[int] = [0, 0, 0, 0]  # servings by ingredient tier
var filth := 0  # 1 = somebody peed in it, 2 = worse. Nothing may show this: exploding customers are the only sign
var poisoned: bool:
	get: return filth > 0
	set(value): filth = int(value)
var ban := 0.0
var ups: Array[int] = [0, 0, 0]  # faster cooking, bigger storage, better price
# What is cooking: seconds on this side (-1 = empty), seconds on the other side (-1 = not flipped), prep quality, tier.
var cook: Array = []
var tray: Array = []  # finished food: [quality, tier, toppings bitmask, filth]
var velocity := Vector3.ZERO
var flying := false
var swept := 0.0  # seconds left in the tornado; below zero it is left alone for a while
var net_position := Vector3.ZERO
var net_yaw := 0.0
var _pace := 0.0
var _glide := Glide.new()
var idle := 0.0

var _model: Node3D
var _cart: MeshInstance3D
var _items: Array[MeshInstance3D] = []
var _item_mats: Array[ShaderMaterial] = []
var _smokes: Array[CPUParticles3D] = []
var _dishes: Array[Node3D] = []
var _pile: MultiMeshInstance3D  # raw food in the tub (Frank, Raj)
var _liquids: Array[MeshInstance3D] = []  # what is left in the pots (Lee, Fizz)
var _liquid: ShaderMaterial
var _fills: Array[MeshInstance3D] = []  # the same, in the sight glasses
var _fill: ShaderMaterial
var _level := 0.0
var _closed: MeshInstance3D
var body: StaticBody3D
var _collider: CollisionShape3D
var _tag: Label3D
var _sound: AudioStreamPlayer3D
var _look := ""


func setup(index: int, sfx: Sfx) -> void:
	slot = index
	_model = Node3D.new()
	add_child(_model)
	_cart = Geo.put(_model, null)
	body = StaticBody3D.new()
	_collider = CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 1.2, 1.0)
	_collider.shape = shape
	_collider.position.y = 0.6
	body.add_child(_collider)
	add_child(body)
	for i in Rules.SLOTS:
		var item := Geo.put(_model, null, Props.slot_pos(i))
		var m := Art.unique("food")
		_items.append(item)
		_item_mats.append(m)
		_smokes.append(Sfx.smoke(_model, Props.slot_pos(i) + Vector3(0, 0.08, 0), Color(0.9, 0.9, 0.9, 0.5)))
	for i in Rules.TRAY_MAX:
		var dish := Node3D.new()
		dish.position = Props.tray_pos(i)
		_model.add_child(dish)
		for k in 3:
			Geo.put(dish, null)
		_dishes.append(dish)
	_pile = MultiMeshInstance3D.new()
	_model.add_child(_pile)
	_liquid = Art.unique("broth")
	for i in Rules.SLOTS:
		var surface := Geo.put(_model, Props.mesh("liquid"))
		surface.material_override = _liquid
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_liquids.append(surface)
	_fill = Art.unique("broth", 0.0, 0.5)
	for i in Rules.SLOTS:
		var bar := Geo.put(_model, Props.mesh("fill"))
		bar.material_override = _fill
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fills.append(bar)
	var g := Geo.new()
	g.box("sign_closed", Vector3(2.0, 0.55, 0.05), Vector3.ZERO, Color.WHITE, 0.0, Vector3(0, 0, 0.12))
	_closed = g.attach(_model, Vector3(0, 1.65, -0.62))
	_tag = Label3D.new()
	_tag.font = Hud.font()
	_tag.font_size = 48
	_tag.outline_size = 14
	_tag.pixel_size = 0.007
	_tag.position.y = 3.3
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.modulate = Rules.COLORS[index].lightened(0.35)
	add_child(_tag)
	_sound = sfx.loop(self, "sizzle_loop", -80.0)
	reset(index)


func reset(character: int) -> void:
	who = character
	in_use = false
	carried = false
	flying = false
	swept = 0.0
	velocity = Vector3.ZERO
	money = 0
	spared = 0.0
	poisoned = false
	ban = 0.0
	idle = 0.0
	supply.assign([0, 0, 0, 0])
	ups.assign([0, 0, 0])
	tray.clear()
	cook.clear()
	for i in Rules.SLOTS:
		cook.append([-1.0, -1.0, 1.0, 1])


func total() -> int:
	return supply[1] + supply[2] + supply[3]


## How full the cart is, 0..1.
func level() -> float:
	return clampf(float(total()) / capacity(), 0.0, 1.0)


func capacity() -> int:
	return Rules.SUPPLY_MAX + ups[1] * Rules.STORAGE_BONUS * 2


func best_tier() -> int:
	for t: int in [3, 2, 1]:
		if supply[t] > 0:
			return t
	return 0


func usable() -> bool:
	return in_use and not carried and not flying and ban <= 0.0


## Serves anything but fresh food? That is what the health inspector is looking for.
func is_dirty() -> bool:
	return total() > supply[Rules.T_FRESH] or tray.any(func(d: Array) -> bool: return d[1] != Rules.T_FRESH)


# --- Host rules ----------------------------------------------------------

func tick(delta: float, town: Town) -> void:
	ban = maxf(ban - delta, 0.0)
	var rate := 1.0 + Rules.FAST_BONUS * ups[0]
	var burnt: float = Rules.CHARS[who].burnt
	for c: Array in cook:
		if c[0] >= 0.0:
			c[0] = minf(c[0] + delta * rate, burnt)
	if flying and swept <= 0.0:
		velocity.y -= GRAVITY * delta
		var next := position + velocity * delta
		if not town.is_free(Vector3(next.x, 0, position.z)):
			velocity.x *= -0.5
		if not town.is_free(Vector3(position.x, 0, next.z)):
			velocity.z *= -0.5
		position += velocity * delta
		rotation.y += delta * velocity.length() * 0.5
		if position.y <= 0.0 and velocity.y < 0.0:
			position.y = 0.0
			if velocity.y < -3.0:
				velocity = Vector3(velocity.x * 0.6, -velocity.y * 0.35, velocity.z * 0.6)
			else:
				flying = false
				velocity = Vector3.ZERO
				position = town.nearest_free(position)


## Carts cannot be destroyed, only sent flying with their stock spilling out.
func launch(push: Vector3, spill: int) -> void:
	carried = false
	flying = true
	velocity = push
	for i in spill:
		var t := best_tier()
		if t > 0:
			supply[t] -= 1
	if spill >= 4:
		tray.clear()
		for c: Array in cook:
			c[0] = -1.0


## Returns the name of what happened, for sounds and messages.
func use_slot(i: int, prep: float) -> String:
	if i < 0 or i >= Rules.SLOTS or not usable():
		return ""
	var c: Array = cook[i]
	var info := Rules.CHARS[who]
	if c[0] < 0.0:
		var tier := best_tier()
		if tier == 0:
			return "empty"
		if who == Rules.FIZZ:
			if tray.size() >= Rules.TRAY_MAX:
				return "full"
			supply[tier] -= 1
			if prep > 1.0:
				return "spill"
			tray.append([Rules.prep_quality(who, prep), tier, 0, filth])
			return "done"
		supply[tier] -= 1
		c[0] = 0.0
		c[1] = -1.0
		c[2] = Rules.prep_quality(who, prep)
		c[3] = tier
		return "place"
	if info.flip and c[1] < 0.0 and c[0] < info.burnt:
		c[1] = c[0]
		c[0] = 0.0
		return "flip"
	if c[0] >= info.burnt:
		c[0] = -1.0
		return "burnt"
	if tray.size() >= Rules.TRAY_MAX:
		return "full"
	tray.append([Rules.cook_quality(who, c[0], c[1], c[2]), c[3], 0, filth])
	c[0] = -1.0
	return "done"


func toggle_top(i: int) -> bool:
	if tray.is_empty() or not usable():
		return false
	tray[0][2] = int(tray[0][2]) ^ (1 << i)
	return true


func dump() -> void:
	supply.assign([0, 0, 0, 0])
	tray.clear()
	poisoned = false
	for c: Array in cook:
		c[0] = -1.0


# --- Sync ----------------------------------------------------------------

func pack() -> PackedFloat32Array:
	var out := PackedFloat32Array([in_use, who, carried, flying, position.x, position.y, position.z, rotation.y, money, filth, ban,
		supply[1], supply[2], supply[3], ups[0], ups[1], ups[2]])
	for c: Array in cook:
		out.append_array(PackedFloat32Array(c))
	for d: Array in tray:
		out.append_array(PackedFloat32Array(d))
	return out


func unpack(d: PackedFloat32Array) -> void:
	in_use = d[0] > 0.5
	who = int(d[1])
	carried = d[2] > 0.5
	flying = d[3] > 0.5
	net_position = Vector3(d[4], d[5], d[6])
	_pace = position.distance_to(net_position) * Player.CATCH_UP
	net_yaw = d[7]
	money = int(d[8])
	filth = int(d[9])
	ban = d[10]
	for i in 3:
		supply[i + 1] = int(d[11 + i])
	for i in 3:
		ups[i] = int(d[14 + i])
	for i in Rules.SLOTS:
		cook[i] = [d[17 + i * 4], d[18 + i * 4], d[19 + i * 4], int(d[20 + i * 4])]
	tray.clear()
	var k := 17 + Rules.SLOTS * 4
	while k + 3 < d.size():
		tray.append([d[k], int(d[k + 1]), int(d[k + 2]), int(d[k + 3])])
		k += 4


func follow(delta: float) -> void:
	if position.distance_to(net_position) > 6.0:
		position = net_position
	position = position.move_toward(net_position, _pace * delta)
	rotation.y = lerp_angle(rotation.y, net_yaw, 1.0 - exp(-delta * 18.0))


# --- Looks ---------------------------------------------------------------

static func cooked_color(who_: int, t: float) -> Color:
	var c := Rules.CHARS[who_]
	var raw: Color = [Color(1.0, 0.62, 0.55), Color(1.0, 0.95, 0.8), Color(1.0, 0.94, 0.82), Color.WHITE][who_]
	var done: Color = [Color(0.78, 0.36, 0.16), Color(1.0, 0.84, 0.42), Color(0.95, 0.68, 0.34), Color.WHITE][who_]
	if t < c.from:
		return raw.lerp(done, t / c.from * 0.8)
	if t <= c.to:
		return done
	return done.lerp(Color(0.1, 0.08, 0.07), clampf((t - c.to) / (c.burnt - c.to), 0.0, 1.0))


## Draws the cart somewhere slightly else than it is: between two steps, or right in front of whoever is looking.
func show_at(where: Transform3D) -> void:
	_model.transform = transform.affine_inverse() * where


func between() -> Transform3D:
	return _glide.between(position, rotation.y)


func refresh(delta: float) -> void:
	visible = in_use
	_collider.disabled = not in_use or carried or flying
	if not in_use:
		_sound.stop()
		return
	var look := "%d" % who
	if look != _look:
		_look = look
		_cart.mesh = Props.cart(who, Rules.COLORS[slot])
		for i in Rules.SLOTS:
			_items[i].mesh = Props.slot_mesh(who)
			if who != Rules.FIZZ:
				_items[i].set_surface_override_material(0, _item_mats[i])
				_item_mats[i].set_shader_parameter("tex", Art.tex(Props.slot_picture(who)))
		_fill_tub()
		for k in 2:
			var old := _model.get_node_or_null("Top%d" % k)
			if old:
				old.free()
			Geo.put(_model, Props.top_mesh(who, k), Props.top_pos(k)).name = "Top%d" % k
		_sound.stream = _sound.stream if who in [Rules.FRANK, Rules.RAJ] else (get_parent().sfx as Sfx).stream("bubble_loop")
	_draw_stock(delta)
	var busy := 0
	for i in Rules.SLOTS:
		var c: Array = cook[i]
		var on: bool = c[0] >= 0.0
		var drink := who == Rules.FIZZ
		_items[i].visible = on or drink
		if drink:
			_items[i].position = Props.slot_pos(i) + Vector3(0, -0.11, 0.2)
			continue
		if on:
			busy += 1
			var t: float = c[0]
			_items[i].position = Props.slot_pos(i) + [Vector3(0, 0.03, 0), Vector3(0, lerpf(-0.045, 0.085, _level), 0), Vector3(0, -0.035, 0), Vector3.ZERO][who]
			_items[i].rotation.z = 0.0 if c[1] < 0.0 else PI
			var tint := cooked_color(who, maxf(t * 0.75, c[1])) if c[1] >= 0.0 else cooked_color(who, t)
			_item_mats[i].set_shader_parameter("tint", tint)
			var info := Rules.CHARS[who]
			var late: float = clampf((t - info.to) / (info.burnt - info.to), 0.0, 1.0)
			_smokes[i].color = Color(0.92, 0.92, 0.92, 0.4).lerp(Color(0.12, 0.1, 0.1, 0.9), late)
		_smokes[i].emitting = on or who == Rules.LEE
		if who == Rules.LEE and not on:
			_smokes[i].color = Color(0.95, 0.95, 0.95, 0.3)
	for i in Rules.TRAY_MAX:
		_dishes[i].visible = i < tray.size()
		if i < tray.size():
			_dishes[i].get_child(0).mesh = Props.mesh("dish:%d" % who)
			for k in 2:
				_dishes[i].get_child(k + 1).mesh = Props.topping(who, k) if int(tray[i][2]) & (1 << k) else null
	_closed.visible = ban > 0.0
	_tag.text = "%s  %s" % [get_parent().title(slot), Rules.cash(money, true)]
	_model.rotation.x = lerpf(_model.rotation.x, sin(Time.get_ticks_msec() * 0.02) * 0.8 if flying else (0.09 if carried else 0.0), 1.0 - exp(-delta * 12.0))
	var loud := -9.0 if busy > 0 or who == Rules.LEE else -80.0
	_sound.volume_db = loud
	if loud > -40.0 and not _sound.playing:
		_sound.play()
	elif loud < -40.0:
		_sound.stop()


const PILE := 20


func _fill_tub() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Props.mesh("sausage" if who == Rules.FRANK else "ball")
	mm.instance_count = PILE
	for i in PILE:
		mm.set_instance_transform(i, Props.pile_at(who, i))
	_pile.multimesh = mm


static func stock_color(who_: int, tier: int) -> Color:
	var best: Color = [Color(0.93, 0.5, 0.42), Color(0.92, 0.66, 0.34), Color(1.0, 0.93, 0.8), Color(0.62, 0.27, 0.12)][who_]
	# Scraps look like scraps, fresh food practically glows, and nobody asks about the red one.
	return [best, best.lerp(Color(0.42, 0.38, 0.24), 0.6), best.lightened(0.12), Color(0.62, 0.16, 0.12)][tier]


## The tub empties piece by piece, best food on top. The pots sink towards the red line.
func _draw_stock(delta: float) -> void:
	_level = lerpf(_level, level(), 1.0 - exp(-delta * 5.0))
	var piled := who in [Rules.FRANK, Rules.RAJ]
	_pile.visible = piled
	if piled:
		var shown := ceili(level() * PILE)
		_pile.multimesh.visible_instance_count = shown
		var below := 0.0
		var i := 0
		for t: int in [1, 2, 3]:
			below += float(supply[t]) / capacity() * PILE
			while i < mini(ceili(below), shown):
				var c := stock_color(who, t).darkened(0.12 * absf(sin(i * 7.3)))
				_pile.multimesh.set_instance_color(i, c)
				i += 1
	var mixed := Color(0, 0, 0)
	for t: int in [1, 2, 3]:
		mixed += stock_color(who, t) * (float(supply[t]) / maxi(total(), 1))
	if total() > 0:
		for m: ShaderMaterial in [_liquid, _fill]:
			m.set_shader_parameter("tint", mixed)
	for i in Rules.SLOTS:
		_liquids[i].visible = _level > 0.01 and (who == Rules.LEE or (who == Rules.FIZZ and i == 0))
		_fills[i].visible = _liquids[i].visible
		if _liquids[i].visible:
			var span := Props.liquid(who, i)
			var r: Vector2 = span[2].lerp(span[3], _level)
			_liquids[i].position = span[0].lerp(span[1], _level)
			_liquids[i].scale = Vector3(r.x, 1, r.y)
			var glass := Props.sight_glass(who, i)
			_fills[i].position = glass[0] + Vector3(0, 0, 0.003)
			_fills[i].scale = Vector3(glass[1] - 0.008, glass[2] * _level, 0.012)
			_liquids[i].rotation.x = sin(Time.get_ticks_msec() * 0.006) * (0.05 if carried else 0.0)


func queue_spot(i: int) -> Vector3:
	return position - basis.z * (1.5 + 0.85 * i) + basis.x * sin(i * 1.3) * 0.25


func station() -> Vector3:
	return position + basis.z * 1.25
