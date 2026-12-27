class_name Hud
extends Control
## Everything drawn over the game: money race, prompts, cooking gauges, orders and markers.

const PANELS_EVERY := 1.0 / 30.0
const LOW := 4  # servings left when the warnings start

const INK := Color(0.08, 0.06, 0.05, 0.78)
const CREAM := Color(0.98, 0.94, 0.82)
const GOLD := Color(1.0, 0.8, 0.25)

static var _font: SystemFont

var game: Node
var hit := 0.0
var show_help := false
var _banner: Array = ["", "", 0.0]  # big words, small words, seconds left
var show_map := false
var win_shown := 0.0
var _messages: Array[Dictionary] = []
var _started := false
var _pot_level := 0.0
var _last_stock := 0
var _splats: Array[Dictionary] = []  # muck on the camera lens
var _panels: Control  # everything that does not follow the view. Text is slow to draw, so this is redrawn less often
var _panels_due := 0.0
var _on: CanvasItem = self  # which of the two is being drawn


static func font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Impact", "Haettenschweiler", "Arial Black", "DejaVu Sans Condensed"])
		_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panels = Control.new()
	add_child(_panels)
	_panels.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panels.draw.connect(_draw_panels)


func begin() -> void:
	_started = true
	message("Serve food, get rich. First to $%d wins" % Rules.WIN_MONEY, -1)
	message("Your cart is empty. Dig something out of a TRASH bin first", -1)
	message("Tab shows the map, H the controls", -1)


func end() -> void:
	_started = false
	_messages.clear()
	_banner = ["", "", 0.0]
	_splats.clear()
	show_help = false
	show_map = false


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
	_banner[2] -= delta
	for m in _messages:
		m.t += delta
	_messages = _messages.filter(func(m: Dictionary) -> bool: return m.t < 6.5)
	for s in _splats:
		s.t += delta
		s.at.y += delta * 0.025 * s.t
	_splats = _splats.filter(func(s: Dictionary) -> bool: return s.t < 5.0)
	queue_redraw()
	_panels_due -= delta
	if _panels_due <= 0.0:
		_panels_due = maxf(_panels_due + PANELS_EVERY, 0.0)
		_panels.queue_redraw()


func words(at: Vector2, text: String, size_px: int, color := CREAM, align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var w := font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var x := at.x - (w / 2.0 if align == HORIZONTAL_ALIGNMENT_CENTER else (w if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	_on.draw_string_outline(font(), Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, maxi(size_px / 5, 4), Color(0.06, 0.04, 0.03, color.a))
	_on.draw_string(font(), Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
	return w


## The largest size, up to the one given, at which the words fit.
func _fit(text: String, size_px: int, room: float) -> int:
	return mini(size_px, int(size_px * room / maxf(font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x, 1.0)))


func bar(rect: Rect2, amount: float, color: Color) -> void:
	_on.draw_rect(rect.grow(3), INK)
	_on.draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(amount, 0.0, 1.0), rect.size.y)), color)
	_on.draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(amount, 0.0, 1.0), rect.size.y * 0.35)), Color(1, 1, 1, 0.18))


func icon(name: String, center: Vector2, size_px: float, tint := Color.WHITE) -> void:
	_on.draw_texture_rect(Art.tex("icon_" + name), Rect2(center - Vector2.ONE * size_px / 2, Vector2.ONE * size_px), false, tint)


