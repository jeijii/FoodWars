class_name Hud
extends Control
## Everything drawn over the game: money race, prompts, cooking gauges, orders and markers.

const LOW := 4  # servings left when the warnings start

const INK := Color(0.08, 0.06, 0.05, 0.78)
const CREAM := Color(0.98, 0.94, 0.82)
const GOLD := Color(1.0, 0.8, 0.25)

static var _font: SystemFont

var game: Node
var hit := 0.0
var show_help := false
var win_shown := 0.0
var _messages: Array[Dictionary] = []
var _money := 0.0
var _started := false
var _pot_level := 0.0
var _last_stock := 0
var _splats: Array[Dictionary] = []  # muck on the camera lens


static func font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Impact", "Haettenschweiler", "Arial Black", "DejaVu Sans Condensed"])
		_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func begin() -> void:
	_started = true
	message("Serve food, get rich. First to $%d wins" % Rules.WIN_MONEY, -1)
	message("Your cart is empty. Dig something out of a TRASH bin first", -1)
	message("Press H for the controls", -1)


func end() -> void:
	_started = false
	_messages.clear()
	_splats.clear()
	show_help = false


func splatter(count: int, color: Color) -> void:
	for i in count:
		_splats.append({"at": Vector2(randf(), randf()), "size": randf_range(0.12, 0.42), "turn": randf() * TAU, "kind": randi() % 3, "color": color.lightened(randf() * 0.15), "t": 0.0})


func message(words: String, slot: int) -> void:
	_messages.append({"text": words, "color": Rules.COLORS[slot].lightened(0.35) if slot >= 0 else CREAM, "t": 0.0})
	if _messages.size() > 6:
		_messages.pop_front()


func _process(delta: float) -> void:
	hit = maxf(hit - delta * 5.0, 0.0)
	win_shown += delta
	for m in _messages:
		m.t += delta
	_messages = _messages.filter(func(m: Dictionary) -> bool: return m.t < 6.5)
	for s in _splats:
		s.t += delta
		s.at.y += delta * 0.025 * s.t
	_splats = _splats.filter(func(s: Dictionary) -> bool: return s.t < 5.0)
	queue_redraw()


func words(at: Vector2, text: String, size_px: int, color := CREAM, align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var w := font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var x := at.x - (w / 2.0 if align == HORIZONTAL_ALIGNMENT_CENTER else (w if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	draw_string_outline(font(), Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, maxi(size_px / 5, 4), Color(0.06, 0.04, 0.03, color.a))
	draw_string(font(), Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
	return w


func bar(rect: Rect2, amount: float, color: Color) -> void:
	draw_rect(rect.grow(3), INK)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(amount, 0.0, 1.0), rect.size.y)), color)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(amount, 0.0, 1.0), rect.size.y * 0.35)), Color(1, 1, 1, 0.18))


func icon(name: String, center: Vector2, size_px: float, tint := Color.WHITE) -> void:
	draw_texture_rect(Art.tex("icon_" + name), Rect2(center - Vector2.ONE * size_px / 2, Vector2.ONE * size_px), false, tint)


