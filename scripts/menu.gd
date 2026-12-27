class_name Menu
extends Control
## Title screen, the lobby where everyone picks a character, and the pause menu.

static var message := ""

var game: Node
var character := 0
var _stage: Node3D
var _camera: Camera3D
var _person: Person
var _main: Control
var _pause: Control
var _address: LineEdit
var _status: Label
var _title: Label
var _about: Label
var _games: VBoxContainer
var _invite: Button
var _copy: Button
var _room: Control
var _seat_rows: Array[Dictionary] = []
var _cards: Array[Button] = []
var _card_notes: Array[Label] = []
var _sheet: VBoxContainer
var _bots_button: Button
var _level_button: Button
var _go: Button
var _hint: Label
var _code_row: Control
var _shown := -1
var _dropping_in := -1  # who we picked for a match that is already running


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	_raise_stage()
	_build()
	_build_room()
	game.lobby.changed.connect(_show_room)
	pick(randi() % 4)
	var lobby: int = game.online.first_lobby()
	if lobby != 0:
		say("Joining your friend...")
		game.online.join_lobby.call_deferred(lobby)


func _raise_stage() -> void:
	_stage = Node3D.new()
	game.add_child(_stage)
	_stage.position = Vector3(-8, 0, -4)
	_stage.rotation.y = -0.5
	_camera = Camera3D.new()
	_stage.add_child(_camera)
	_camera.fov = 52
	_camera.current = true


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = Hud.font()
	t.default_font_size = 24
	for state: Array in [["normal", Color(0.13, 0.09, 0.07, 0.88), Color(0.5, 0.36, 0.2)], ["hover", Color(0.55, 0.2, 0.12, 0.95), Color(1.0, 0.8, 0.3)], ["pressed", Color(0.75, 0.3, 0.14), Color(1.0, 0.9, 0.5)], ["focus", Color(0, 0, 0, 0), Color(1.0, 0.8, 0.3)], ["disabled", Color(0.1, 0.1, 0.1, 0.6), Color(0.3, 0.3, 0.3)]]:
		var s := StyleBoxFlat.new()
		s.bg_color = state[1]
		s.border_color = state[2]
		s.set_border_width_all(2)
		s.border_width_bottom = 5
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 7
		s.content_margin_bottom = 8
		t.set_stylebox(state[0], "Button", s)
		if state[0] in ["normal", "focus"]:
			t.set_stylebox(state[0], "LineEdit", s)
	t.set_color("font_color", "Button", Hud.CREAM)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_color", "LineEdit", Hud.CREAM)
	t.set_color("font_outline_color", "Label", Color(0.06, 0.04, 0.03))
	t.set_constant("outline_size", "Label", 8)
	return t


func _label(parent: Control, text: String, px: int, color := Hud.CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, what: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		game.sfx.play_flat("place", -8.0)
		what.call())
	parent.add_child(b)
	return b


