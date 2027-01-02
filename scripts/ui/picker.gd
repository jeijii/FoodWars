class_name Picker
extends Control
## The three cards to choose an augment from. The match goes on behind it, and you can keep walking.

const CARD := Vector2(256, 300)

var game: Node
var _menu: Menu
var _cards: Array[Button] = []
var _swaps: Array[Button] = []
var _title: Label
var _drawn := []  # what the cards show
var _taken := []  # what we just chose from: the host is still thinking about it


func dress(menu: Menu) -> void:
	_menu = menu
	theme = menu.theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # a click next to the cards goes back to the game
	visible = false
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(column)
	_title = menu._label(column, "", 38)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	for i in Rules.OFFERS:
		var pair := VBoxContainer.new()
		pair.add_theme_constant_override("separation", 8)
		row.add_child(pair)
		var card := menu._button(pair, "", take.bind(i))
		card.custom_minimum_size = CARD
		card.focus_mode = Control.FOCUS_NONE
		card.name = "Card%d" % i
		_cards.append(card)
		var swap := menu._button(pair, Text.of("hud.reroll"), swap_one.bind(i))
		swap.focus_mode = Control.FOCUS_NONE
		_swaps.append(swap)


func toggle() -> void:
	if visible:
		close()
		game.grab_mouse(true)
	elif not _offer().is_empty() and not game.menu.visible:
		visible = true
		_drawn = []
		_show()
		game.grab_mouse(false)


func close() -> void:
	visible = false


func take(place: int) -> void:
	if place < _offer().size() and _taken.is_empty():
		_taken = _offer().duplicate()
		game.send("augment", place)


func swap_one(place: int) -> void:
	game.send("reroll", place)


func _offer() -> Array[int]:
	return game.players[game.my_slot].offer


func _process(_delta: float) -> void:
	if not game.playing or game.my_slot < 0:
		return
	if not _taken.is_empty() and _taken != _offer():
		_taken = []
		if visible:
			close()
			game.grab_mouse(true)
	if visible:
		if _offer().is_empty():
			close()
			game.grab_mouse(not game.menu.visible)
		else:
			_show()


func _show() -> void:
	var me: Player = game.players[game.my_slot]
	var now := [me.offer.duplicate(), me.rerolled]
	if now == _drawn:
		return
	_drawn = now
	var tier: int = Augments.ALL[me.offer[0]].tier
	_title.text = Text.of("augments." + Augments.TIERS[tier])
	_title.add_theme_color_override("font_color", Augments.COLORS[tier])
	for i in _cards.size():
		_cards[i].get_parent().visible = i < me.offer.size()
		if i < me.offer.size():
			_fill(_cards[i], i, me.offer[i], Augments.COLORS[tier])
			_swaps[i].disabled = me.rerolled & (1 << i) != 0


func _fill(card: Button, place: int, augment: int, color: Color) -> void:
	for child in card.get_children():
		child.free()
	for state: Array in [["normal", 0.0, 3], ["hover", 0.1, 5], ["pressed", 0.16, 5]]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.09, 0.065, 0.05, 0.96).lerp(color, state[1])
		s.border_color = color
		s.set_border_width_all(state[2])
		card.add_theme_stylebox_override(state[0], s)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)
	var picture := TextureRect.new()
	picture.texture = Art.tex("icon_" + Augments.picture(augment))
	picture.custom_minimum_size = Vector2(104, 104)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(picture)
	var what := Augments.ALL[augment]
	for line: Array in [[Augments.title(augment), 25, color], [Augments.about(augment), 18, Hud.CREAM]]:
		var l := _menu._label(v, line[0], line[1], line[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var foot := _menu._label(card, "", 16, Color(0.75, 0.7, 0.62))
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 12)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if what.has("key"):  # which button it ends up on
		var mine: Array[int] = game.players[game.my_slot].augs.duplicate()
		mine.append(augment)
		foot.text = Settings.label(Augments.KEYS[Augments.on_keys(mine).find(augment)])
	elif what.has("who"):
		foot.text = Text.who(what.who, "name")
	var number := _menu._label(card, Settings.label("slot_%d" % (place + 1)), 18, color)
	number.position = Vector2(12, 6)
