class_name Settings
extends RefCounted
## Which key does what, and everything else a player can set for themselves. Kept in user://settings.cfg on their own computer.
## A key is a positive number (where it is on the keyboard, whatever is printed on it), a mouse button a negative one.

const FILE := "user://settings.cfg"
const DUCK_AND_MOVE: Array[String] = ["duck", "move"]  # these two may share a key: ducking gives way once there is something on the other
## In the order of the settings page. The first key is the one shown on screen.
const KEYS := {
	"forward": [KEY_W, 0], "back": [KEY_S, 0], "left": [KEY_A, 0], "right": [KEY_D, 0],
	"jump": [KEY_SPACE, 0], "sprint": [KEY_SHIFT, 0], "duck": [KEY_CTRL, KEY_C],
	"click": [-MOUSE_BUTTON_LEFT, 0], "use": [KEY_E, 0], "use_2": [KEY_F, 0], "throw": [KEY_R, 0], "dump": [KEY_X, 0],
	"cart": [KEY_G, 0], "drop": [KEY_Q, 0],
	"slot_1": [KEY_1, 0], "slot_2": [KEY_2, 0], "slot_3": [KEY_3, 0], "slot_4": [KEY_4, 0],
	"attack": [-MOUSE_BUTTON_RIGHT, 0], "move": [KEY_C, -MOUSE_BUTTON_XBUTTON1], "ult": [KEY_V, 0],
	"augment": [KEY_B, 0], "map": [KEY_TAB, 0], "help": [KEY_H, 0], "music": [KEY_M, 0], "lobby": [KEY_L, 0],
}
## [what it starts as, the lowest, the highest, the step] for a slider, [what it starts as, how many choices] for a button.
const VALUES := {
	"mouse": {"sensitivity": [1.0, 0.1, 4.0, 0.05], "invert_y": [0, 2], "invert_wheel": [0, 2]},
	"video": {"window": [0, 2], "vsync": [1, 2], "fps": [0, 6], "resolution": [1.0, 0.5, 1.0, 0.05], "smoothing": [2, 3], "shadows": [2, 3],
		"fov": [82.0, 60.0, 110.0, 1.0], "shake": [1.0, 0.0, 1.0, 0.05]},
	"audio": {"master": [1.0, 0.0, 1.0, 0.05], "effects": [1.0, 0.0, 1.0, 0.05], "voices": [1.0, 0.0, 1.0, 0.05], "street": [1.0, 0.0, 1.0, 0.05],
		"tune": [1.0, 0.0, 1.0, 0.05], "background": [1, 2]},
}
const FPS: Array[int] = [0, 30, 60, 90, 120, 144]
const BUSES := {"master": "Master", "effects": "Effects", "voices": "Voices", "street": "Street", "tune": "Music"}

static var keys := KEYS.duplicate(true)
static var _now := {}
static var _names := {}


static func value(name: String) -> float:
	if _now.is_empty():
		for page in VALUES:
			reset(page)
	return _now[name]


static func choice(name: String) -> int:
	return int(value(name))


static func put(name: String, to: float) -> void:
	value(name)
	for page in VALUES:
		if VALUES[page].has(name):
			var rule: Array = VALUES[page][name]
			_now[name] = clampf(to, rule[1], rule[2]) if rule.size() == 4 else float(clampi(int(to), 0, rule[1] - 1))


static func reset(page: String) -> void:
	if page == "keys":
		keys = KEYS.duplicate(true)
		_names.clear()
		return
	for name: String in VALUES[page]:
		_now[name] = float(VALUES[page][name][0])


# --- Keys ----------------------------------------------------------------

## The number of the key or button an event is about, or 0.
static func code(event: InputEvent) -> int:
	if event is InputEventKey:
		return event.physical_keycode if event.physical_keycode else event.keycode
	if event is InputEventMouseButton and event.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		return -event.button_index
	return 0


## Everything a key does.
static func on(key: int) -> Array:
	return [] if key == 0 else keys.keys().filter(func(what: String) -> bool: return key in keys[what])


## Is one of its keys down? Keys that also do `rather` do not count.
static func held(what: String, rather := "") -> bool:
	for key: int in keys[what]:
		if rather and key in keys[rather]:
			continue
		if key > 0 and Input.is_physical_key_pressed(key) or key < 0 and Input.is_mouse_button_pressed(-key):
			return true
	return false


