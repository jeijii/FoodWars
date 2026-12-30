extends Control
## The skin editor, a tool for making the game rather than a part of it: swap the texture of any asset for a picture
## of your own and see it in place straight away. Double-click skin_editor.command or skin_editor.cmd to open it.

const SkinMixer := preload("skin_mixer.gd")
## First every asset with the parts it is made of, then the textures themselves, which change everything that uses them.
const ASSETS: Array[Array] = [
	["Characters and customers", ["person_"]], ["Carts and dishes", ["cart_", "dish_", "bottle", "bowl", "sausage", "noodles", "dough", "ball", "cup", "tongs", "ladle", "peel", "can"]],
	["Vehicles", ["truck", "car", "plane"]], ["Weapons and pickups", ["pistol", "rocket", "mine", "shell", "bomb", "crate", "fast", "storage", "price", "bigsausage", "noodlelink", "gaspipe", "clipboard"]],
	["Buildings and places", ["house", "subway", "fence", "far_towers", "washing", "ground", "road_lines"]],
	["Street furniture", ["trash_bin", "trash_bags", "trash_basket", "trash_boxes", "lamp_post", "traffic_light", "hydrant", "mailbox", "news_boxes", "bench", "planter", "tree", "street_crates", "fruit_stand"]], ["Gore", ["giblet", "heap", "log"]]]
const VARIANTS := {"bowl": 6, "bottle": 2, "giblet": 6, "car": 7}  # models that come in several kinds

const GROUPS: Array[Array] = [
	["Everywhere: faces", ["head_"]], ["Everywhere: clothes", ["torso_", "pants_", "boxers", "skin", "cloth"]], ["Everywhere: signs and posters", ["sign_", "poster"]],
	["Everywhere: buildings", ["brick", "plaster", "stone", "roof", "window_", "shopfront", "shutter", "door_", "corrugated"]], ["Everywhere: ground", ["asphalt", "cobble", "dirt", "grass", "paving", "sidewalk", "water"]],
	["Everywhere: materials", ["wood", "stripes", "metal", "food", "broth", "coals", "crate", "trash", "rubber", "grain", "leaf", "rug"]], ["Mess, smoke and icons", ["splat", "puff", "blob", "icon_"]]]
const NAMES := {"head_naan": "Raj's face", "head_noodle": "Lee's face", "head_frank": "Frank's face", "head_fizz": "Fizz's face", "head_inspector": "Inspector's face", "head_bomber": "Bomber's face",
	"torso_naan": "Raj's shirt", "torso_noodle": "Lee's shirt", "torso_frank": "Frank's shirt", "torso_fizz": "Fizz's shirt", "torso_inspector": "Inspector's suit", "torso_bomber": "Bomber's coat",
	"sign_hotdog": "Frank's sign", "sign_noodle": "Lee's sign", "sign_naan": "Raj's sign", "sign_drink": "Fizz's sign", "sign_scraps": "Trash bin sign", "sign_truck": "Premium truck side", "sign_closed": "Closed by inspector sign",
	"cloth": "Sleeves, awning edges, flags", "grain": "Plain surfaces, lamps, bowls", "metal": "Metal, cars", "rubber": "Tyres, bin bags, car windows", "food": "All food", "broth": "Broth and drinks", "stripes": "Awnings", "skin": "Skin: hands, arms, legs"}
## The same materials when they are part of one asset.
const PARTS := {"metal": "metal", "rubber": "rubber and glass", "cloth": "cloth", "grain": "plain parts", "food": "food", "broth": "liquid", "skin": "skin", "stripes": "stripes", "sign_truck": "sign", "sign_scraps": "sign",
	"sign_hotdog": "sign", "sign_noodle": "sign", "sign_naan": "sign", "sign_drink": "sign"}
const MAX_PICTURE := 2048

var recipe := {}
var texture_name := ""
var picture: ImageTexture  # what is being laid on; the original texture until something is loaded
var picture_is_ours := false
var dirty := false

var _mixer: SkinMixer
var _live: ImageTexture
var _baked: Image
var _wanted := false
var _busy := false
var _undo: Array[Dictionary] = []
var _undo_after := 0.0
var _undo_what := ""
var _copied := {}
var _copied_picture: ImageTexture
var _group: OptionButton
var _list: ItemList
var _canvas: Control
var _tiled: CheckBox
var _view: SubViewport
var _camera: Camera3D
var _stage: Node3D
var _town: Town
var _parts := {}  # asset -> the textures on it
var _person: Person
var _look_at := Vector3(0, 1, 0)
var _far := 3.0
var _in_town := false  # looking at the real thing rather than a model of its own
var _angle := Vector2(0.5, 0.12)
var _controls := {}
var _title: Label
var _status: Label
var _files: FileDialog
var _filling := false
var _posed := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_window().title = "Food Wars skin editor"
	get_tree().auto_accept_quit = false
	Art.packed = false
	Art.forget()
	DirAccess.make_dir_recursive_absolute(Art.skins().path_join("sources"))
	_mixer = SkinMixer.new()
	add_child(_mixer)
	_build()
	_take_stock()
	get_window().files_dropped.connect(func(files: PackedStringArray) -> void: load_picture(files[0]))
	select("truck.sign_truck")