func _key(at: Vector2, key: String, text: String, color := CREAM) -> void:
	var w := font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var kw := font().get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 18
	var x := at.x - (w + kw + 10) / 2
	draw_rect(Rect2(x - 10, at.y - 25, w + kw + 30, 36), INK)
	draw_rect(Rect2(x - 2, at.y - 21, kw, 28), color)
	draw_string(font(), Vector2(x + 7, at.y), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.1, 0.08, 0.06))
	draw_string(font(), Vector2(x + kw + 8, at.y + 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, CREAM)


func _draw() -> void:
	if not _started or not game.playing:
		return
	var me: Player = game.players[game.my_slot]
	var stall: Stall = game.stalls[game.my_slot]
	for s in _splats:
		var px: float = s.size * size.y
		draw_set_transform(s.at * size, s.turn)
		draw_texture_rect(Art.tex("splat%d" % s.kind), Rect2(-px / 2, -px / 2, px, px), false, Color(s.color, clampf(5.0 - s.t, 0.0, 0.92)))
	draw_set_transform(Vector2.ZERO)
	_markers(me, stall)
	if me.state != Player.DEAD:
		_gauges(me, stall)
		_crosshair(me)
	_score()
	_clock()
	_status(me, stall)
	_prompts(me, stall)
	_feed()
	if show_help:
		_help(me)
	if game.winner >= 0:
		_victory()


func _crosshair(me: Player) -> void:
	var c := size / 2
	var hot: bool = not game.station.is_empty()
	if me.relieving() > 0:  # keep the view clear
		var b := Vector2(size.x / 2, size.y - 110)
		words(b, "HOLD IT...  OR RATHER, DON'T", 26, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		bar(Rect2(b.x - 130, b.y + 14, 260, 14), me.hold_time / me.hold_need, GOLD)
		return
	var color := GOLD if hot else CREAM
	var gap := 5.0 if hot else 8.0
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + d * gap, c + d * (gap + 7), Color.BLACK, 5)
		draw_line(c + d * gap, c + d * (gap + 7), color, 2)
	if hit > 0.0:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * 9, c + d * 18, Color(1, 0.3, 0.2, hit), 4)
	if me.hold_time > 0.0 and not me.hold_kind.is_empty():
		draw_arc(c, 34, 0, TAU, 40, INK, 11)
		draw_arc(c, 34, -PI / 2, -PI / 2 + TAU * me.hold_time / me.hold_need, 40, GOLD, 7)


