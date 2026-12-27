class_name Menu
extends Control
## Title screen with a live character preview, and the pause menu.

static var message := ""

var game: Node
var character := 0
var _bots := 3
var _level := 1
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
var _picks: Array[Button] = []
var _bots_button: Button
var _level_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	_stage = Node3D.new()
	game.add_child(_stage)
	_stage.position = Vector3(-8, 0, -4)
	_stage.rotation.y = -0.5
	_camera = Camera3D.new()
	_stage.add_child(_camera)
	_camera.fov = 52
	_camera.current = true
	_build()
	pick(randi() % 4)
	var lobby: int = game.online.first_lobby()
	if lobby != 0:
		say("Joining your friend...")
		game.online.join_lobby.call_deferred(lobby)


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
	var picks := HBoxContainer.new()
	col.add_child(picks)
	for i in 4:
		var b := _button(picks, Rules.CHARS[i].name, pick.bind(i))
		b.toggle_mode = true
		_picks.append(b)
	var row := HBoxContainer.new()
	col.add_child(row)
	_bots_button = _button(row, "", func() -> void:
		_bots = (_bots + 1) % 4
		_refresh())
	_level_button = _button(row, "", func() -> void:
		_level = (_level + 1) % 3
		_refresh())
	_button(col, "PLAY SOLO WITH BOTS", func() -> void: game.start_solo(character, maxi(_bots, 1), _level)).add_theme_font_size_override("font_size", 32)
	_button(col, "HOST ON STEAM", func() -> void: game.host_steam(character, _bots, _level))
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
	_refresh()


func _refresh() -> void:
	_bots_button.text = "BOTS: %d" % _bots
	_level_button.text = Rules.BOT_LEVELS[_level].name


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
	for i in 4:
		_picks[i].set_pressed_no_signal(i == who)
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
	_title.text = "%s, %s" % [info.name, ["HOT DOGS", "NOODLES", "NAAN & CURRY", "COLD DRINKS"][who]]
	_about.text = "%s\n%s\n%s" % [info.how, info.power, info.passive]


func _process(delta: float) -> void:
	if _stage == null or not _stage.visible:
		return
	var t := Time.get_ticks_msec() * 0.0003
	_camera.position = Vector3(0.95 + sin(t) * 0.25, 1.65 + sin(t * 1.7) * 0.05, -5.6)
	_camera.rotation = Vector3(-0.03, PI + 0.03 * sin(t), 0)
	_person.animate(delta)


func close() -> void:
	_stage.free()
	_stage = null
	_main.visible = false
	get_node("Info").visible = false
	visible = false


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