func _key(at: Vector2, key: String, text: String, color := CREAM) -> void:
	var w := font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var kw := font().get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 18
	var x := at.x - (w + kw + 10) / 2
	_on.draw_rect(Rect2(x - 10, at.y - 25, w + kw + 30, 36), INK)
	_on.draw_rect(Rect2(x - 2, at.y - 21, kw, 28), color)
	_on.draw_string(font(), Vector2(x + 7, at.y), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.1, 0.08, 0.06))
	_on.draw_string(font(), Vector2(x + kw + 8, at.y + 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, CREAM)


func _draw() -> void:
	if not _started or not game.playing:
		return
	var me: Player = game.players[game.my_slot]
	var stall: Stall = game.stalls[game.my_slot]
	for s in _splats:
		var px: float = s.size * size.y
		_on.draw_set_transform(s.at * size, s.turn)
		_on.draw_texture_rect(Art.tex("splat%d" % s.kind), Rect2(-px / 2, -px / 2, px, px), false, Color(s.color, clampf(5.0 - s.t, 0.0, 0.92)))
	_on.draw_set_transform(Vector2.ZERO)
	_markers(me, stall)
	if me.state != Player.DEAD:
		_gauges(me, stall)
		_crosshair(me)


func _draw_panels() -> void:
	if not _started or not game.playing:
		return
	_on = _panels
	var me: Player = game.players[game.my_slot]
	var stall: Stall = game.stalls[game.my_slot]
	_score()
	_clock()
	_draw_banner()
	_status(me, stall)
	if me.state != Player.DEAD and not me.driving:
		_bag(me)
	_prompts(me, stall)
	_feed()
	if show_map:
		_map(me)
	if show_help:
		_help(me)
	if game.winner >= 0:
		_victory()
	_on = self


func _crosshair(me: Player) -> void:
	var c := size / 2
	var hot: bool = not game.station.is_empty()
	if me.relieving() > 0:  # keep the view clear
		var b := Vector2(size.x / 2, size.y - 130)
		words(b, "HOLD IT...  OR RATHER, DON'T", 26, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		bar(Rect2(b.x - 130, b.y + 14, 260, 14), me.hold_time / me.hold_need, GOLD)
		return
	var color := GOLD if hot else CREAM
	var gap := 5.0 if hot else 8.0
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_on.draw_line(c + d * gap, c + d * (gap + 7), Color.BLACK, 5)
		_on.draw_line(c + d * gap, c + d * (gap + 7), color, 2)
	if hit > 0.0:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_on.draw_line(c + d * 9, c + d * 18, Color(1, 0.3, 0.2, hit), 4)
	if me.hold_time > 0.0 and not me.hold_kind.is_empty():
		_on.draw_arc(c, 34, 0, TAU, 40, INK, 11)
		_on.draw_arc(c, 34, -PI / 2, -PI / 2 + TAU * me.hold_time / me.hold_need, 40, GOLD, 7)


func _score() -> void:
	var order: Array = range(4).filter(func(i: int) -> bool: return game.stalls[i].in_use)
	order.sort_custom(func(a: int, b: int) -> bool: return game.stalls[a].money > game.stalls[b].money)
	var y := 20.0
	for i: int in order:
		var s: Stall = game.stalls[i]
		var mine: bool = i == game.my_slot
		var h := 32.0 if mine else 24.0
		_on.draw_rect(Rect2(18, y, 268, h), INK)
		_on.draw_rect(Rect2(18, y, 268 * clampf(float(s.money) / Rules.WIN_MONEY, 0.0, 1.0), h), Rules.COLORS[i].darkened(0.15))
		_on.draw_rect(Rect2(18, y, 5, h), Rules.COLORS[i])
		words(Vector2(32, y + h - 7), game.title(i) + (" (YOU)" if mine else ""), 22 if mine else 17)
		words(Vector2(278, y + h - 7), "$%d" % s.money, 24 if mine else 18, GOLD if mine else CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		y += h + 5


func _clock() -> void:
	var hour: float = game.hour_now()
	var open := Rules.is_open(hour)
	var left := maxi(int(Rules.MATCH_SECONDS - game.clock), 0)
	var c := Vector2(size.x / 2, 0)
	_on.draw_rect(Rect2(c.x - 130, 10, 260, 64), INK)
	# A clock face that shows opening hours in green. It is a 24 hour clock, with noon at the top.
	var mid := c + Vector2(-96, 42)
	var way := func(h: float) -> float: return PI / 2 + TAU * h / 24.0
	_on.draw_circle(mid, 27, Color(0.12, 0.1, 0.09))
	_on.draw_arc(mid, 23, way.call(Rules.OPENS), way.call(Rules.CLOSES), 24, Color(0.35, 0.75, 0.3), 7)
	_on.draw_arc(mid, 23, way.call(Rules.CLOSES), way.call(Rules.OPENS + 24.0), 24, Color(0.25, 0.28, 0.45), 7)
	_on.draw_line(mid, mid + Vector2.from_angle(way.call(hour)) * 25, CREAM, 4)
	_on.draw_circle(mid, 4, CREAM)
	words(c + Vector2(-58, 40), "%02d:%02d" % [int(hour), int(fmod(hour, 1.0) * 6) * 10], 30, GOLD if open else Color(0.65, 0.78, 1.0))
	words(c + Vector2(120, 38), "%d:%02d left" % [left / 60, left % 60], 19, CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
	var change := ceili(Rules.until_change(game.clock))
	var soon := open and change <= 15
	words(c + Vector2(-58, 65), ("OPEN, closes in %d" if open else "CLOSED, opens in %d") % change, 18, Color(1.0, 0.45, 0.3) if soon else (Color(0.5, 1.0, 0.4) if open else Color(0.65, 0.78, 1.0)))
	# Where the cart stands, and what people there are willing to pay.
	var here := Town.district(game.stalls[game.my_slot].position)
	var rate: float = game.going_rate(here)
	words(c + Vector2(0, 95), "%s pays %d%%%s" % [Town.HOTSPOTS[here].name, roundi(rate * 100), "   PAYDAY %d" % ceili(game.double_left) if game.double_left > 0.0 else ""], 20, _rate_color(rate), HORIZONTAL_ALIGNMENT_CENTER)


func announce(big: String, small: String) -> void:
	_banner = [big, small, 4.0]
	message(small, -1)


func _draw_banner() -> void:
	if _banner[2] <= 0.0:
		return
	var seen := clampf(_banner[2], 0.0, 1.0)
	var c := Vector2(size.x / 2, size.y * 0.33)
	_on.draw_rect(Rect2(0, c.y - 58, size.x, 96), Color(0.08, 0.05, 0.03, 0.75 * seen))
	words(c, _banner[0], 58, Color(1.0, 0.45, 0.2, seen), HORIZONTAL_ALIGNMENT_CENTER)
	words(c + Vector2(0, 28), _banner[1], 21, Color(CREAM, seen), HORIZONTAL_ALIGNMENT_CENTER)


## What is in each pocket. The number is the key.
func _bag(me: Player) -> void:
	var box := Vector2(74, 58)
	var from := Vector2(size.x / 2 - (box.x + 6) * Player.BAG / 2, size.y - box.y - 14)
	for i in Player.BAG:
		var r := Rect2(from + Vector2((box.x + 6) * i, 0), box)
		var item: Array = me.bag[i]
		_on.draw_rect(r, INK)
		if i == me.held:
			_on.draw_rect(r, GOLD, false, 3)
		var mid := r.get_center() + Vector2(6, -4)
		if i == 0:
			words(mid + Vector2(0, 8), {Rules.FRANK: "TONGS", Rules.LEE: "LADLE", Rules.RAJ: "PEEL", Rules.FIZZ: "CAN"}[me.who], 17, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		elif item[0] == Player.CRATE:
			_on.draw_texture_rect(Art.tex("crate"), Rect2(mid - Vector2(17, 17), Vector2(34, 34)), false, Rules.TIER_COLORS[item[1]].lightened(0.35))
			words(Vector2(mid.x, r.end.y - 4), Rules.TIER_NAMES[item[1]].to_lower(), 13, Rules.TIER_COLORS[item[1]].lightened(0.35), HORIZONTAL_ALIGNMENT_CENTER)
		elif item[0] == Player.WEAPON:
			icon(["", "pistol", "rocket", "mine"][item[1]], mid, 42)
		if item[0] != Player.EMPTY:
			words(r.end - Vector2(5, 20 if item[0] == Player.CRATE else 5), "%d" % item[2], 17, CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		words(r.position + Vector2(5, 17), str(i + 1), 16, GOLD if i == me.held else Color(0.7, 0.66, 0.6))
	if me.bag[me.held][0] != Player.EMPTY:
		_key(Vector2(from.x + (box.x + 6) * Player.BAG + 62, size.y - 32), "Q", "Drop")


static func _rate_color(rate: float) -> Color:
	return Color(1.0, 0.4, 0.3).lerp(GOLD, clampf((rate - 0.5) / 0.4, 0.0, 1.0)).lerp(Color(0.5, 1.0, 0.4), clampf((rate - 0.9) / 0.4, 0.0, 1.0))


## The town from above: who is hungry, where the bins are, and where everybody has parked.
func _map(me: Player) -> void:
	var side := minf(size.y - 150, size.x - 80)
	var r := Rect2((size.x - side) / 2, 92, side, side)
	var k := side / (Town.HALF * 2)
	var on := func(at: Vector3) -> Vector2: return r.get_center() + Vector2(at.x, at.z) * k
	_on.draw_rect(r.grow(10), Color(0.08, 0.06, 0.05, 0.94))
	_on.draw_rect(r, Color(0.36, 0.34, 0.31))
	for i in Town.HOTSPOTS.size():
		var mid: Vector2 = on.call(Vector3(-29.5 + 29.5 * floorf((Town.HOTSPOTS[i].at.x + 48.0) / 32.0), 0, -29.5 + 29.5 * floorf((Town.HOTSPOTS[i].at.z + 48.0) / 32.0)))
		_on.draw_rect(Rect2(mid - Vector2.ONE * 11.5 * k, Vector2.ONE * 23 * k), Color(_rate_color(game.going_rate(i)), 0.34))
	for f: Rect2 in game.town.footprints:
		var b := Rect2(r.get_center() + f.position * k, f.size * k).intersection(r)
		_on.draw_rect(b, Color(0.17, 0.14, 0.12))
	for i in Town.BINS.size():
		if game.bin_cooldowns[i] <= 0.0:
			var at: Vector2 = on.call(Town.BINS[i])
			_on.draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Color(0.45, 1.0, 0.4) if Town.rich_bin(i) else Color(0.55, 0.65, 0.5))
	for i in Town.HOTSPOTS.size():
		var at: Vector2 = on.call(Vector3(-29.5 + 29.5 * floorf((Town.HOTSPOTS[i].at.x + 48.0) / 32.0), 0, -38.0 + 29.5 * floorf((Town.HOTSPOTS[i].at.z + 48.0) / 32.0)))
		var rate: float = game.going_rate(i)
		words(at, Town.HOTSPOTS[i].name, 17, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		words(at + Vector2(0, 23), "%d%%%s" % [roundi(rate * 100), "  RUSH" if i in game.hotspot_ids else ""], 21, _rate_color(rate), HORIZONTAL_ALIGNMENT_CENTER)
	if game.truck.on:
		var at: Vector2 = on.call(game.truck.at)
		_on.draw_rect(Rect2(at - Vector2(9, 9), Vector2(18, 18)), Color.BLACK)
		_on.draw_rect(Rect2(at - Vector2(7, 7), Vector2(14, 14)), Color.WHITE)
	if game.tornado.on:
		_on.draw_circle(on.call(game.tornado.at), 11, Color(0.75, 0.7, 0.62))
		words(on.call(game.tornado.at) + Vector2(0, -14), "TORNADO", 15, Color(1.0, 0.5, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
	for s: Stall in game.stalls:
		if s.in_use:
			var at: Vector2 = on.call(s.position)
			_on.draw_rect(Rect2(at - Vector2(10, 7), Vector2(20, 14)), Color.BLACK)
			_on.draw_rect(Rect2(at - Vector2(8, 5), Vector2(16, 10)), Rules.COLORS[s.slot])
	var here: Vector2 = on.call(me.position)
	var ahead := Vector2(-sin(me.rotation.y), -cos(me.rotation.y))
	var across := Vector2(-ahead.y, ahead.x)
	_on.draw_colored_polygon(PackedVector2Array([here + ahead * 17, here - ahead * 9 + across * 10, here - ahead * 9 - across * 10]), Color.BLACK)
	_on.draw_colored_polygon(PackedVector2Array([here + ahead * 13, here - ahead * 6 + across * 7, here - ahead * 6 - across * 7]), CREAM)
	words(Vector2(size.x / 2, r.end.y + 34), "Bright green squares: fuller bins.   White: the food truck.   Tab  close", 18, CREAM, HORIZONTAL_ALIGNMENT_CENTER)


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

	var full := me.ult >= 100.0
	var on := me.ult_time > 0.0
	var glow := Color(1.0, 0.85, 0.3).lerp(Color(1.0, 0.4, 0.2), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.01))
	bar(Rect2(base.x, base.y - 94, 230, 14), me.ult_time / maxf(info.ult_seconds, 0.1) if on else me.ult / 100.0, glow if full or on else Color(0.55, 0.4, 0.75))
	words(base + Vector2(0, -102), "V  " + info.ult + ("  READY" if full else ""), 20 if full else 18, glow if full or on else Color(0.75, 0.7, 0.8))

	# Stock and power-ups on the right.
	var x := size.x - 24
	var y := size.y - 24
	_pot(Rect2(x - 92, y - 84, 92, 84), stall)
	y -= 124
	for t: int in [1, 2, 3]:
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


func _prompts(me: Player, stall: Stall) -> void:
	var c := Vector2(size.x / 2, size.y / 2)
	var y := size.y - 150
	if me.state == Player.DEAD:
		words(c, "YOU GOT SERVED", 64, Color(1.0, 0.35, 0.25), HORIZONTAL_ALIGNMENT_CENTER)
		words(c + Vector2(0, 44), "Back at your cart in %d" % ceili(me.state_time), 28, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		return
	if me.state == Player.TIED:
		words(c + Vector2(0, 90), "TIED UP!  MASH SPACE", 44, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		bar(Rect2(c.x - 120, c.y + 110, 240, 14), me.state_time / 4.5, GOLD)
		return
	if me.state == Player.SWEPT:
		words(c + Vector2(0, 90), "WHEEEEEE", 52, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		return
	if me.state == Player.STUN:
		words(c + Vector2(0, 90), "THE SMELL...", 44, Color(0.75, 0.9, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
		return
	if stall.ban > 0.0:
		words(Vector2(c.x, 210), "SHUT DOWN BY THE INSPECTOR: %d" % ceili(stall.ban), 30, Color(1.0, 0.4, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
	if me.driving:
		words(Vector2(c.x, y - 44), "%d crates of fresh food. Towed away in %d" % [game.truck.crates, ceili(game.truck.left)], 24, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		_key(Vector2(c.x, y), "WASD", "Drive to your cart")
		_key(Vector2(c.x, y + 44), "E", "Get out and unload")
		return
	if stall.carried:
		_key(Vector2(c.x, y), "G", "Park the cart. Customers line up on the far side")
		return
	if game.replacing and game.prep_slot < 0 and me.relieving() == 0:
		_key(Vector2(c.x, y + 44), "R", game.replacing)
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
			goal = "Take the crate back to your cart, or fill your pockets first" if me.has_room() else "Take it all back to your cart"
		elif stall.total() == 0 and stall.tray.is_empty():
			goal = "Nothing to sell. Follow the TRASH arrow and dig"
		if near and stall.usable():
			_key(Vector2(c.x, y), "G", "Push the cart somewhere hungrier")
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
	var c := Vector2(size.x / 2, 150)
	if customer == null and stall.tray.is_empty():
		return
	_on.draw_rect(Rect2(c.x - 170, c.y - 42, 340, 74), INK)
	_on.draw_line(c + Vector2(0, -34), c + Vector2(0, 24), Color(1, 1, 1, 0.2), 2)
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
	_on.draw_rect(r.grow(3), INK)
	_on.draw_rect(r, Color(0.85, 0.72, 0.35))
	_on.draw_rect(Rect2(r.position.x + w * to, r.position.y, w * maxf(1.0 - to, 0.0), r.size.y), Color(0.7, 0.18, 0.12))
	_on.draw_rect(Rect2(r.position.x + w * from, r.position.y, w * (minf(to, 1.0) - from), r.size.y), Color(0.35, 0.8, 0.3))
	var x := r.position.x + w * clampf(amount, 0.0, 1.0)
	_on.draw_rect(Rect2(x - 3, r.position.y - 5, 6, r.size.y + 10), Color.BLACK)
	_on.draw_rect(Rect2(x - 1.5, r.position.y - 4, 3, r.size.y + 8), Color.WHITE)


## A pot that empties as you sell, striped by what is in it.
func _pot(r: Rect2, stall: Stall) -> void:
	var flash := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.009)
	var low := stall.total() <= LOW
	var rim := CREAM if not low else Color(1.0, 0.3, 0.2).lerp(CREAM, flash * 0.6)
	_on.draw_rect(Rect2(r.position.x - 10, r.position.y + 16, 10, 16), rim)
	_on.draw_rect(Rect2(r.end.x, r.position.y + 16, 10, 16), rim)
	_on.draw_rect(r.grow(5), rim)
	_on.draw_rect(r, Color(0.09, 0.08, 0.08))
	_pot_level = lerpf(_pot_level, stall.level(), 0.3)
	var y := r.end.y
	for t: int in [1, 2, 3]:
		var share := _pot_level * stall.supply[t] / maxi(stall.total(), 1) * r.size.y
		_on.draw_rect(Rect2(r.position.x, y - share, r.size.x, share), Rules.TIER_COLORS[t].darkened(0.12))
		y -= share
	if _pot_level > 0.02:  # ripples
		var points := PackedVector2Array()
		for i in 13:
			points.append(Vector2(r.position.x + r.size.x * i / 12.0, y + sin(i * 0.9 + Time.get_ticks_msec() * 0.004) * 1.8))
		_on.draw_polyline(points, Color(1, 1, 1, 0.55), 2.5)
	var line := r.end.y - r.size.y * LOW / stall.capacity()
	_on.draw_line(Vector2(r.position.x, line), Vector2(r.end.x, line), Color(1.0, 0.25, 0.15), 2)
	words(r.position + Vector2(r.size.x / 2, 56), str(stall.total()), 38, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	var label: String = "EMPTY" if stall.total() == 0 else ("RUNNING LOW" if low else "STOCK")
	words(Vector2(r.end.x + 4, r.position.y - 14), label, 20, rim if low else GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	# Say it once in words as well.
	if stall.total() != _last_stock:
		if stall.total() == LOW and _last_stock > LOW:
			message("Only %d servings left. Time to go through some trash" % LOW, -1)
		elif stall.total() == 0 and _last_stock > 0:
			message("That was the last of it. Find a TRASH bin or the food truck", -1)
		_last_stock = stall.total()


## Arrows to things worth walking to, pinned to the screen edge when they are out of view.
func _markers(me: Player, stall: Stall) -> void:
	for k in 2:
		_marker(me, game.hotspots[k] + Vector3(0, 4.5, 0), "%s  %d%%" % [Town.HOTSPOTS[game.hotspot_ids[k]].name, roundi(game.going_rate(game.hotspot_ids[k]) * 100)], Color(1.0, 0.72, 0.3), 12.0)
	if me.position.distance_to(stall.position) > 6.0:
		_marker(me, stall.position + Vector3(0, 2.8, 0), "YOUR CART", Rules.COLORS[game.my_slot].lightened(0.3), 5.0)
	if game.tornado.on:
		_marker(me, game.tornado.at + Vector3(0, 6.0, 0), "TORNADO", Color(1.0, 0.4, 0.25), 3.0)
	if game.truck.on and not me.driving:
		var driver: int = game.truck.driver
		_marker(me, game.truck.at + Vector3(0, 3.6, 0), "FOOD TRUCK" if driver == game.DELIVERY else ("FRESH FOOD x%d" % game.truck.crates if driver < 0 else "%s HAS THE TRUCK" % game.title(driver)), Color(0.5, 0.95, 0.6), 4.0)
	for p: Dictionary in game.pickups:
		if p.kind == "crate" and p.arg >= 2 and me.carry == 0 and me.position.distance_to(p.at) < (60.0 if p.arg == Rules.T_FRESH else 28.0):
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
		_on.draw_colored_polygon(PackedVector2Array([p + Vector2(s * 44, -8), p + Vector2(s * 60, 0), p + Vector2(s * 44, 8)]), color)
	else:
		_on.draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 6), p + Vector2(7, 6), p + Vector2(0, 16)]), color)
	words(p, text, 17, color, HORIZONTAL_ALIGNMENT_CENTER)
	words(p + Vector2(0, -18), "%dm" % int(d), 14, Color(color, 0.85), HORIZONTAL_ALIGNMENT_CENTER)


func _feed() -> void:
	var y := 34.0
	for m in _messages:
		words(Vector2(size.x - 24, y), m.text, _fit(m.text, 20, size.x / 2 - 170), Color(m.color, clampf(6.5 - m.t, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_RIGHT)
		y += 27


func _help(me: Player) -> void:
	var info := Rules.CHARS[me.who]
	var r := Rect2(size / 2 - Vector2(400, 290), Vector2(800, 580))
	_on.draw_rect(r, Color(0.08, 0.06, 0.05, 0.93))
	_on.draw_rect(r, GOLD, false, 3)
	var y := r.position.y + 44
	words(Vector2(size.x / 2, y), "%s: %s" % [info.name, info.food.to_upper()], 34, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	y += 14
	var lines: Array = [["Cook", info.how], ["Order", "Match the toppings over their head, then serve with E"], ["Power", info.power], ["Ultimate (V)", Rules.GUIDE[me.who].ult], ["Passive", info.passive], ["", ""],
		["WASD Shift Space", "Move, sprint, jump"], ["Left click", "Use the cart when aiming at it, otherwise hit or shoot"], ["E", "Serve, pick up, load. Hold it to dig in bins"], ["E or F (hold)", "Ruin a rival's food, in person. F takes longer but costs them double"],
		["E at the truck", "Hold to throw the driver out. It has the only fresh food"], ["G", "Push the cart, and park it again"], ["R (hold)", "Look at your food: throw the batch away and start fresh"], ["Tab", "Map: who is hungry, and what they pay"], ["1 2 3 4, wheel", "Your tool, and three pockets for crates and weapons"], ["Q", "Drop what is in your hand"], ["M / Esc / H", "Music / menu / this page"]]
	for l: Array in lines:
		y += 30 if l[0] else 10
		words(Vector2(r.position.x + 200, y), l[0], 19, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		words(Vector2(r.position.x + 216, y), l[1], _fit(l[1], 19, r.size.x - 236))


func _victory() -> void:
	var s: Stall = game.stalls[game.winner]
	var mine: bool = game.winner == game.my_slot
	_on.draw_rect(Rect2(0, size.y / 2 - 120, size.x, 220), Color(0.08, 0.05, 0.03, 0.85))
	words(Vector2(size.x / 2, size.y / 2 - 20), "YOU WIN!" if mine else "%s WINS" % game.title(game.winner), 88 + int(8 * sin(win_shown * 5.0)), Rules.COLORS[game.winner].lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER)
	words(Vector2(size.x / 2, size.y / 2 + 30), "$%d and a clean conscience, probably" % s.money, 28, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	words(Vector2(size.x / 2, size.y / 2 + 72), "R  play again        L  back to the lobby, to switch characters" if multiplayer.is_server() else "Waiting for the host to start again", 24, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