func _score() -> void:
	var order: Array = range(4).filter(func(i: int) -> bool: return game.stalls[i].in_use)
	order.sort_custom(func(a: int, b: int) -> bool: return game.stalls[a].money > game.stalls[b].money)
	var y := 20.0
	for i: int in order:
		var s: Stall = game.stalls[i]
		var mine: bool = i == game.my_slot
		var h := 32.0 if mine else 24.0
		draw_rect(Rect2(18, y, 268, h), INK)
		draw_rect(Rect2(18, y, 268 * clampf(float(s.money) / Rules.WIN_MONEY, 0.0, 1.0), h), Rules.COLORS[i].darkened(0.15))
		draw_rect(Rect2(18, y, 5, h), Rules.COLORS[i])
		words(Vector2(32, y + h - 7), game.title(i) + (" (YOU)" if mine else ""), 22 if mine else 17)
		words(Vector2(278, y + h - 7), "$%d" % s.money, 24 if mine else 18, GOLD if mine else CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		y += h + 5


func _clock() -> void:
	var hour: float = game.hour_now()
	var left := maxi(int(Rules.MATCH_SECONDS - game.clock), 0)
	var c := Vector2(size.x / 2, 0)
	draw_rect(Rect2(c.x - 92, 12, 184, 40), INK)
	words(c + Vector2(-80, 42), "%02d:%02d" % [int(hour), int(fmod(hour, 1.0) * 6) * 10], 28, Color(0.65, 0.78, 1.0) if Town.darkness(hour) > 0.5 else GOLD)
	words(c + Vector2(80, 40), "%d:%02d left" % [left / 60, left % 60], 20, CREAM, HORIZONTAL_ALIGNMENT_RIGHT)


func _status(me: Player, stall: Stall) -> void:
	var base := Vector2(20, size.y - 24)
	bar(Rect2(base.x, base.y - 18, 230, 18), me.hp / Rules.HP, Color(0.85, 0.22, 0.18) if me.hp < 35 else Color(0.35, 0.75, 0.3))
	words(base + Vector2(8, -2), "%d" % maxi(int(me.hp), 0), 17)
	var info := Rules.CHARS[me.who]
	var ready_amount := 1.0
	if me.who == Rules.RAJ:
		ready_amount = me.fuel / 100.0
	elif info.cooldown > 0.0:
		ready_amount = 1.0 - me.cooldown / info.cooldown
	if me.who == Rules.FIZZ and me.charge >= 0.0:
		ready_amount = minf(me.charge / 1.8, 1.0)
	bar(Rect2(base.x, base.y - 48, 230, 12), ready_amount, GOLD if ready_amount >= 1.0 else Color(0.8, 0.55, 0.25))
	words(base + Vector2(0, -56), "RMB  " + info.ability, 18, CREAM if ready_amount > 0.15 else Color(0.6, 0.55, 0.5))

	# Stock, power-ups and weapon on the right.
	var x := size.x - 24
	var y := size.y - 24
	_pot(Rect2(x - 92, y - 84, 92, 84), stall)
	y -= 124
	for t: int in [1, 2, 3, 4]:
		if stall.supply[t] > 0:
			words(Vector2(x, y), "%d %s" % [stall.supply[t], Rules.TIER_NAMES[t]], 20, Rules.TIER_COLORS[t].lightened(0.2), HORIZONTAL_ALIGNMENT_RIGHT)
			y -= 24
	var ix := x - 18
	for k in 3:
		for n in stall.ups[k]:
			icon(["fast", "storage", "price"][k], Vector2(ix, y - 12), 34)
			ix -= 36
	if ix < x - 18:
		y -= 44
	if me.weapon > 0:
		icon(["", "pistol", "rocket", "mine"][me.weapon], Vector2(x - 22, y - 16), 46)
		words(Vector2(x - 52, y - 6), "%s  x%d" % [Rules.WEAPON_NAMES[me.weapon], me.ammo], 24, Color(1.0, 0.55, 0.4), HORIZONTAL_ALIGNMENT_RIGHT)


func _prompts(me: Player, stall: Stall) -> void:
	var c := Vector2(size.x / 2, size.y / 2)
	var y := size.y - 96
	if me.state == Player.DEAD:
		words(c, "YOU GOT SERVED", 64, Color(1.0, 0.35, 0.25), HORIZONTAL_ALIGNMENT_CENTER)
		words(c + Vector2(0, 44), "Back at your cart in %d" % ceili(me.state_time), 28, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		return
	if me.state == Player.TIED:
		words(c + Vector2(0, 90), "TIED UP!  MASH SPACE", 44, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		bar(Rect2(c.x - 120, c.y + 110, 240, 14), me.state_time / 4.5, GOLD)
		return
	if me.state == Player.STUN:
		words(c + Vector2(0, 90), "THE SMELL...", 44, Color(0.75, 0.9, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
		return
	if stall.ban > 0.0:
		words(Vector2(c.x, 92), "SHUT DOWN BY THE INSPECTOR: %d" % ceili(stall.ban), 30, Color(1.0, 0.4, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
	if stall.carried:
		_key(Vector2(c.x, y), "G", "Park the cart. Customers line up on the far side")
		return
	if game.prep_slot >= 0 or me.relieving() > 0:
		return
	if not game.station.is_empty():
		_key(Vector2(c.x, y), "LMB", game.station.text, GOLD)
		y -= 44
	if not game.focus.is_empty() and game.focus.get("act", "") != game.station.get("act", "-"):
		if game.focus.has("alt"):
			_key(Vector2(c.x, y), "F", game.focus.alt)
			y -= 44
		_key(Vector2(c.x, y), "E", game.focus.text)
		y -= 44
	if game.station.is_empty() and game.focus.is_empty():
		var near: bool = me.position.distance_to(stall.position) < Rules.REACH + 0.4
		var goal := ""
		if me.carry > 0:
			goal = "Take the crate back to your cart"
		elif stall.total() == 0 and stall.tray.is_empty():
			goal = "Nothing to sell. Follow the TRASH arrow and dig"
		if near and stall.usable():
			_key(Vector2(c.x, y), "G", "Push the cart somewhere busier")
			y -= 44
		if goal:
			words(Vector2(c.x, y), goal, 24, GOLD, HORIZONTAL_ALIGNMENT_CENTER)


## Timing bars that float over each thing on the heat, and the ticket for whoever is next.
func _gauges(me: Player, stall: Stall) -> void:
	if me.position.distance_to(stall.position) > 3.2 or stall.carried:
		return
	var cam := me.camera
	var info := Rules.CHARS[stall.who]
	for i in Rules.SLOTS:
		var at := stall.to_global(Props.slot_pos(i) + Vector3(0, 0.2, 0))
		if cam.is_position_behind(at):
			continue
		var p := cam.unproject_position(at)
		if game.prep_slot == i:
			_gauge(p, minf(game.prep_amount(), 1.0), info.prep_from, info.prep_to, 110)
			words(p + Vector2(0, -14), "LET GO IN THE GREEN", 17, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var t: float = stall.cook[i][0]
		if t >= 0.0:
			_gauge(p, t / info.burnt, info.from / info.burnt, info.to / info.burnt, 84)
			if t >= info.from:
				var flip: bool = info.flip and stall.cook[i][1] < 0.0
				var late: bool = t > info.to
				words(p + Vector2(0, -12), ("RUINED" if t >= info.burnt else "BURNING!") if late else ("FLIP!" if flip else "READY!"), 21, Color(1.0, 0.4, 0.25) if late else Color(0.6, 1.0, 0.4), HORIZONTAL_ALIGNMENT_CENTER)
	var customer: Npc = game.front_customer(game.my_slot)
	var c := Vector2(size.x / 2, 112)
	if customer == null and stall.tray.is_empty():
		return
	draw_rect(Rect2(c.x - 170, c.y - 42, 340, 74), INK)
	draw_line(c + Vector2(0, -34), c + Vector2(0, 24), Color(1, 1, 1, 0.2), 2)
	words(c + Vector2(-85, -22), "ORDER", 16, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	words(c + Vector2(85, -22), "NEXT PLATE  (%d/%d)" % [stall.tray.size(), Rules.TRAY_MAX], 16, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	if customer:
		_tops(c + Vector2(-85, 6), info, customer.order)
	else:
		words(c + Vector2(-85, 14), "nobody yet", 18, Color(0.7, 0.66, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
	if stall.tray:
		_tops(c + Vector2(85, 6), info, int(stall.tray[0][2]))
		if customer:
			var good: bool = int(stall.tray[0][2]) == customer.order
			words(c + Vector2(0, 18), "=" if good else "≠", 34, Color(0.5, 1.0, 0.4) if good else Color(1.0, 0.45, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
	else:
		words(c + Vector2(85, 14), "cook something", 18, Color(0.7, 0.66, 0.6), HORIZONTAL_ALIGNMENT_CENTER)


func _tops(at: Vector2, info: Dictionary, mask: int) -> void:
	var names: Array[String] = []
	for k in 2:
		if mask & (1 << k):
			names.append(info.tops[k])
	if names.is_empty():
		words(at + Vector2(0, 8), "PLAIN", 22, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	for k in names.size():
		icon(names[k], at + Vector2((k - (names.size() - 1) / 2.0) * 46, 2), 42)


func _gauge(p: Vector2, amount: float, from: float, to: float, w: float) -> void:
	var r := Rect2(p.x - w / 2, p.y, w, 11)
	draw_rect(r.grow(3), INK)
	draw_rect(r, Color(0.85, 0.72, 0.35))
	draw_rect(Rect2(r.position.x + w * to, r.position.y, w * maxf(1.0 - to, 0.0), r.size.y), Color(0.7, 0.18, 0.12))
	draw_rect(Rect2(r.position.x + w * from, r.position.y, w * (minf(to, 1.0) - from), r.size.y), Color(0.35, 0.8, 0.3))
	var x := r.position.x + w * clampf(amount, 0.0, 1.0)
	draw_rect(Rect2(x - 3, r.position.y - 5, 6, r.size.y + 10), Color.BLACK)
	draw_rect(Rect2(x - 1.5, r.position.y - 4, 3, r.size.y + 8), Color.WHITE)


## A pot that empties as you sell, striped by what is in it.
func _pot(r: Rect2, stall: Stall) -> void:
	var flash := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.009)
	var low := stall.total() <= LOW
	var rim := CREAM if not low else Color(1.0, 0.3, 0.2).lerp(CREAM, flash * 0.6)
	draw_rect(Rect2(r.position.x - 10, r.position.y + 16, 10, 16), rim)
	draw_rect(Rect2(r.end.x, r.position.y + 16, 10, 16), rim)
	draw_rect(r.grow(5), rim)
	draw_rect(r, Color(0.09, 0.08, 0.08))
	_pot_level = lerpf(_pot_level, stall.level(), 0.12)
	var y := r.end.y
	for t: int in [1, 2, 3, 4]:
		var share := _pot_level * stall.supply[t] / maxi(stall.total(), 1) * r.size.y
		draw_rect(Rect2(r.position.x, y - share, r.size.x, share), Rules.TIER_COLORS[t].darkened(0.12))
		y -= share
	if _pot_level > 0.02:  # ripples
		var points := PackedVector2Array()
		for i in 13:
			points.append(Vector2(r.position.x + r.size.x * i / 12.0, y + sin(i * 0.9 + Time.get_ticks_msec() * 0.004) * 1.8))
		draw_polyline(points, Color(1, 1, 1, 0.55), 2.5)
	var line := r.end.y - r.size.y * LOW / stall.capacity()
	draw_line(Vector2(r.position.x, line), Vector2(r.end.x, line), Color(1.0, 0.25, 0.15), 2)
	words(r.position + Vector2(r.size.x / 2, 56), str(stall.total()), 38, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	var label: String = "EMPTY" if stall.total() == 0 else ("RUNNING LOW" if low else "STOCK")
	words(Vector2(r.end.x + 4, r.position.y - 14), label, 20, rim if low else GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	# Say it once in words as well.
	if stall.total() != _last_stock:
		if stall.total() == LOW and _last_stock > LOW:
			message("Only %d servings left. Time to go through some trash" % LOW, -1)
		elif stall.total() == 0 and _last_stock > 0:
			message("That was the last of it. Find a TRASH bin or a crate", -1)
		_last_stock = stall.total()


## Arrows to things worth walking to, pinned to the screen edge when they are out of view.
func _markers(me: Player, stall: Stall) -> void:
	for k in 2:
		_marker(me, game.hotspots[k] + Vector3(0, 4.5, 0), Town.HOTSPOTS[game.hotspot_ids[k]].name, Color(1.0, 0.72, 0.3), 12.0)
	if me.position.distance_to(stall.position) > 6.0:
		_marker(me, stall.position + Vector3(0, 2.8, 0), "YOUR CART", Rules.COLORS[game.my_slot].lightened(0.3), 5.0)
	if game.truck.on:
		_marker(me, game.truck.at + Vector3(0, 3.6, 0), "PREMIUM TRUCK", Color(0.5, 0.95, 0.6), 4.0)
	for p: Dictionary in game.pickups:
		if p.kind == "crate" and p.arg >= 2 and me.carry == 0 and me.position.distance_to(p.at) < (60.0 if p.arg == 3 else 28.0):
			_marker(me, p.at + Vector3(0, 1.0, 0), Rules.TIER_NAMES[p.arg], Rules.TIER_COLORS[p.arg].lightened(0.2), 2.5, false)
	if stall.total() <= LOW and me.carry == 0:
		var best := -1
		for i in Town.BINS.size():
			if game.bin_cooldowns[i] <= 0.0 and (best < 0 or me.position.distance_to(Town.BINS[i]) < me.position.distance_to(Town.BINS[best])):
				best = i
		if best >= 0:
			_marker(me, Town.BINS[best] + Vector3(0, 2.0, 0), "TRASH", Color(0.65, 0.85, 0.6), 2.5)


func _marker(me: Player, at: Vector3, text: String, color: Color, hide_within: float, pin := true) -> void:
	var d := Vector2(at.x - me.position.x, at.z - me.position.z).length()
	if d < hide_within:
		return
	var cam := me.camera
	var behind := cam.is_position_behind(at)
	var p := cam.unproject_position(at)
	var box := Rect2(Vector2(70, 170), size - Vector2(140, 330))
	if behind or not box.has_point(p):
		if not pin:
			return
		var local := cam.global_basis.inverse() * (at - cam.global_position)
		var dir := Vector2(local.x, -local.y * 0.3)
		p = Vector2(box.end.x if dir.x > 0 else box.position.x, clampf(p.y if not behind else size.y / 2, box.position.y, box.end.y))
		var s := signf(dir.x)
		draw_colored_polygon(PackedVector2Array([p + Vector2(s * 44, -8), p + Vector2(s * 60, 0), p + Vector2(s * 44, 8)]), color)
	else:
		draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 6), p + Vector2(7, 6), p + Vector2(0, 16)]), color)
	words(p, text, 17, color, HORIZONTAL_ALIGNMENT_CENTER)
	words(p + Vector2(0, -18), "%dm" % int(d), 14, Color(color, 0.85), HORIZONTAL_ALIGNMENT_CENTER)


func _feed() -> void:
	var y := 34.0
	for m in _messages:
		words(Vector2(size.x - 24, y), m.text, 20, Color(m.color, clampf(6.5 - m.t, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_RIGHT)
		y += 27


func _help(me: Player) -> void:
	var info := Rules.CHARS[me.who]
	var r := Rect2(size / 2 - Vector2(340, 230), Vector2(680, 460))
	draw_rect(r, Color(0.08, 0.06, 0.05, 0.93))
	draw_rect(r, GOLD, false, 3)
	var y := r.position.y + 44
	words(Vector2(size.x / 2, y), "%s: %s" % [info.name, info.food.to_upper()], 34, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	y += 14
	var lines: Array = [["Cook", info.how], ["Order", "Match the toppings over their head, then serve with E"], ["Power", info.power], ["Passive", info.passive], ["", ""],
		["WASD Shift Space", "Move, sprint, jump"], ["Left click", "Use the cart when aiming at it, otherwise hit or shoot"], ["E", "Serve, pick up, load. Hold it to dig in bins"], ["E or F (hold)", "Ruin a rival's food, in person. F takes longer but costs them double"],
		["G", "Push the cart, and park it again"], ["X (hold)", "Throw out your stock, if your customers are exploding"], ["Q", "Drop what you hold"], ["M / Esc / H", "Music / menu / this page"]]
	for l: Array in lines:
		y += 30 if l[0] else 10
		words(Vector2(r.position.x + 200, y), l[0], 19, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		words(Vector2(r.position.x + 216, y), l[1], 19)


func _victory() -> void:
	var s: Stall = game.stalls[game.winner]
	var mine: bool = game.winner == game.my_slot
	draw_rect(Rect2(0, size.y / 2 - 120, size.x, 220), Color(0.08, 0.05, 0.03, 0.85))
	words(Vector2(size.x / 2, size.y / 2 - 20), "YOU WIN!" if mine else "%s WINS" % game.title(game.winner), 88 + int(8 * sin(win_shown * 5.0)), Rules.COLORS[game.winner].lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER)
	words(Vector2(size.x / 2, size.y / 2 + 30), "$%d and a clean conscience, probably" % s.money, 28, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	words(Vector2(size.x / 2, size.y / 2 + 72), "R  play again        L  back to the lobby, to switch characters" if multiplayer.is_server() else "Waiting for the host to start again", 24, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