func _exit_tree() -> void:
	Art.packed = true
	Art.forget()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if dirty:
			await save()
		get_tree().quit()


## Finds out what everything is made of by building it all once.
func _take_stock() -> void:
	var meshes: Array = _town.find_children("*", "MeshInstance3D", true, false).map(func(n: MeshInstance3D) -> Mesh: return n.mesh).filter(func(m: Mesh) -> bool: return m != null)
	for group: Array in ASSETS:
		for asset: String in group[1]:
			if not _town.places.has(asset) and not asset.ends_with("_"):
				for i: int in VARIANTS.get(asset, 1):
					meshes.append(Props.mesh("%s:%d" % [asset, 1 if asset == "crate" else i]))
	for who in 4:
		meshes.append(Props.cart(who, Rules.COLORS[who]))
		meshes.append(Props.mesh("dish:%d" % who))
		for k in 2:
			meshes.append(Props.topping(who, k))
	for look in _everyone():
		meshes.append_array(Person._parts(look).values())
	for mesh: Mesh in meshes:
		for i in mesh.get_surface_count():
			var name: String = mesh.surface_get_material(i).get_meta("wears", "")
			if "." in name:
				_parts.get_or_add(name.get_slice(".", 0), {})[Art.base(name)] = true


# --- Layout --------------------------------------------------------------

func _build() -> void:
	var t := Theme.new()
	t.default_font_size = 15
	theme = t
	var back := ColorRect.new()
	back.color = Color(0.13, 0.12, 0.115)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var edge := MarginContainer.new()
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		edge.add_theme_constant_override("margin_" + side, 12)
	add_child(edge)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	edge.add_child(columns)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 250
	columns.add_child(left)
	_group = OptionButton.new()
	for g: Array in ASSETS + GROUPS:
		_group.add_item(g[0])
	_group.item_selected.connect(_show_group)
	left.add_child(_group)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.fixed_icon_size = Vector2i(44, 44)
	_list.item_selected.connect(func(i: int) -> void: select(_list.get_item_metadata(i)))
	left.add_child(_list)
	_button(left, "Open the skins folder", func() -> void: OS.shell_open(Art.skins()))
	_button(left, "Save and start the game", _play)

	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(middle)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 22)
	middle.add_child(_title)
	var row := HBoxContainer.new()
	middle.add_child(row)
	_button(row, "Load picture...", func() -> void: _files.popup_centered_ratio(0.7))
	_button(row, "Paste picture", paste)
	_button(row, "Undo", undo)
	_button(row, "Save", save)
	_button(row, "Remove skin", remove)
	_canvas = Control.new()
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.clip_contents = true
	_canvas.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_canvas.draw.connect(_draw_canvas)
	_canvas.gui_input.connect(_on_canvas)
	middle.add_child(_canvas)
	_tiled = CheckBox.new()
	_tiled.text = "Show it repeated, to check the joins"
	_tiled.toggled.connect(func(_on: bool) -> void: _canvas.queue_redraw())
	middle.add_child(_tiled)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = 1.15
	box.gui_input.connect(_on_preview)
	middle.add_child(box)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	box.add_child(_view)
	_status = Label.new()
	_status.clip_text = true
	_status.modulate = Color(1.0, 0.85, 0.5)
	middle.add_child(_status)
	_light()

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 318
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(right)
	_heading(right, "PLACE   (drag and scroll on the picture)")
	row = HBoxContainer.new()
	right.add_child(row)
	_button(row, "Fill", place.bind("fill"))
	_button(row, "Fit", place.bind("fit"))
	_button(row, "Stretch", place.bind("stretch"))
	_button(row, "On the front", place.bind("front")).tooltip_text = "Faces and shirts wrap all the way round. This puts the picture on the front only."
	_slider(right, "zoom", "Size", 0.05, 4.0, 0.01)
	_slider(right, "stretch", "Width", 0.25, 4.0, 0.01)
	_slider(right, "turn", "Turn", -180, 180, 1)
	row = HBoxContainer.new()
	right.add_child(row)
	_check(row, "flip_h", "Mirror"); _check(row, "flip_v", "Upside down"); _check(row, "repeat", "Repeat")
	_slider(right, "feather", "Soft edge", 0.0, 1.0, 0.01)
	_slider(right, "opacity", "Opacity", 0.0, 1.0, 0.01)
	_color(right, "backdrop", "backdrop_color", "Plain colour behind it")
	_color(right, "key", "key_color", "Remove a colour (background)")
	_slider(right, "key_range", "How much", 0.02, 1.0, 0.01)
	_heading(right, "RETRO")
	_choice(right, "detail", "Resolution", ["Full", "Half", "Quarter", "1/8  (PS1)", "1/16", "1/32"])
	_check(right, "crisp", "Hard square pixels")
	_slider(right, "colors", "Shades per colour (0 = all)", 0, 32, 1)
	_heading(right, "COLOUR")
	_slider(right, "bright", "Brightness", -0.6, 0.6, 0.01)
	_slider(right, "contrast", "Contrast", 0.2, 2.5, 0.01)
	_slider(right, "saturation", "Colourfulness", 0.0, 2.5, 0.01)
	_slider(right, "hue", "Hue", -180, 180, 1)
	_slider(right, "grime", "Grime", 0.0, 1.0, 0.01)
	_heading(right, "IN THE GAME")
	_slider(right, "seamless", "Hide the joins when repeated", 0.0, 1.0, 0.01)
	_check(right, "cutout", "Keep the original cut-out shape")
	_check(right, "paint", "Let the game tint it")
	_heading(right, "MORE")
	row = HBoxContainer.new()
	right.add_child(row)
	_button(row, "Copy skin", copy_skin)
	_button(row, "Paste skin", paste_skin).tooltip_text = "Puts the same picture and settings on this texture."
	_button(right, "Reset all settings", func() -> void:
		_remember("reset")
		recipe = _fresh()
		_fill_controls()
		_changed())
	_button(right, "Export the original, to paint on", export_original)

	_files = FileDialog.new()
	_files.access = FileDialog.ACCESS_FILESYSTEM
	_files.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_files.use_native_dialog = true
	_files.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp,*.bmp,*.tga;Pictures"])
	_files.file_selected.connect(load_picture)
	add_child(_files)


