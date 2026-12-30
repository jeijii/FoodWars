class_name SettingsPage
extends Control
## The settings screen, with a tab each for the keys, the mouse, the picture and the sound. Everything works at once and is kept.

signal closed

const TABS: Array[String] = ["keys", "mouse", "video", "audio"]
const WIDE := 1010.0

var menu: Menu
var tab := "keys"
var asking := []  # [what, 0 or 1]: which key is about to be chosen
var _tabs: Array[Button] = []
var _rows: Control
var _note: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new()  # nothing behind it can be clicked
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	var box := menu._panel(middle, Color(0.08, 0.055, 0.045, 0.97), Hud.GOLD)
	box.custom_minimum_size = Vector2(WIDE, 640)
	box.add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	box.add_child(top)
	menu._label(top, Text.of("settings.title"), 40, Hud.GOLD).custom_minimum_size.x = 250
	for name in TABS:
		var b := menu._button(top, Text.of("settings.tab_" + name), show_tab.bind(name))
		b.toggle_mode = true
		_tabs.append(b)
	_rows = MarginContainer.new()
	_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_rows)
	_note = menu._label(box, "", 18, Color(0.95, 0.8, 0.6))
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	box.add_child(bottom)
	menu._button(bottom, Text.of("settings.reset"), func() -> void:
		Settings.reset(tab)
		_changed()
		show_tab(tab))
	menu._button(bottom, Text.of("settings.back"), close).name = "Back"


func open() -> void:
	visible = true
	show_tab(tab)


func close() -> void:
	if visible:
		visible = false
		asking = []
		_changed()  # sliders moved with the arrow keys, too
		closed.emit()


func show_tab(name: String) -> void:
	tab = name
	asking = []
	_note.text = Text.of("settings.keys_hint") if name == "keys" else ""
	for i in TABS.size():
		_tabs[i].set_pressed_no_signal(TABS[i] == name)
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	if name == "keys":
		_key_rows()
	else:
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 10)
		_rows.add_child(list)
		for what: String in Settings.VALUES[name]:
			if Settings.VALUES[name][what].size() == 4:
				_slider(list, what, Settings.VALUES[name][what])
			else:
				_choice(list, what, Settings.VALUES[name][what][1])


func _changed() -> void:
	Settings.apply(menu.game)
	if not menu.game.quiet:
		Settings.write()


# --- Mouse, picture and sound ------------------------------------------------

func _row(list: Control, what: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size.y = 44
	list.add_child(row)
	menu._label(row, Text.of("settings." + what), 23).custom_minimum_size.x = 400
	return row


func _slider(list: Control, what: String, rule: Array) -> void:
	var row := _row(list, what)
	var s := HSlider.new()
	s.name = what
	s.min_value = rule[1]
	s.max_value = rule[2]
	s.step = rule[3]
	s.value = Settings.value(what)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var shown := menu._label(row, "", 23, Hud.GOLD)
	shown.custom_minimum_size.x = 90
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var say := func() -> void: shown.text = "%d°" % s.value if what == "fov" else ("%.2f" % s.value if what == "sensitivity" else "%d%%" % roundi(s.value * 100))
	say.call()
	s.value_changed.connect(func(to: float) -> void:
		Settings.put(what, to)
		Settings.apply(menu.game)
		say.call())
	s.drag_ended.connect(func(_moved: bool) -> void:
		_changed()
		if what in ["master", "effects"]:
			menu.game.sfx.play_flat("clang", -8.0)
		elif what == "voices":
			menu.game.sfx.play_flat("yum_m2", -4.0))


func _choice(list: Control, what: String, many: int) -> void:
	var row := _row(list, what)
	var says := func() -> String: return _words(what, Settings.choice(what))
	var b := menu._button(row, says.call(), func() -> void: pass)
	b.name = what
	b.pressed.connect(func() -> void:
		Settings.put(what, (Settings.choice(what) + 1) % many)
		_changed()
		b.text = says.call())


func _words(what: String, at: int) -> String:
	if what == "fps":
		return Text.of("settings.fps_free") if at == 0 else str(Settings.FPS[at])
	if Text.has("settings.%s_%d" % [what, at]):
		return Text.of("settings.%s_%d" % [what, at])
	return Text.of("settings.on" if at else "settings.off")


# --- Keys ----------------------------------------------------------------

func _key_rows() -> void:
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 26)
	_rows.add_child(halves)
	var all := Settings.keys.keys()
	var many := ceili(all.size() / 2.0)
	for half in 2:
		var grid := GridContainer.new()
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 3)
		halves.add_child(grid)
		for what: String in all.slice(half * many, (half + 1) * many):
			var name := menu._label(grid, Text.of("settings.do_" + what), 18)
			name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for place in 2:
				var b := menu._button(grid, "", _ask.bind(what, place))
				b.name = "%s_%d" % [what, place]
				b.size_flags_horizontal = Control.SIZE_FILL
				b.focus_mode = Control.FOCUS_NONE  # or Space would press it again
				b.custom_minimum_size = Vector2(112, 32)
				b.clip_text = true
				b.add_theme_font_size_override("font_size", 17)
				for state: String in ["normal", "hover", "pressed"]:  # lower than other buttons
					var flat: StyleBoxFlat = menu.theme.get_stylebox(state, "Button").duplicate()
					flat.content_margin_top = 3
					flat.content_margin_bottom = 4
					b.add_theme_stylebox_override(state, flat)
				_write_key(b, what, place)


func _write_key(b: Button, what: String, place: int) -> void:
	var pair: Array = Settings.keys[what]
	b.text = Text.of("settings.press") if asking == [what, place] else Settings.key_name(pair[place])
	var none: bool = pair[0] == 0 and pair[1] == 0
	b.add_theme_color_override("font_color", Hud.GOLD if asking == [what, place] else (Color(1.0, 0.4, 0.3) if none else Hud.CREAM))


func _write_keys() -> void:
	for what: String in Settings.keys:
		for place in 2:
			_write_key(_rows.find_child("%s_%d" % [what, place], true, false), what, place)


func _ask(what: String, place: int) -> void:
	asking = [what, place]
	_note.text = Text.of("settings.press_hint", {"what": Text.of("settings.do_" + what)})
	_write_keys()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var key := Settings.code(event)
	if key == 0 or not event.is_pressed() or event.is_echo():
		return
	if asking.is_empty():
		if key == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close()
		return
	get_viewport().set_input_as_handled()
	var what: String = asking[0]
	var place: int = asking[1]
	asking = []
	_note.text = Text.of("settings.keys_hint")
	if key != KEY_ESCAPE:
		var robbed := Settings.bind(what, place, 0 if key in [KEY_BACKSPACE, KEY_DELETE] else key)
		if robbed:
			_note.text = Text.of("settings.taken", {"key": Settings.key_name(key), "what": Text.of("settings.do_" + robbed)})
		_changed()
	_write_keys()
