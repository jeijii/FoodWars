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
var plane: Array = [Vector3.ZERO, 0.0]  # where it is coming down, and in how many seconds
var _steamed := 0.0  # 0..1
var win_shown := 0.0
var _messages: Array[Dictionary] = []
var _started := false
var _marked: Array[Rect2] = []  # where markers have been drawn this frame
var _dug := false  # has found something in the rubbish before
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
	_dug = false
	message(Text.of("notes.start_1", {"money": Rules.cash(Rules.WIN_MONEY)}), -1)
	message(Text.of("notes.start_2"), -1)
	message(Text.of("notes.start_3"), -1)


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
	plane[1] -= delta
	_steamed = move_toward(_steamed, 1.0 if game.playing and game.steamed(game.players[game.my_slot]) else 0.0, delta * 2.5)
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
	_steam()
	if me.state != Player.DEAD:
		_gauges(me, stall)
		_crosshair(me)


## Lee's steam: everything is white except for a thin gap.
func _steam() -> void:
	if _steamed < 0.02:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var gap := lerpf(size.y * 0.6, size.y * 0.04, smoothstep(0.0, 1.0, _steamed))
	var mid := size.y / 2 + sin(now * 0.9) * size.y * 0.012
	var solid := Color(0.86, 0.87, 0.85, minf(_steamed * 1.6, 0.985))
	var none := Color(solid, 0.0)
	var soft := size.y * 0.05
	for way: float in [-1.0, 1.0]:
		var inner := mid + way * gap
		var outer := inner + way * soft
		var edge := 0.0 if way < 0.0 else size.y
		_on.draw_rect(Rect2(0, minf(outer, edge), size.x, maxf(absf(edge - outer), 0.0)), solid)
		_on.draw_polygon(PackedVector2Array([Vector2(0, inner), Vector2(size.x, inner), Vector2(size.x, outer), Vector2(0, outer)]), PackedColorArray([none, none, solid, solid]))
		for i in 9:  # curling along the edge
			var px := size.y * (0.16 + 0.05 * sin(i * 2.1))
			var x := fposmod(i / 9.0 * size.x * 1.2 + now * (26.0 + 9.0 * (i % 3)) * way, size.x + px * 2) - px
			_on.draw_texture_rect(Art.tex("puff"), Rect2(x - px / 2, outer + way * px * 0.18 - px / 2, px, px), false, Color(0.97, 0.98, 0.96, 0.5 * _steamed))
	words(Vector2(size.x / 2, size.y * 0.24), Text.of("hud.in_steam"), 26, Color(0.35, 0.36, 0.36, _steamed), HORIZONTAL_ALIGNMENT_CENTER)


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
		words(b, Text.of("hud.hold_it"), 26, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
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
		var level: int = game.players[i].level()
		_on.draw_rect(Rect2(18, y, 268, h), INK)
		_on.draw_rect(Rect2(18, y, 268 * clampf(float(s.money) / Rules.WIN_MONEY, 0.0, 1.0), h), Rules.COLORS[i].darkened(0.15))
		_on.draw_rect(Rect2(18, y, 5, h), Rules.COLORS[i])
		words(Vector2(32, y + h - 7), Text.of("hud.you", {"name": game.title(i)}) if mine else game.title(i), 22 if mine else 17)
		words(Vector2(278, y + h - 7), Rules.cash(s.money, true), 24 if mine else 18, GOLD if mine else CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		_on.draw_circle(Vector2(302, y + h / 2), h * 0.42, INK)
		words(Vector2(302, y + h / 2 + 6), str(level), 16, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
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
	words(c + Vector2(120, 38), Text.of("hud.time_left", {"minutes": left / 60, "seconds": "%02d" % (left % 60)}), 19, CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
	var change := ceili(Rules.until_change(game.clock))
	var soon := open and change <= 15
	words(c + Vector2(-58, 65), Text.of("hud.open" if open else "hud.closed", {"seconds": change}), 18, Color(1.0, 0.45, 0.3) if soon else (Color(0.5, 1.0, 0.4) if open else Color(0.65, 0.78, 1.0)))
	# Where the cart stands, and what people there are willing to pay.
	var here := Town.district(game.stalls[game.my_slot].position)
	var rate: float = game.going_rate(here)
	words(c + Vector2(0, 95), Text.of("hud.pays", {"place": Town.place_name(here), "percent": roundi(rate * 100)}) + ("   " + Text.of("hud.payday", {"seconds": ceili(game.double_left)}) if game.double_left > 0.0 else ""), 20, _rate_color(rate), HORIZONTAL_ALIGNMENT_CENTER)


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
			words(mid + Vector2(0, 8), Text.who(me.who, "tool"), 17, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		elif item[0] == Player.CRATE:
			_on.draw_texture_rect(Art.tex("crate"), Rect2(mid - Vector2(17, 17), Vector2(34, 34)), false, Rules.TIER_COLORS[item[1]].lightened(0.35))
			words(Vector2(mid.x, r.end.y - 4), Rules.tier_name(item[1]).to_lower(), 13, Rules.TIER_COLORS[item[1]].lightened(0.35), HORIZONTAL_ALIGNMENT_CENTER)
		elif item[0] == Player.WEAPON:
			icon(["", "pistol", "rocket", "mine"][item[1]], mid, 42)
		if item[0] != Player.EMPTY:
			words(r.end - Vector2(5, 20 if item[0] == Player.CRATE else 5), "%d" % item[2], 17, CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		words(r.position + Vector2(5, 17), str(i + 1), 16, GOLD if i == me.held else Color(0.7, 0.66, 0.6))
	if me.bag[me.held][0] != Player.EMPTY:
		_key(Vector2(from.x + (box.x + 6) * Player.BAG + 62, size.y - 32), "Q", Text.of("hud.drop"))


static func _rate_color(rate: float) -> Color:
	return Color(1.0, 0.4, 0.3).lerp(GOLD, clampf((rate - 0.5) / 0.4, 0.0, 1.0)).lerp(Color(0.5, 1.0, 0.4), clampf((rate - 0.9) / 0.4, 0.0, 1.0))


## The street from above: who is hungry, where rubbish gets put, and where everybody has parked. What is in the bins it does not say.
func _map(me: Player) -> void:
	var k := minf((size.x - 80) / (Town.HALF_X * 2), (size.y - 190) / (Town.HALF_Z * 2))
	var side := Vector2(Town.HALF_X, Town.HALF_Z) * 2 * k
	var r := Rect2(Vector2((size.x - side.x) / 2, maxf((size.y - side.y) / 2, 112)), side)
	var on := func(at: Vector3) -> Vector2: return r.get_center() + Vector2(at.x, at.z) * k
	_on.draw_rect(r.grow(10), Color(0.08, 0.06, 0.05, 0.94))
	_on.draw_rect(r, Color(0.52, 0.5, 0.46))
	var road := Color(0.27, 0.27, 0.28)
	_on.draw_rect(Rect2(on.call(Vector3(-Town.HALF_X, 0, -Town.KERB)), Vector2(side.x, Town.KERB * 2 * k)), road)
	for e: float in [-Town.HALF_X, 49.0]:
		_on.draw_rect(Rect2(on.call(Vector3(e, 0, -Town.HALF_Z)), Vector2(7 * k, side.y)), road)
	_on.draw_line(on.call(Vector3(-46, 0, 0)), on.call(Vector3(46, 0, 0)), Color(0.8, 0.62, 0.2), 2)
	for x: float in [-45.2, 0.0, 45.2]:
		for i in 9:
			_on.draw_rect(Rect2(on.call(Vector3(x - 1.4, 0, -5.8 + 1.35 * i)), Vector2(2.8, 0.6) * k), Color(0.75, 0.74, 0.7))
	for i in Town.HOTSPOTS.size():
		var at: Vector3 = Town.HOTSPOTS[i].at
		_on.draw_rect(Rect2(on.call(Vector3(at.x - 14.9, 0, Town.KERB if at.z > 0 else -Town.FRONT)), Vector2(29.8, Town.FRONT - Town.KERB) * k), Color(_rate_color(game.going_rate(i)), 0.4))
	for f: Rect2 in game.town.footprints:
		_on.draw_rect(Rect2(r.get_center() + f.position * k, f.size * k).intersection(r), Color(0.17, 0.14, 0.12))
	for way in Town.SUBWAYS.size():
		var at: Vector2 = on.call(Town.SUBWAYS[way] + Town.SUBWAY_DOWN[way] * Town.STAIRS / 2)
		_on.draw_rect(Rect2(at - Vector2(2.0, 0.9) * k, Vector2(4.0, 1.8) * k), Color(0.16, 0.42, 0.28))
	for i in Town.HOTSPOTS.size():
		var spot: Vector3 = Town.HOTSPOTS[i].at
		var at: Vector2 = on.call(Vector3(spot.x, 0, 18.5 * signf(spot.z)))
		var rate: float = game.going_rate(i)
		words(at, Town.place_name(i), 20, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		words(at + Vector2(0, 25), Text.of("hud.map_rush" if i in game.hotspot_ids else "hud.map_rate", {"percent": roundi(rate * 100)}), 23, _rate_color(rate), HORIZONTAL_ALIGNMENT_CENTER)
	for bin: Dictionary in Town.BINS:
		var at: Vector2 = on.call(bin.at)
		_on.draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Color(0.05, 0.05, 0.05))
		_on.draw_rect(Rect2(at - Vector2(3.5, 3.5), Vector2(7, 7)), Color(1.0, 0.85, 0.2))
	if game.truck.on:
		var at: Vector2 = on.call(game.truck.at)
		_on.draw_rect(Rect2(at - Vector2(9, 9), Vector2(18, 18)), Color.BLACK)
		_on.draw_rect(Rect2(at - Vector2(7, 7), Vector2(14, 14)), Color.WHITE)
	if game.tornado.on:
		_on.draw_circle(on.call(game.tornado.at), 11, Color(0.75, 0.7, 0.62))
		words(on.call(game.tornado.at) + Vector2(0, -14), Text.of("hud.tornado"), 15, Color(1.0, 0.5, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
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
	words(Vector2(size.x / 2, r.end.y + 34), Text.of("hud.map_key"), 18, CREAM, HORIZONTAL_ALIGNMENT_CENTER)


func _status(me: Player, stall: Stall) -> void:
	var base := Vector2(20, size.y - 24)
	bar(Rect2(base.x, base.y - 18, 230, 18), me.hp / Rules.HP, Color(0.85, 0.22, 0.18) if me.hp < 35 else Color(0.35, 0.75, 0.3))
	words(base + Vector2(8, -2), "%d" % maxi(int(me.hp), 0), 17)
	var info := Rules.CHARS[me.who]
	_level(me, Vector2(base.x, base.y - 36))
	if Rules.abilities:
		_abilities(me, info, Vector2(base.x, base.y - 160))

	# Stock and power-ups on the right.
	var x := size.x - 24
	var y := size.y - 24
	_pot(Rect2(x - 92, y - 84, 92, 84), stall)
	y -= 124
	for t: int in [1, 2, 3]:
		if stall.supply[t] > 0:
			words(Vector2(x, y), Text.of("hud.stock_line", {"count": stall.supply[t], "food": Rules.tier_name(t)}), 20, Rules.TIER_COLORS[t].lightened(0.2), HORIZONTAL_ALIGNMENT_RIGHT)
			y -= 24
	var ix := x - 18
	for k in 3:
		for n in stall.ups[k]:
			icon(["fast", "storage", "price"][k], Vector2(ix, y - 12), 34)
			ix -= 36
	if ix < x - 18:
		y -= 44


## The level, how far it is to the next one, and a lock for each thing that comes with one.
func _level(me: Player, at: Vector2) -> void:
	var level := me.level()
	var last := level >= Rules.LEVELS.size()
	words(at + Vector2(0, -2), Text.of("hud.level", {"level": level}), 22, GOLD)
	words(at + Vector2(230, -2), Text.of("hud.level_top") if last else "%d / %d" % [int(me.xp), Rules.LEVELS[level]], 15, CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
	bar(Rect2(at.x, at.y + 5, 230, 7), Rules.level_progress(me.xp), GOLD)
	for need in range(2, Rules.LEVELS.size() + 1):
		var r := Rect2(at + Vector2(59 * (need - 2), -76), Vector2(53, 46))
		var open := level >= need
		_on.draw_rect(r, INK)
		_on.draw_rect(r, GOLD if open else Color(0.45, 0.4, 0.34), false, 2)
		var c := r.position + Vector2(26, 19)
		var color := GOLD if open else Color(0.62, 0.57, 0.5)
		_on.draw_arc(c + Vector2(7.0 if open else 0.0, -4), 6, PI, TAU, 10, color, 3)  # a padlock, open or shut
		_on.draw_rect(Rect2(c + Vector2(-9, -4), Vector2(18, 13)), color)
		words(r.position + Vector2(26, 42), Text.of("hud.soon") if open else Text.of("hud.level_short", {"level": need}), 13, color, HORIZONTAL_ALIGNMENT_CENTER)


func _abilities(me: Player, info: Dictionary, at: Vector2) -> void:
	# Three pictures: attack, movement or block, ultimate. They fill up from the bottom.
	var shaking := me.charge >= 0.0
	if me.has("attack"):
		_tile(at, me, "attack", Text.of("keys.right_click"), Rules.fizz(me.charge) if shaking else 1.0 - me.cooldown / info.cooldown, me.cooldown, shaking)
	if shaking:
		words(at + Vector2(35, -10), Text.of("hud.fly_distance", {"metres": roundi(Rules.fly_distance(me.charge))}), 24, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var flies := me.who == Rules.RAJ
	if me.has("move"):
		_tile(at + Vector2(80, 0), me, "move", "C", me.fuel / 100.0 if flies else (me.block / Rules.SPIN_SECONDS if me.block > 0.0 else 1.0 - me.move_cooldown / info.move_cooldown), 0.0 if flies else me.move_cooldown, me.block > 0.0 or flies and me.fuel > 12.0)
	var on := me.ult_time > 0.0
	if me.has("ult"):
		_tile(at + Vector2(160, 0), me, "ult", "V", me.ult_time / maxf(info.ult_seconds, 0.1) if on else me.ult / 100.0, 0.0, on)


## One ability. The dark part is what still has to come back, with the seconds left on top.
func _tile(at: Vector2, me: Player, part: String, key: String, amount: float, wait: float, busy: bool) -> void:
	var r := Rect2(at, Vector2(70, 70))
	var ready := amount >= 1.0 or busy
	icon("%s_%s" % [Rules.CHARS[me.who].id, part], r.get_center(), 70, Color.WHITE if ready else Color(0.62, 0.6, 0.58))
	if amount < 1.0:
		_on.draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(64, 64 * (1.0 - clampf(amount, 0.0, 1.0)))), Color(0.03, 0.02, 0.02, 0.5 if busy else 0.72))
	if wait > 0.0:
		words(r.get_center() + Vector2(0, 11), str(ceili(wait)), 32, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	elif part == "ult" and not ready:
		words(r.get_center() + Vector2(0, 9), "%d%%" % int(amount * 100), 22, Color(0.85, 0.78, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	elif part == "ult":
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.01)
		_on.draw_rect(r.grow(2.0 + 2.0 * beat), GOLD.lerp(Color(1.0, 0.4, 0.2), beat), false, 4)
	var wide := font().get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 10
	_on.draw_rect(Rect2(r.end - Vector2(wide, 19), Vector2(wide, 19)), GOLD if ready else Color(0.5, 0.46, 0.4))
	_on.draw_string(font(), r.end - Vector2(wide - 5, 4), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.1, 0.08, 0.06))


func _prompts(me: Player, stall: Stall) -> void:
	var c := Vector2(size.x / 2, size.y / 2)
	var y := size.y - 150
	if me.state == Player.DEAD:
		c.y = 190  # there is something to watch
		words(c, Text.of("hud.dead"), 58, Color(1.0, 0.35, 0.25), HORIZONTAL_ALIGNMENT_CENTER)
		words(c + Vector2(0, 38), Text.of("hud.dead_wait", {"seconds": ceili(me.state_time)}), 28, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		return
	if me.state == Player.TIED:
		words(c + Vector2(0, 90), Text.of("hud.tied"), 44, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		bar(Rect2(c.x - 120, c.y + 110, 240, 14), me.state_time / Rules.HOOK_TIED, GOLD)
		return
	if me.state == Player.SWEPT:
		words(c + Vector2(0, 90), Text.of("hud.swept"), 52, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		return
	if me.state == Player.STUN:
		words(c + Vector2(0, 90), Text.of("hud.stunned"), 44, Color(0.75, 0.9, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
		return
	if me.slow > 0.0:
		words(c + Vector2(0, 120), Text.of("hud.in_curry"), 30, Color(1.0, 0.65, 0.2), HORIZONTAL_ALIGNMENT_CENTER)
	if stall.ban > 0.0:
		words(Vector2(c.x, 210), Text.of("hud.banned", {"seconds": ceili(stall.ban)}), 30, Color(1.0, 0.4, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
	if me.driving:
		words(Vector2(c.x, y - 44), Text.of("hud.driving", {"crates": game.truck.crates, "seconds": ceili(game.truck.left)}), 24, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		_key(Vector2(c.x, y), Text.of("keys.drive"), Text.of("prompts.drive"))
		_key(Vector2(c.x, y + 44), "E", Text.of("prompts.get_out"))
		return
	if stall.carried:
		_key(Vector2(c.x, y), "G", Text.of("prompts.park"))
		return
	if game.replacing and game.prep_slot < 0 and me.relieving() == 0:
		_key(Vector2(c.x, y + 44), "R", game.replacing)
	if game.prep_slot >= 0 or me.relieving() > 0:
		return
	if not game.station.is_empty():
		_key(Vector2(c.x, y), Text.of("keys.left_click"), game.station.text, GOLD)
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
			goal = Text.of("prompts.bring_crate" if me.has_room() else "prompts.bring_all")
		elif stall.total() == 0 and stall.tray.is_empty():
			goal = Text.of("prompts.nothing_to_sell")
		for i in Town.BINS.size():
			if game.bins[i] == 0 and me.position.distance_to(Town.BINS[i].at) < 2.0:
				words(Vector2(c.x, y - 34), Text.of("prompts.nothing_in_it"), 20, Color(0.8, 0.75, 0.66), HORIZONTAL_ALIGNMENT_CENTER)
		if near and stall.usable():
			_key(Vector2(c.x, y), "G", Text.of("prompts.push"))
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
			words(p + Vector2(0, -14), Text.of("hud.let_go"), 17, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var t: float = stall.cook[i][0]
		if t >= 0.0:
			_gauge(p, t / info.burnt, info.from / info.burnt, info.to / info.burnt, 84)
			if t >= info.from:
				var flip: bool = info.flip and stall.cook[i][1] < 0.0
				var late: bool = t > info.to
				words(p + Vector2(0, -12), Text.of(("hud.ruined" if t >= info.burnt else "hud.burning") if late else ("hud.flip" if flip else "hud.ready")), 21, Color(1.0, 0.4, 0.25) if late else Color(0.6, 1.0, 0.4), HORIZONTAL_ALIGNMENT_CENTER)
	var customer: Npc = game.front_customer(game.my_slot)
	# A ring around what a click would do.
	if game.station.has("at") and game.prep_slot < 0 and not cam.is_position_behind(game.station.at):
		var p := cam.unproject_position(game.station.at)
		_on.draw_arc(p, 25, 0, TAU, 32, Color(0, 0, 0, 0.6), 6)
		_on.draw_arc(p, 25, 0, TAU, 32, GOLD, 3)
	var c := Vector2(size.x / 2, 156)
	if customer == null and stall.tray.is_empty():
		return
	_on.draw_rect(Rect2(c.x - 200, c.y - 46, 400, 92), INK)
	_on.draw_line(c + Vector2(0, -38), c + Vector2(0, 38), Color(1, 1, 1, 0.2), 2)
	words(c + Vector2(-100, -26), Text.of("hud.order"), 16, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	words(c + Vector2(100, -26), Text.of("hud.next_plate", {"count": stall.tray.size(), "max": Rules.TRAY_MAX}), 16, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	if customer:
		_tops(c + Vector2(-100, 8), info, customer.order, 54)
	else:
		words(c + Vector2(-100, 16), Text.of("hud.nobody_yet"), 18, Color(0.7, 0.66, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
	if stall.tray.is_empty():
		words(c + Vector2(100, 16), Text.of("hud.cook_something"), 18, Color(0.7, 0.66, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
		return
	var have := int(stall.tray[0][2])
	_tops(c + Vector2(100, 8), info, have, 54)
	if customer:
		var good: bool = have == customer.order
		words(c + Vector2(0, 20), "=" if good else "≠", 38, Color(0.5, 1.0, 0.4) if good else Color(1.0, 0.45, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
	if not game.can_top():
		return
	# The keys, with what is still to be done lit up.
	for k in 2:
		var todo: bool = customer != null and (have ^ customer.order) & (1 << k)
		_step(c + Vector2(-130 + 130 * k, 72), ["Q", "F"][k], Text.who(stall.who, "topping_%d" % (k + 1)), todo)
	_step(c + Vector2(130, 72), "E", Text.of("prompts.serve"), customer != null and have == customer.order)


func _step(at: Vector2, key: String, text: String, lit: bool) -> void:
	var w := font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var x := at.x - (w + 34) / 2
	_on.draw_rect(Rect2(x - 6, at.y - 18, w + 46, 28), INK)
	_on.draw_rect(Rect2(x - 2, at.y - 14, 22, 20), Color(0.5, 1.0, 0.4) if lit else Color(0.6, 0.55, 0.48))
	_on.draw_string(font(), Vector2(x + 4, at.y + 2), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.1, 0.08, 0.06))
	_on.draw_string(font(), Vector2(x + 28, at.y + 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.75, 1.0, 0.65) if lit else Color(0.75, 0.71, 0.63))


func _tops(at: Vector2, info: Dictionary, mask: int, wide := 42) -> void:
	var names: Array[String] = []
	for k in 2:
		if mask & (1 << k):
			names.append(info.tops[k])
	if names.is_empty():
		words(at + Vector2(0, 8), Text.of("hud.plain"), 22, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	for k in names.size():
		icon(names[k], at + Vector2((k - (names.size() - 1) / 2.0) * (wide + 4), 2), wide)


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
	var label: String = Text.of("hud.stock_empty" if stall.total() == 0 else ("hud.stock_low" if low else "hud.stock"))
	words(Vector2(r.end.x + 4, r.position.y - 14), label, 20, rim if low else GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	# Say it once in words as well.
	if stall.total() != _last_stock:
		if stall.total() == LOW and _last_stock > LOW:
			message(Text.of("notes.stock_low", {"count": LOW}), -1)
		elif stall.total() == 0 and _last_stock > 0:
			message(Text.of("notes.stock_empty"), -1)
		_last_stock = stall.total()


## Arrows to things worth walking to, pinned to the screen edge when they are out of view.
func _markers(me: Player, stall: Stall) -> void:
	_marked.clear()
	for k in 2:
		_marker(me, game.hotspots[k] + Vector3(0, 4.5, 0), Text.of("hud.place_marker", {"place": Town.place_name(game.hotspot_ids[k]), "percent": roundi(game.going_rate(game.hotspot_ids[k]) * 100)}), Color(1.0, 0.72, 0.3), 12.0)
	if me.position.distance_to(stall.position) > 6.0:
		_marker(me, stall.position + Vector3(0, 2.8, 0), Text.of("hud.your_cart"), Rules.COLORS[game.my_slot].lightened(0.3), 5.0)
	if game.tornado.on:
		_marker(me, game.tornado.at + Vector3(0, 6.0, 0), Text.of("hud.tornado"), Color(1.0, 0.4, 0.25), 3.0)
	if plane[1] > 0.0:
		_marker(me, plane[0] + Vector3(0, 3.0, 0), Text.of("hud.plane"), Color(1.0, 0.25, 0.15), 1.0)
	if game.truck.on and not me.driving:
		var driver: int = game.truck.driver
		_marker(me, game.truck.at + Vector3(0, 3.6, 0), Text.of("hud.truck") if driver == game.DELIVERY else (Text.of("hud.truck_fresh", {"count": game.truck.crates}) if driver < 0 else Text.of("hud.truck_taken", {"name": game.title(driver)})), Color(0.5, 0.95, 0.6), 4.0)
	for p: Dictionary in game.pickups:
		if p.kind == "crate" and p.arg >= 2 and me.carry == 0 and me.position.distance_to(p.at) < (60.0 if p.arg == Rules.T_FRESH else 28.0):
			_marker(me, p.at + Vector3(0, 1.0, 0), Rules.tier_name(p.arg), Rules.TIER_COLORS[p.arg].lightened(0.2), 2.5, false)
	# The first time, somebody has to tell you where. After that you look for the ones that are full.
	_dug = _dug or me.carry > 0 or stall.total() > 0
	if not _dug:
		var best := -1
		for i in Town.BINS.size():
			if game.bins[i] > 0 and (best < 0 or me.position.distance_to(Town.BINS[i].at) < me.position.distance_to(Town.BINS[best].at)):
				best = i
		if best >= 0:
			_marker(me, Town.BINS[best].at + Vector3(0, 2.0, 0), Text.of("hud.trash"), Color(0.65, 0.85, 0.6), 2.5)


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
	# Not on top of another one: move the words up until there is room.
	var wide := font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 8.0
	p.x = clampf(p.x, wide / 2 + 4, size.x - wide / 2 - 4)
	for tries in 6:
		var r := Rect2(p - Vector2(wide / 2, 32), Vector2(wide, 38))
		if not _marked.any(func(o: Rect2) -> bool: return o.intersects(r)):
			_marked.append(r)
			break
		p.y -= 40
	words(p, text, 17, color, HORIZONTAL_ALIGNMENT_CENTER)
	words(p + Vector2(0, -18), "%dm" % int(d), 14, Color(color, 0.85), HORIZONTAL_ALIGNMENT_CENTER)


func _feed() -> void:
	var y := 34.0
	for m in _messages:
		words(Vector2(size.x - 24, y), m.text, _fit(m.text, 20, size.x / 2 - 170), Color(m.color, clampf(6.5 - m.t, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_RIGHT)
		y += 27


func _help(me: Player) -> void:
	var wide := 940.0
	var lines := Text.section("help")
	var half := ceili(lines.size() / 2.0)
	var top := 268.0 if Rules.abilities else 160.0
	var tall := top + half * 29.0
	var r := Rect2(size / 2 - Vector2(wide, tall) / 2, Vector2(wide, tall))
	_on.draw_rect(r, Color(0.08, 0.06, 0.05, 0.95))
	_on.draw_rect(r, GOLD, false, 3)
	# Your character in pictures: cooking, and whatever abilities are in the game.
	var parts: Array[String] = ["cook"]
	if Rules.abilities:
		parts = ["attack", "move", "ult", "cook", "passive"]
	for i in parts.size():
		var part := parts[i]
		var skill := part in ["attack", "move", "ult"]
		var at := r.position + Vector2(24 + (i % 3) * 304, 24 + 96 * (i / 3))
		if i > 2:
			at.x = r.position.x + 24 + (i - 3) * 456
		var room := 220.0 if skill else (372.0 if Rules.abilities else 800.0)
		icon("all_cook" if part == "cook" else "%s_%s" % [Rules.CHARS[me.who].id, part], at + Vector2(35, 35), 70)
		var head: String = Text.who(me.who, part) if skill else Text.of("lobby." + part)
		words(at + Vector2(80, 19), head, 20, GOLD)
		if skill:
			words(at + Vector2(80 + font().get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 12, 19), [Text.of("keys.right_click"), "C", "V"][i], 16, Color(0.75, 0.7, 0.62))
		var body := Text.who(me.who, part + ("_how" if skill else ""), {"seconds": Menu.ability_seconds(me.who, part)})
		_on.draw_multiline_string(font(), at + Vector2(80, 41), body, HORIZONTAL_ALIGNMENT_LEFT, room, 17, 2, CREAM, TextServer.BREAK_WORD_BOUND | TextServer.BREAK_MANDATORY)
	_on.draw_line(r.position + Vector2(24, top - 46), r.position + Vector2(wide - 24, top - 46), Color(GOLD, 0.4), 2)
	# Everything else.
	for i in lines.size():
		var at := r.position + Vector2(24 + 456 * (i / half), top - 14 + 29 * (i % half))
		words(at + Vector2(118, 0), lines[i].get_slice("|", 0).strip_edges(), 18, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		var rest := lines[i].get_slice("|", 1).strip_edges()
		words(at + Vector2(132, 0), rest, _fit(rest, 18, 300))


func _victory() -> void:
	var s: Stall = game.stalls[game.winner]
	var mine: bool = game.winner == game.my_slot
	_on.draw_rect(Rect2(0, size.y / 2 - 120, size.x, 220), Color(0.08, 0.05, 0.03, 0.85))
	words(Vector2(size.x / 2, size.y / 2 - 20), Text.of("hud.win") if mine else Text.of("hud.lose", {"name": game.title(game.winner)}), 88 + int(8 * sin(win_shown * 5.0)), Rules.COLORS[game.winner].lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER)
	words(Vector2(size.x / 2, size.y / 2 + 30), Text.of("hud.win_money", {"money": Rules.cash(s.money)}), 28, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	words(Vector2(size.x / 2, size.y / 2 + 72), Text.of("hud.again_host" if multiplayer.is_server() else "hud.again_guest"), 24, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