func _light() -> void:
	_town = Town.new()
	_view.add_child(_town)
	for i in Town.BINS.size():
		_town.show_bin(i, Town.FULL[Town.BINS[i].kind])
	for i in 6:
		_town.set_hour(15.0)
	_camera = Camera3D.new()
	_camera.fov = 45
	_view.add_child(_camera)
	_stage = Node3D.new()
	_stage.position = Vector3(0, 300, 0)  # up in the clear air
	_stage.rotation.y = PI  # facing the sun
	_view.add_child(_stage)


func _button(parent: Control, text: String, what: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: what.call())
	parent.add_child(b)
	return b


func _heading(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.modulate = Color(1.0, 0.75, 0.35)
	parent.add_child(l)


func _slider(parent: Control, key: String, text: String, low: float, high: float, step: float) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 104
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var n := SpinBox.new()
	n.min_value = low
	n.max_value = high
	n.step = step
	n.share(s)
	row.add_child(n)
	s.value_changed.connect(_set_value.bind(key))
	_controls[key] = s


func _check(parent: Control, key: String, text: String) -> void:
	var c := CheckBox.new()
	c.text = text
	c.toggled.connect(_set_value.bind(key))
	parent.add_child(c)
	_controls[key] = c


func _choice(parent: Control, key: String, text: String, options: Array) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 104
	row.add_child(l)
	var o := OptionButton.new()
	for option: String in options:
		o.add_item(option)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.item_selected.connect(_set_value.bind(key))
	row.add_child(o)
	_controls[key] = o


func _color(parent: Control, key: String, color_key: String, text: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	_check(row, key, text)
	var c := ColorPickerButton.new()
	c.custom_minimum_size = Vector2(44, 0)
	c.edit_alpha = false
	c.color_changed.connect(func(value: Color) -> void: _set_value(value.to_html(false), color_key))
	row.add_child(c)
	_controls[color_key] = c


func _fill_controls() -> void:
	_filling = true
	for key: String in _controls:
		var c: Control = _controls[key]
		if c is HSlider: c.value = recipe[key]
		elif c is CheckBox: c.button_pressed = recipe[key]
		elif c is OptionButton: c.select(int(recipe[key]))
		elif c is ColorPickerButton: c.color = Color.html(recipe[key])
	_filling = false


func _set_value(value: Variant, key: String) -> void:
	if _filling:
		return
	_remember(key)
	recipe[key] = value
	if key == "paint":
		_dress()
	_changed()


# --- Choosing a texture --------------------------------------------------

static func nice_name(name: String) -> String:
	if "." in name:
		var asset := name.get_slice(".", 0)
		var who := asset.get_slice("_", 1)
		if asset.begins_with("person_"):
			asset = "Customer, %s" % asset.trim_prefix("person_").replace("_", " ") if who in ["man", "woman"] else {"noodle": "Lee", "naan": "Raj"}.get(who, who.capitalize())
		elif asset.begins_with("cart_") or asset.begins_with("dish_"):
			asset = "%s's %s" % [who.capitalize(), asset.get_slice("_", 0)]
		else:
			asset = {"fast": "Chilli power-up", "storage": "Storage power-up", "price": "Price power-up", "ball": "Raw dough", "shell": "Rocket in flight", "bigsausage": "Floppy sausage", "noodlelink": "Noodle whip", "plane": "Flying hot dog"}.get(asset, asset.capitalize())
		if Art.base(name).begins_with("body_"):
			return asset
		return "%s: %s" % [asset, PARTS.get(Art.base(name), nice_name(Art.base(name)).to_lower())]
	if NAMES.has(name):
		return NAMES[name]
	return name.replace("head_", "Customer's face ").replace("torso_", "Customer's shirt ").replace("pants_", "Trousers, ").replace("sign_shop", "Shop sign ").replace("icon_", "Icon: ").replace("splat", "Splat ").replace("poster", "Poster ").replace("_", ", ").capitalize()


func textures(group: int) -> Array[String]:
	var out: Array[String] = []
	if group < ASSETS.size():
		var assets := _parts.keys()
		assets.sort()
		for start: String in ASSETS[group][1]:
			for asset: String in assets:
				if asset == start or start.ends_with("_") and asset.begins_with(start):
					for part: String in _parts[asset]:
						out.append(asset + "." + part)
		return out
	group -= ASSETS.size()
	var files := Array(ResourceLoader.list_directory("res://assets/textures"))
	files.sort()
	for start: String in GROUPS[group][1]:
		for file: String in files:
			if file.ends_with(".webp") and file.begins_with(start) and file.get_basename() not in out:
				out.append(file.get_basename())
	return out


func _show_group(group: int) -> void:
	_group.select(group)
	_list.clear()
	for name in textures(group):
		var i := _list.add_item(("* " if Art.has_skin(name) else "") + nice_name(name), Art.tex(name))
		_list.set_item_metadata(i, name)
		if name == texture_name:
			_list.select(i)


func _fresh() -> Dictionary:
	var r := SkinMixer.DEFAULTS.duplicate()
	r.paint = Art.base(texture_name) in Art.PAINTED
	return r


func _source_path() -> String:
	return Art.skins().path_join("sources").path_join(texture_name + ".png")


## Unsaved work on the texture before this one is saved first.
func select(name: String) -> void:
	if name == texture_name:
		return
	if dirty:
		await save()
	if texture_name:
		Art.take_off(texture_name)
	texture_name = name
	_undo.clear()
	recipe = _fresh()
	recipe.merge(Art.skin_settings(name), true)
	picture_is_ours = FileAccess.file_exists(_source_path())
	if picture_is_ours:
		picture = _to_texture(Image.load_from_file(_source_path()))
	elif Art.has_skin(name) and Art.skin_settings(name).is_empty():  # painted by hand
		picture = _to_texture(Image.load_from_file(Art.skins().path_join(name + ".png")))
		picture_is_ours = true
	else:
		picture = _to_texture(Art.tex(name).get_image())
	_live = null
	_angle = Vector2(0.5, 0.12)
	_title.text = nice_name(name) + ("   (your skin)" if Art.has_skin(name) else "")
	if name not in textures(_group.selected):
		for group in ASSETS.size() + GROUPS.size():
			if name in textures(group):
				_show_group(group)
				break
	for i in _list.item_count:
		if _list.get_item_metadata(i) == name:
			_list.select(i)
			_list.ensure_current_is_visible()
	_fill_controls()
	await _bake()
	dirty = false


func _to_texture(img: Image) -> ImageTexture:
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var big := maxi(img.get_width(), img.get_height())
	if big > MAX_PICTURE:
		img.resize(maxi(img.get_width() * MAX_PICTURE / big, 1), maxi(img.get_height() * MAX_PICTURE / big, 1), Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# --- Pictures ------------------------------------------------------------

func load_picture(path: String) -> void:
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		say("That is not a picture I can read. Try PNG, JPG or WebP.")
		return
	use_picture(img)


func paste() -> void:
	var img := DisplayServer.clipboard_get_image() if DisplayServer.clipboard_has_image() else null
	if img == null or img.is_empty():
		say("There is no picture on the clipboard. In your browser, right click a picture and choose Copy Image.")
		return
	use_picture(img)


func use_picture(img: Image) -> void:
	_remember("picture")
	picture = _to_texture(img)
	picture_is_ours = true
	place("front" if _front().size != Vector2.ONE else "fill")
	say("Drag it into place, then adjust it on the right.")


## The part of a wrap-around texture that ends up at the front, as shares of the canvas.
func _front() -> Rect2:
	if Art.base(texture_name).begins_with("head_"):
		return Rect2(0.3, 0.14, 0.4, 0.72)
	if Art.base(texture_name).begins_with("torso_"):
		return Rect2(0.3, 0.1, 0.4, 0.8)
	return Rect2(0, 0, 1, 1)


func place(how: String) -> void:
	_remember("picture")
	var canvas := Art.original(texture_name).get_size()
	var size := picture.get_size()
	var fill := SkinMixer.cover(canvas, size)
	recipe.x = 0.0
	recipe.y = 0.0
	recipe.turn = 0.0
	recipe.zoom = 1.0
	recipe.stretch = 1.0
	match how:
		"fit":
			recipe.zoom = minf(canvas.x / size.x, canvas.y / size.y) / fill
		"stretch":
			recipe.zoom = canvas.y / size.y / fill
			recipe.stretch = (canvas.x / size.x) / (canvas.y / size.y)
		"front":
			var f := _front()
			recipe.zoom = maxf(f.size.x * canvas.x / size.x, f.size.y * canvas.y / size.y) / fill
			recipe.x = f.get_center().x - 0.5
			recipe.y = f.get_center().y - 0.5
			if f.size != Vector2.ONE:
				recipe.feather = maxf(recipe.feather, 0.25)
	_fill_controls()
	_changed()


func copy_skin() -> void:
	_copied = recipe.duplicate()
	_copied_picture = picture
	say("Copied. Pick another texture and press Paste skin.")


func paste_skin() -> void:
	if _copied.is_empty():
		say("Copy a skin first.")
		return
	_remember("paste")
	recipe = _copied.duplicate()
	picture = _copied_picture
	picture_is_ours = true
	_fill_controls()
	_dress()
	_changed()


## Dragging one slider is one step, however long it takes.
func _remember(what: String) -> void:
	if _undo_after <= 0.0 or what != _undo_what:
		_undo.append({"recipe": recipe.duplicate(), "picture": picture, "ours": picture_is_ours})
		if _undo.size() > 60:
			_undo.pop_front()
	_undo_what = what
	_undo_after = 0.4


func undo() -> void:
	if _undo.is_empty():
		return
	var last: Dictionary = _undo.pop_back()
	recipe = last.recipe
	picture = last.picture
	picture_is_ours = last.ours
	_undo_after = 0.0
	_fill_controls()
	_dress()
	_changed()


# --- Saving --------------------------------------------------------------

func save() -> void:
	while _busy or _wanted:
		await get_tree().process_frame
	await _bake()
	var folder := Art.skins()
	DirAccess.make_dir_recursive_absolute(folder.path_join("sources"))
	var error := _baked.save_png(folder.path_join(texture_name + ".png"))
	if error == OK and picture_is_ours:
		error = picture.get_image().save_png(_source_path())
	if error != OK:
		say("Could not save: " + error_string(error))
		return
	var file := FileAccess.open(folder.path_join(texture_name + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(recipe, "\t"))
	file.close()
	dirty = false
	_title.text = nice_name(texture_name) + "   (your skin)"
	_mark(texture_name)
	say("Saved. The game uses it from now on.")


## Back to the texture that came with the game. The files go to the system's trash.
func remove() -> void:
	for path: String in [Art.skins().path_join(texture_name + ".png"), Art.skins().path_join(texture_name + ".json"), _source_path()]:
		if FileAccess.file_exists(path) and OS.move_to_trash(path) != OK:
			say("Could not remove " + path.get_file())
			return
	dirty = false
	var name := texture_name
	Art.take_off(name)
	texture_name = ""
	await select(name)
	say("Back to the original.")


func export_original() -> void:
	var path := Art.skins().path_join("sources").path_join(texture_name + "_original.png")
	var img := Art.original(texture_name).get_image()
	if img.is_compressed():
		img.decompress()
	img.save_png(path)
	OS.shell_show_in_file_manager(path)
	say("Paint on it in any program, then load it back in and press Stretch.")


func _mark(name: String) -> void:
	for i in _list.item_count:
		if _list.get_item_metadata(i) == name:
			_list.set_item_text(i, ("* " if Art.has_skin(name) else "") + nice_name(name))
			_list.set_item_icon(i, ImageTexture.create_from_image(_baked))


func _play() -> void:
	if dirty:
		await save()
	OS.create_process(OS.get_executable_path(), ["--path", ProjectSettings.globalize_path("res://")])
	say("Starting the game with your skins. Restart it to see later changes.")


func say(text: String) -> void:
	_status.text = text


# --- Showing it ----------------------------------------------------------

func _changed() -> void:
	dirty = true
	_wanted = true


func _process(delta: float) -> void:
	_undo_after -= delta
	if _wanted and not _busy:
		_wanted = false
		_bake()
	if is_instance_valid(_person):
		_person.animate(delta)
	var way := Vector3(sin(_angle.x) * cos(_angle.y), sin(_angle.y), -cos(_angle.x) * cos(_angle.y))
	var at := _look_at + way * _far
	_camera.position = at if _in_town else _stage.transform * at
	_camera.look_at(_look_at if _in_town else _stage.transform * _look_at)


func _bake() -> void:
	_busy = true
	_baked = await _mixer.mix(recipe, picture, Art.original(texture_name))
	var img: Image = _baked.duplicate()
	img.generate_mipmaps()
	if _live == null:
		_live = ImageTexture.create_from_image(img)
		_dress()
	else:
		_live.update(img)
	_canvas.queue_redraw()
	_busy = false


## Rebuilds the model with the texture being worked on.
func _dress() -> void:
	if _live == null:
		return
	Art.try_on(texture_name, _live, recipe.paint)
	for child in _stage.get_children():
		child.free()
	_person = null
	_look_at = Vector3(0, 1.0, 0)
	_far = 3.0
	_in_town = false
	var n := texture_name
	if "." in n:
		_show_asset(n.get_slice(".", 0), Art.base(n))
		return
	var g := Geo.new()
	if n.begins_with("head_") or n.begins_with("torso_") or n.begins_with("pants_") or n in ["boxers", "skin"]:
		_person = Person.new()
		_stage.add_child(_person)
		_person.build(_who_wears(n))
		_person.drop_trousers(n == "boxers")
		_look_at = Vector3(0, 1.62 if n.begins_with("head_") else (1.2 if n.begins_with("torso_") else 0.9), 0)
		_far = 0.9 if n.begins_with("head_") else (1.6 if n.begins_with("torso_") else 2.4)
	elif n in ["sign_hotdog", "sign_noodle", "sign_naan", "sign_drink", "wood", "stripes", "coals", "broth", "cloth"]:
		var who := maxi(["sign_hotdog", "sign_noodle", "sign_naan", "sign_drink"].find(n), 0)
		if n == "broth":
			who = Rules.LEE
			for i in Rules.SLOTS:
				var full := Geo.put(_stage, Props.mesh("liquid"), Props.liquid(who, i)[1])
				full.scale = Vector3(0.16, 1, 0.16)
		Geo.put(_stage, Props.cart(who, Rules.COLORS[who]))
		_look_at = Vector3(0, 1.45, 0)
		_far = 4.6
	elif n == "metal":
		Geo.put(_stage, Props.mesh("car:0"))
		_look_at = Vector3(0, 0.7, 0)
		_far = 6.0
	elif n == "sign_truck":
		Geo.put(_stage, Props.mesh("truck"))
		_look_at = Vector3(0, 1.4, 0)
		_far = 7.5
		_angle.x = 1.3
	elif n in ["food", "crate"]:
		Geo.put(_stage, Props.mesh("crate:3"))
		for who in 4:
			Geo.put(_stage, Props.mesh("dish:%d" % who), Vector3(-0.45 + 0.3 * who, 0, -0.45))
		_look_at = Vector3(0, 0.15, -0.15)
		_far = 1.6
		_angle.y = 0.5
	elif n in ["trash", "sign_scraps", "rubber", "corrugated"]:
		Town.dumpster_model().attach(_stage)
		_look_at = Vector3(0, 0.8, 0)
		_far = 3.8
	elif n == "leaf":
		Town.tree_model(1.0).attach(_stage)
		_look_at = Vector3(0, 3.2, 0)
		_far = 7.5
	elif n in GROUPS[4][1]:
		g.quad(n, Vector3(-5, 0, 5), Vector3(5, 0, 5), Vector3(5, 0, -5), Vector3(-5, 0, -5), Color.WHITE, Vector2.ONE * 10 * 0.35)
		_person = Person.new()
		_stage.add_child(_person)
		_person.build(Person.CHARS[0])
		_look_at = Vector3(0, 0.6, 0)
		_far = 7.0
		_angle.y = 0.45
	elif n in ["brick", "stone", "roof", "shopfront", "shutter"] or n.begins_with("plaster") or n.begins_with("window_") or n.begins_with("door_") or n.begins_with("sign_shop") or n.begins_with("poster"):
		_house(g, n)
	elif n == "sign_closed":
		g.box(n, Vector3(2.0, 0.55, 0.05), Vector3(0, 1, 0), Color.WHITE, 0.0)
	elif n.begins_with("splat") or n.begins_with("icon_") or n in ["puff", "blob"]:
		var plane := QuadMesh.new()
		plane.size = Vector2.ONE * 1.6
		plane.material = Art.sprite(n)
		var node := Geo.put(_stage, plane, Vector3(0, 1, 0))
		node.rotation.y = PI
		_angle = Vector2(0.2, 0.0)
	else:
		g.box(n, Vector3.ONE * 1.4, Vector3(0, 1, 0))
		_far = 3.6
	if not g.is_empty():
		g.attach(_stage)


func _show_asset(asset: String, part: String) -> void:
	if _town.places.has(asset):
		_in_town = true
		var box: AABB = _town.places[asset]
		_look_at = box.get_center()
		_far = clampf(box.size.length() * 1.1, 3.5, 34.0)
		if dirty or _posed == asset:
			return
		_posed = asset
		_angle = Vector2(atan2(-_look_at.x, _look_at.z), 0.3)  # from the middle of town
		return
	_posed = asset
	var who := asset.trim_prefix("person_") if asset.begins_with("person_") else asset.get_slice("_", 1)
	if asset.begins_with("person_"):
		_person = Person.new()
		_stage.add_child(_person)
		for look in _everyone():
			if look.head == who and (not part.begins_with("torso_") or part == "torso_" + look.torso) and (not part.begins_with("pants_") or part == "pants_" + look.pants):
				_person.build(look)
				break
		_person.drop_trousers(part == "boxers")
		_look_at = Vector3(0, 1.62 if part.begins_with("head_") else (1.2 if part.begins_with("torso_") else 0.95), 0)
		_far = 0.9 if part.begins_with("head_") else (1.6 if part.begins_with("torso_") else 2.6)
		return
	var row: Array[Mesh] = []
	if asset.begins_with("cart_"):
		row.append(Props.cart(Props.OWNERS.find(who), Rules.COLORS[Props.OWNERS.find(who)]))
	elif asset.begins_with("dish_"):
		var i := Props.OWNERS.find(who)
		for mesh: Mesh in [Props.mesh("dish:%d" % i), Props.topping(i, 0), Props.topping(i, 1)]:
			Geo.put(_stage, mesh)
		row.append(Props.mesh("dish:%d" % i))
	else:
		for i: int in VARIANTS.get(asset, 1):
			row.append(Props.mesh("%s:%d" % [asset, 1 if asset == "crate" else i]))
	var box := AABB()
	var x := 0.0
	for mesh in row:
		var size := mesh.get_aabb()
		x -= size.position.x
		Geo.put(_stage, mesh, Vector3(x, 0, 0))
		box = AABB(size.position + Vector3(x, 0, 0), size.size) if box.size == Vector3.ZERO else box.merge(AABB(size.position + Vector3(x, 0, 0), size.size))
		x += size.end.x * 1.0 + size.size.x * 0.25
	if asset.begins_with("dish_"):
		_stage.get_child(-1).free()  # the first plate is the one with the toppings
		box = row[0].get_aabb()
	_look_at = box.get_center()
	_far = maxf(box.size.length() * 1.25, 0.3)
	_camera.near = minf(0.05, _far * 0.1)


static func _everyone() -> Array[Dictionary]:
	var everyone: Array[Dictionary] = []
	everyone.assign(Person.CHARS + [Person.INSPECTOR, Person.BOMBER])
	for i in Person.LOOKS:
		everyone.append(Person.customer(i))
	return everyone


static func _who_wears(name: String) -> Dictionary:
	for look: Dictionary in Person.CHARS + [Person.INSPECTOR, Person.BOMBER]:
		if name in ["head_" + look.head, "torso_" + look.torso, "pants_" + look.pants]:
			return look
	return Person.CHARS[0]


## A house front with one of everything on it, facing the camera.
func _house(g: Geo, n: String) -> void:
	var wall := n if n in ["brick", "stone"] or n.begins_with("plaster") else "plaster"
	var pick := func(start: String, usual: String) -> String: return n if n.begins_with(start) else usual
	g.box(wall, Vector3(6, 5.6, 0.4), Vector3(0, 2.8, 0.2), Color(0.95, 0.88, 0.75), 0.32)
	g.box("roof", Vector3(6.6, 0.12, 1.4), Vector3(0, 5.9, 0.1), Color.WHITE, 0.45, Vector3(-0.5, 0, 0))
	for x: float in [-1.8, 0.2, 2.0]:
		g.box(pick.call("window_", "window_green"), Vector3(1.4, 1.5, 0.1), Vector3(x, 4.3, -0.03), Color.WHITE, 0.0)
	g.box(pick.call("door_", "door_wood"), Vector3(1.15, 2.3, 0.1), Vector3(0.2, 1.15, -0.03), Color.WHITE, 0.0)
	g.box("shutter" if n == "shutter" else "shopfront", Vector3(2.0, 2.3, 0.1), Vector3(-1.8, 1.15, -0.03), Color.WHITE, 0.0)
	g.box(pick.call("sign_shop", "sign_shop0"), Vector3(2.2, 0.5, 0.1), Vector3(-1.8, 2.9, -0.05), Color.WHITE, 0.0)
	g.box(pick.call("poster", "poster0"), Vector3(0.75, 1.1, 0.04), Vector3(1.9, 1.6, -0.02), Color.WHITE, 0.0)
	_look_at = Vector3(0, 2.6, 0)
	_far = 8.0
	_angle.x = 0.25
	if n.begins_with("poster") or n.begins_with("sign_shop") or n.begins_with("door_") or n in ["shopfront", "shutter"]:
		_look_at = Vector3(1.9 if n.begins_with("poster") else (0.2 if n.begins_with("door_") else -1.8), 1.7, 0)
		_far = 4.0


func _on_preview(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		_angle.x -= event.relative.x * 0.01
		_angle.y = clampf(_angle.y + event.relative.y * 0.01, -0.4, 1.4)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_far = clampf(_far * (0.92 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.08), 0.15, 60.0)
	elif event is InputEventPanGesture:
		_far = clampf(_far * (1.0 + event.delta.y * 0.03), 0.15, 60.0)


## Where the texture sits in the flat view.
func _frame() -> Rect2:
	var size := Art.original(texture_name).get_size()
	var k := minf((_canvas.size.x - 20) / size.x, (_canvas.size.y - 20) / size.y)
	if _tiled.button_pressed:
		k /= 2.4
	return Rect2((_canvas.size - size * k) / 2, size * k)


func _draw_canvas() -> void:
	if _live == null:
		return
	var f := _frame()
	_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), Color(0.09, 0.085, 0.08))
	var around := 1 if _tiled.button_pressed else 0
	for x in range(-around, around + 1):
		for y in range(-around, around + 1):
			var r := Rect2(f.position + f.size * Vector2(x, y), f.size)
			_canvas.draw_rect(r, Color(0.35, 0.2, 0.35))  # shows where it is see-through
			_canvas.draw_texture_rect(_live, r, false)
	if around:
		return
	_canvas.draw_rect(f, Color(1, 1, 1, 0.4), false, 1)
	var front := _front()
	if front.size != Vector2.ONE:
		var r := Rect2(f.position + front.position * f.size, front.size * f.size)
		_canvas.draw_rect(r, Color(1.0, 0.8, 0.3, 0.8), false, 2)
		_canvas.draw_string(get_theme_default_font(), r.position + Vector2(5, 17), "FRONT", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.8, 0.3))
	var mid := f.position + f.size * (Vector2(0.5, 0.5) + Vector2(recipe.x, recipe.y))
	_canvas.draw_set_transform(mid, deg_to_rad(recipe.turn))
	var shown := SkinMixer.shown_size(recipe, Art.original(texture_name).get_size(), picture.get_size()) * (f.size.x / Art.original(texture_name).get_width())
	_canvas.draw_rect(Rect2(-shown / 2, shown), Color(0.4, 0.8, 1.0, 0.7), false, 1)
	_canvas.draw_set_transform(Vector2.ZERO)


func _on_canvas(event: InputEvent) -> void:
	var step := 0.0
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_remember("drag")
		var f := _frame()
		recipe.x += event.relative.x / f.size.x
		recipe.y += event.relative.y / f.size.y
		_changed()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP: step = 1.0
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN: step = -1.0
	elif event is InputEventPanGesture: step = -event.delta.y * 0.5
	elif event is InputEventMagnifyGesture: step = (event.factor - 1.0) * 20.0
	if step != 0.0:
		(_controls.zoom as HSlider).value *= pow(1.05, step)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed:
		return
	if event.is_command_or_control_pressed():
		match event.keycode:
			KEY_Z: undo()
			KEY_V: paste()
			KEY_S: save()