## Gives something a key. Whatever else that key did loses it; returns what that was, or "".
static func bind(what: String, place: int, key: int) -> String:
	var robbed := ""
	if key != 0:
		for other: String in keys:
			if other == what or what in DUCK_AND_MOVE and other in DUCK_AND_MOVE:
				continue
			for i in 2:
				if keys[other][i] == key:
					keys[other][i] = 0
					robbed = other
		if keys[what][1 - place] == key:  # it only has to be there once
			keys[what][1 - place] = 0
	keys[what][place] = key
	_names.clear()
	return robbed


static func key_name(key: int) -> String:
	if key == 0:
		return "-"
	if key < 0:
		return Text.of("keys.mouse_%d" % -key) if Text.has("keys.mouse_%d" % -key) else Text.of("keys.mouse", {"number": -key})
	var printed := key  # on a French keyboard the key where W is on others says Z
	if DisplayServer.get_name() != "headless":
		printed = DisplayServer.keyboard_get_keycode_from_physical(key)
	return OS.get_keycode_string(printed if printed else key)


## What to call the key for something on screen. "walk" is the four that move you.
static func label(what: String) -> String:
	if not _names.has(what):
		if what == "walk":
			var four := ["forward", "left", "back", "right"].map(func(w: String) -> String: return label(w))
			_names[what] = ("" if four.all(func(n: String) -> bool: return n.length() == 1) else " ").join(four)
		else:
			_names[what] = key_name(keys[what][0] if keys[what][0] else keys[what][1])
	return _names[what]


## Fills in {key_use} and the like in a text.
static func with_keys(line: String) -> String:
	if "{key_" in line:
		for what: String in ["walk"] + keys.keys():
			line = line.replace("{key_%s}" % what, label(what))
	return line


# --- Keeping them ----------------------------------------------------------

static func write(file := FILE) -> void:
	var c := ConfigFile.new()
	for what: String in keys:
		c.set_value("keys", what, keys[what])
	for page: String in VALUES:
		for name: String in VALUES[page]:
			c.set_value(page, name, value(name))
	var error := c.save(file)
	if error:
		push_warning("Could not keep the settings: " + error_string(error))


## Whatever is missing or makes no sense stays as it was.
static func read(file := FILE) -> void:
	var c := ConfigFile.new()
	if c.load(file):
		return
	for what: String in keys:
		var saved: Variant = c.get_value("keys", what, null)
		if saved is Array and saved.size() == 2 and saved.all(func(k: Variant) -> bool: return k is int):
			keys[what] = saved
	_names.clear()
	for page: String in VALUES:
		for name: String in VALUES[page]:
			var saved: Variant = c.get_value(page, name, null)
			if (saved is float or saved is int) and is_finite(saved):
				put(name, saved)


# --- Doing what they say -----------------------------------------------------

## Sounds go through one of these on their way out, so that each kind has its own volume.
static func make_buses() -> void:
	for bus: String in BUSES.values():
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")


static func apply(game: Node) -> void:
	for name: String in BUSES:
		var bus := AudioServer.get_bus_index(BUSES[name])
		var loud := value(name)
		AudioServer.set_bus_volume_db(bus, linear_to_db(loud * loud))  # squared: that is how ears count
	quieten(game.get_window().has_focus())
	picture(game)
	Engine.max_fps = FPS[choice("fps")]
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if choice("shadows") == 2 else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	RenderingServer.directional_shadow_atlas_set_size(4096 if choice("shadows") == 2 else 2048, true)
	game.town.sun.shadow_enabled = choice("shadows") > 0
	if game.quiet or DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if choice("vsync") else DisplayServer.VSYNC_DISABLED)
	var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if full != (choice("window") == 1):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


## Sharp up to 1440 lines; larger windows stretch the 3D picture a little to stay quick.
static func picture(game: Node) -> void:
	var view := game.get_viewport()
	view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][choice("smoothing")]
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = clampf(1440.0 / maxf(game.get_window().size.y, 1.0), 0.4, 1.0) * value("resolution")


## Silence while another window is in front, for those who want that.
static func quieten(in_front: bool) -> void:
	AudioServer.set_bus_mute(0, not in_front and choice("background") == 0)