func _build() -> void:
	_main = MarginContainer.new()
	_main.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	for side: String in ["left", "top", "bottom"]:
		_main.add_theme_constant_override("margin_" + side, 44)
	add_child(_main)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 440
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 9)
	_main.add_child(col)
	var logo := _label(col, "FOOD WARS", 104, Hud.GOLD)
	logo.add_theme_color_override("font_shadow_color", Color(0.6, 0.12, 0.06))
	logo.add_theme_constant_override("shadow_offset_x", 5)
	logo.add_theme_constant_override("shadow_offset_y", 6)
	logo.add_theme_constant_override("outline_size", 16)
	_label(col, "Sell questionable food. Ruin everyone else's.", 22)
	_button(col, "PLAY SOLO WITH BOTS", func() -> void: game.open_solo()).add_theme_font_size_override("font_size", 32)
	_button(col, "HOST ON STEAM", func() -> void: game.host_steam())
	var joining := HBoxContainer.new()
	col.add_child(joining)
	_address = LineEdit.new()
	_address.placeholder_text = "Join code"
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_address.custom_minimum_size.x = 270
	_address.max_length = 5
	_address.text_submitted.connect(func(_t: String) -> void: _join())
	joining.add_child(_address)
	_button(joining, "JOIN", _join)
	_button(col, "FIND OPEN GAMES", func() -> void:
		say("Looking...")
		game.online.browse())
	_games = VBoxContainer.new()
	col.add_child(_games)
	_button(col, "QUIT", func() -> void: get_tree().quit())
	_status = _label(col, message, 20, Color(1.0, 0.6, 0.4))
	game.online.failed.connect(say)
	game.online.found.connect(_list_games)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message = ""

	var info := VBoxContainer.new()
	info.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	info.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	info.grow_vertical = Control.GROW_DIRECTION_BEGIN
	info.offset_right = -44
	info.offset_bottom = -34
	add_child(info)
	info.name = "Info"
	_title = _label(info, "", 46, Hud.GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_about = _label(info, "", 21)
	_about.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_pause = CenterContainer.new()
	_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.visible = false
	add_child(_pause)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 380
	box.add_theme_constant_override("separation", 10)
	_pause.add_child(box)
	_label(box, "PAUSED (sort of)", 48, Hud.GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(box, "", 26).name = "Address"
	_invite = _button(box, "INVITE STEAM FRIENDS", func() -> void: game.online.invite_friends())
	_copy = _button(box, "COPY JOIN CODE", func() -> void: DisplayServer.clipboard_set(game.online.code))
	_button(box, "BACK TO WORK", pause)
	_button(box, "LEAVE GAME", func() -> void: game.leave())
	_button(box, "QUIT", func() -> void: get_tree().quit())


# --- Lobby ---------------------------------------------------------------

func _panel(parent: Control, color := Color(0.08, 0.055, 0.045, 0.86), edge := Color(0.5, 0.36, 0.2)) -> VBoxContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = edge
	s.set_border_width_all(2)
	s.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", s)
	p.set_meta("box", s)
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	p.add_child(v)
	return v


## The painted face, cut out of the texture that goes round the head.
func _face(who: int, px: float) -> TextureRect:
	var cut := AtlasTexture.new()
	cut.atlas = Art.tex("head_" + Person.CHARS[who].head)
	cut.region = Rect2(152, 64, 208, 312)
	var r := TextureRect.new()
	r.texture = cut
	r.custom_minimum_size = Vector2(px * 0.8, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _build_room() -> void:
	_room = MarginContainer.new()
	_room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		_room.add_theme_constant_override("margin_" + side, 28)
	_room.visible = false
	add_child(_room)
	var columns := HBoxContainer.new()
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.add_theme_constant_override("separation", 20)
	_room.add_child(columns)

	# Who is here, and the match settings.
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 292
	left.add_theme_constant_override("separation", 7)
	columns.add_child(left)
	_label(left, "THE LINE-UP", 42, Hud.GOLD)
	for i in Rules.MAX_PLAYERS:
		var v := _panel(left)
		v.add_theme_constant_override("separation", 0)
		var top := HBoxContainer.new()
		v.add_child(top)
		var who := _label(top, "", 24, Rules.COLORS[i].lightened(0.35))
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.clip_text = true
		_seat_rows.append({"name": who, "state": _label(top, "", 18), "as": _label(v, "", 18, Color(0.8, 0.75, 0.66)), "box": v.get_parent().get_meta("box")})
	_code_row = VBoxContainer.new()
	left.add_child(_code_row)
	_label(_code_row, "", 30, Hud.GOLD).name = "Code"
	var share := HBoxContainer.new()
	_code_row.add_child(share)
	_button(share, "COPY", func() -> void: DisplayServer.clipboard_set(game.online.code))
	_button(share, "INVITE", func() -> void: game.online.invite_friends())
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(gap)
	_bots_button = _button(left, "", func() -> void: game.lobby.set_rules((game.lobby.bot_count + 1) % 4, game.lobby.level))
	_level_button = _button(left, "", func() -> void: game.lobby.set_rules(game.lobby.bot_count, (game.lobby.level + 1) % 3))
	_button(left, "LEAVE", func() -> void: game.leave())

	# The stage shows through the middle, with the four cards under it.
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_END
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.add_child(middle)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 8)
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(cards)
	for i in 4:
		var b := _button(cards, "", _choose.bind(i))
		b.name = "Card%d" % i
		b.toggle_mode = true
		b.custom_minimum_size.y = 176
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		b.add_child(v)
		var face := _face(i, 88)
		face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(face)
		_label(v, Rules.CHARS[i].name, 26, Hud.GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var note := _label(v, "", 16)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_card_notes.append(note)
		_cards.append(b)

	# Everything about the one that is picked.
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 372
	right.add_theme_constant_override("separation", 8)
	columns.add_child(right)
	_sheet = _panel(right)
	_sheet.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hint = _label(right, "", 18, Color(0.95, 0.8, 0.6))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_go = _button(right, "", _press_go)
	_go.name = "Go"
	_go.add_theme_font_size_override("font_size", 34)


func _choose(who: int) -> void:
	var lobby: Lobby = game.lobby
	if lobby.running and lobby.holder(who) < 0:
		_dropping_in = who
	pick(who)  # look at anybody, even if they are taken
	lobby.pick(who)
	_show_room()


func _press_go() -> void:
	var lobby: Lobby = game.lobby
	if lobby.running:
		game._hello.rpc_id(1, _dropping_in, game.online.my_name())
	elif lobby.hosting():
		lobby.launch()
	else:
		lobby.set_ready(not lobby.seats[lobby.my_seat()][3])


func _show_room() -> void:
	var lobby: Lobby = game.lobby
	if not lobby.open:
		return
	if not _room.visible:
		_main.visible = false
		get_node("Info").visible = false
		_room.visible = true
		_shown = -1
		_dropping_in = -1
	var me := lobby.my_seat()
	if lobby.running and (_dropping_in < 0 or lobby.holder(_dropping_in) >= 0):
		for who in 4:
			if lobby.holder(who) < 0:
				_dropping_in = who
	var mine: int = _dropping_in if lobby.running else (lobby.seats[me][1] if me >= 0 else character)
	if _shown != mine:  # our own pick changed, or was corrected by the host
		_shown = mine
		pick(mine)
	var bots_left := lobby.bot_count
	if lobby.solo():
		bots_left = maxi(bots_left, 1)
	for i in lobby.seats.size():
		var s: Array = lobby.seats[i]
		var row: Dictionary = _seat_rows[i]
		var taken: bool = s[0] != 0
		row.name.text = (s[2] if s[2] else "PLAYER %d" % (i + 1)).to_upper() if taken else ("BOT" if bots_left > 0 else "EMPTY SEAT")
		if i == me and not s[2]:
			row.name.text = "YOU"
		if taken:
			row["as"].text = "%s, %s" % [Rules.CHARS[s[1]].name, Rules.GUIDE[s[1]].trade.to_lower()]
			row.state.text = "HOST" if s[0] == 1 and not lobby.solo() else ("PLAYING" if lobby.running else ("READY" if s[3] else "CHOOSING"))
		else:
			row["as"].text = "whoever is left over" if bots_left > 0 and not lobby.running else ("up for grabs" if lobby.running else "waiting for a friend")
			row.state.text = ""
			bots_left -= 1
		row.state.add_theme_color_override("font_color", Color(0.55, 1.0, 0.45) if taken and s[3] else Color(1.0, 0.75, 0.35))
		(row.box as StyleBoxFlat).border_color = Rules.COLORS[i] if taken else Color(0.3, 0.24, 0.18)
	for who in 4:
		var by := lobby.holder(who)
		var other := by >= 0 and by != me
		_cards[who].set_pressed_no_signal(who == mine)
		_cards[who].modulate = Color(0.55, 0.5, 0.5) if other else Color.WHITE
		_card_notes[who].text = "taken by %s" % (lobby.seats[by][2] if lobby.seats[by][2] else "player %d" % (by + 1)) if other else ("YOUR PICK" if who == mine else Rules.GUIDE[who].trade.to_lower())
	_code_row.visible = game.online.lobby != 0
	(_code_row.get_node("Code") as Label).text = "CODE  " + game.online.code
	var host := lobby.hosting()
	_bots_button.text = "BOTS: %d" % (maxi(lobby.bot_count, 1) if lobby.solo() else lobby.bot_count)
	_level_button.text = "BOT SKILL: " + Rules.BOT_LEVELS[lobby.level].name
	_bots_button.disabled = not host
	_level_button.disabled = not host
	_bots_button.visible = not lobby.running
	_level_button.visible = not lobby.running
	if lobby.running:
		_go.text = "JOIN THE MATCH"
		_hint.text = "The match has started. Pick somebody nobody else is playing."
	elif host:
		_go.text = "START THE MATCH" if lobby.everyone_ready() else "START ANYWAY"
		_hint.text = "" if lobby.everyone_ready() else "Not everyone is ready yet."
	else:
		_go.text = "NOT READY AFTER ALL" if me >= 0 and lobby.seats[me][3] else "READY"
		_hint.text = "Waiting for the host to start." if me >= 0 and lobby.seats[me][3] else "Pick a character, then press ready."


func _fill_sheet(who: int) -> void:
	for child in _sheet.get_children():
		child.free()
	var c: Dictionary = Rules.CHARS[who]
	var guide: Dictionary = Rules.GUIDE[who]
	_label(_sheet, c.name, 46, Hud.GOLD)
	_label(_sheet, "%s        $%d a plate" % [guide.trade, c.price], 22)
	var recharge: String = "" if c.cooldown <= 0.0 else "   (every %s s)" % str(c.cooldown).trim_suffix(".0")
	for part: Array in [["COOKING", guide.cook], ["RIGHT CLICK: %s%s" % [c.ability, recharge], guide.power], ["ULTIMATE (V): %s" % c.ult, guide.ult], ["ALWAYS", guide.passive],
			["TOPPINGS", "%s and %s" % [c.tops[0].capitalize(), c.tops[1]]]]:
		var head := _label(_sheet, part[0], 19, Color(1.0, 0.62, 0.35))
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var body := _label(_sheet, part[1], 18)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(_sheet, "+  " + guide.good, 19, Color(0.6, 1.0, 0.45))
	_label(_sheet, "-  " + guide.bad, 19, Color(1.0, 0.5, 0.4))


func _join() -> void:
	say("Looking for the game...")
	game.online.join_code(_address.text)


func _list_games(games: Array) -> void:
	for child in _games.get_children():
		child.queue_free()
	say("" if games else "No open games right now. Host one!")
	for g: Dictionary in games.slice(0, 4):
		_button(_games, "%s   %d/%d players" % [g.code, g.players, Rules.MAX_PLAYERS], func() -> void:
			say("Joining...")
			game.online.join_lobby(g.lobby))


func say(text: String) -> void:
	_status.text = text


func pick(who: int) -> void:
	character = who
	_fill_sheet(who)
	for child in _stage.get_children():
		if child != _camera:
			child.free()
	Geo.put(_stage, Props.cart(who, Rules.COLORS[who])).rotation.y = -0.35
	var holder := Node3D.new()
	holder.position = Vector3(-1.75, 0, -0.75)
	holder.rotation.y = 0.1
	_stage.add_child(holder)
	_person = Person.new()
	holder.add_child(_person)
	_person.build(Person.CHARS[who])
	Geo.put(_person.hand, Props.hand_tool(who)).rotation.x = -PI / 2
	for i in 2:
		Geo.put(_stage, Props.mesh("dish:%d" % who), Vector3(-0.3 + 0.4 * i, 1.15, -0.4))
	var info := Rules.CHARS[who]
	_title.text = "%s, %s" % [info.name, Rules.GUIDE[who].trade]
	_about.text = "%s\n%s\n%s" % [info.how, info.power, info.passive]


func _process(delta: float) -> void:
	if _stage == null or not _stage.visible:
		return
	var t := Time.get_ticks_msec() * 0.0003
	if _room.visible:  # further back and higher, to clear the cards
		_camera.position = Vector3(-1.0 + sin(t) * 0.2, 2.1, -7.8)
		_camera.rotation = Vector3(-0.2, PI + 0.03 * sin(t), 0)
	else:
		_camera.position = Vector3(0.95 + sin(t) * 0.25, 1.65 + sin(t * 1.7) * 0.05, -5.6)
		_camera.rotation = Vector3(-0.03, PI + 0.03 * sin(t), 0)
	_person.animate(delta)


func close() -> void:
	_stage.free()
	_stage = null
	_room.visible = false
	_main.visible = false
	get_node("Info").visible = false
	visible = false


## Back from a match to the lobby.
func reopen() -> void:
	_raise_stage()
	_pause.visible = false
	visible = true
	pick(character)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func pause() -> void:
	visible = not visible
	_pause.visible = visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	var line: Label = _pause.find_child("Address", true, false)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var on_steam: bool = game.online.lobby != 0
	line.text = "Join code:  " + game.online.code if on_steam else ""
	_invite.visible = on_steam
	_copy.visible = on_steam
