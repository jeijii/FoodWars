extends Node
## Drives the skin editor: godot --path . res://tests/skins_test.tscn -- <folder>. Skins go to that folder, not to yours.

var out := ""
var failed := false
var ed: Node


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	Art.skins_at = out.path_join("skins_test")
	for folder: String in [Art.skins_at, Art.skins_at.path_join("sources")]:  # what the last run left
		if DirAccess.dir_exists_absolute(folder):
			for file in DirAccess.get_files_at(folder):
				DirAccess.remove_absolute(folder.path_join(file))
	ed = load("res://tools/skin_editor/skins.tscn").instantiate()
	add_child(ed)
	await _wait(0.6)
	# Stand-in for something off the internet: a big photo-ish gradient on a white background.
	var img := Image.create(900, 600, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	for x in range(200, 700):
		for y in range(50, 550):
			img.set_pixel(x, y, Color(x / 900.0, y / 600.0, 0.2 + 0.5 * float((x / 50 + y / 50) % 2)))
	var file := out.path_join("found_online.jpg")
	img.save_jpg(file, 0.9)

	await ed.select("head_frank")
	_check("starts from the game's own texture", _same(ed._baked, Art.original("head_frank").get_image(), 0.03))
	ed.load_picture(file)
	await _wait(0.3)
	_check("a face goes on the front", absf(ed.recipe.x) < 0.01 and ed.recipe.zoom < 1.0)
	_check("the back of the head is left alone", _near(ed._baked, Art.original("head_frank").get_image(), 0.05, 0.5))
	await _shot("face")
	await ed.save()
	_check("saved", Art.has_skin("head_frank"))

	await ed.select("brick")
	ed.load_picture(file)
	await _wait(0.2)
	ed._controls.detail.select(4)
	ed._set_value(4, "detail")
	await _wait(0.2)
	_check("lower resolution makes square pixels", _colors(ed._baked) <= 32 * 32 and _colors(ed._baked) > 50)
	await _shot("brick_low")
	ed._set_value(4.0, "colors")
	await _wait(0.2)
	_check("fewer shades", _colors(ed._baked) <= 64)
	ed.undo()
	await _wait(0.2)
	_check("undo takes back one step", ed.recipe.colors == 0 and ed.recipe.detail == 4 and ed.picture_is_ours)
	ed.recipe = ed._fresh()
	ed.place("fill")
	ed.recipe.zoom = 1.9
	ed.recipe.x = 0.03
	ed.recipe.y = 0.03
	ed._changed()
	await _wait(0.2)
	var before := _join(ed._baked)
	ed._set_value(0.5, "seamless")
	await _wait(0.2)
	_check("joins disappear (%.3f to %.3f)" % [before, _join(ed._baked)], _join(ed._baked) < maxf(before * 0.25, 0.02))
	ed._set_value(true, "key")
	ed._set_value("ffffff", "key_color")
	ed._set_value(0.0, "seamless")
	ed.place("fit")
	await _wait(0.2)
	_check("the white background can be removed", _near(ed._baked, Art.original("brick").get_image(), 0.03, 0.5))
	ed._tiled.button_pressed = true
	await _shot("brick_key")
	ed._tiled.button_pressed = false
	ed.copy_skin()

	await ed.select("window_green")
	_check("leaving a texture saves it", Art.has_skin("brick"))
	ed.paste_skin()
	await _wait(0.2)
	_check("copied to another texture, which keeps its shape", _same_alpha(ed._baked, Art.original("window_green").get_image()))
	await _shot("window")
	for name: String in ["torso_frank", "sign_naan", "metal", "food", "cobble", "icon_happy", "sign_truck", "leaf", "trash", "boxers", "poster1", "truck.sign_truck", "car.metal", "house.plaster", "person_woman_05.body_woman_05", "cart_raj.wood", "tree.leaf", "fountain.stone", "pistol.metal", "dish_lee.food", "lamp_post.metal", "giblet.food", "trash_bin.corrugated"]:
		await ed.select(name)
		await _wait(0.12)
		await _shot("p_" + name)
	await ed.select("brick")
	_check("the picture and settings come back", ed.picture_is_ours and ed.picture.get_size() == Vector2(900, 600) and ed.recipe.key)

	# Every asset can be skinned, and each has a picture and a place to be seen.
	var listed := 0
	var known := {}
	for group: int in ed.ASSETS.size() + ed.GROUPS.size():
		for name: String in ed.textures(group):
			listed += 1
			known[name] = true
	for asset: String in ed._parts:
		for part: String in ed._parts[asset]:
			if not known.has(asset + "." + part):
				_check("%s.%s is in the list" % [asset, part], false)
	_check("lists every asset (%d parts, %d assets)" % [listed, ed._parts.size()], ed._parts.size() > 50 and listed > 250)
	await ed.select("truck.metal")
	ed.load_picture(file)
	await _wait(0.2)
	await _shot("truck_only")
	await ed.save()
	_check("one asset on its own", Art.has_skin("truck.metal") and not Art.has_skin("metal"))
	await ed.select("car.metal")
	_check("the others keep theirs", _same(ed._baked, Art.original("metal").get_image(), 0.03))
	await ed.select("house.brick")
	_check("an asset without a skin of its own shows the shared one", _same(ed._baked, ed.picture.get_image(), 0.05) and not _same(ed._baked, Art.original("brick").get_image(), 0.02))

	await ed.select("window_green")
	_check("there is a skin to remove", Art.has_skin("window_green"))
	await ed.remove()
	_check("removing brings the original back", not Art.has_skin("window_green") and _same(ed._baked, Art.original("window_green").get_image(), 0.02))

	var skinned: Image = Image.load_from_file(Art.skins().path_join("brick.png"))
	ed.free()
	_check("the game uses the skin", _same((Art.tex("brick") as ImageTexture).get_image(), skinned, 0.01) and Art.mat("brick").get_shader_parameter("plain") == 1.0)
	_check("and its own texture otherwise", Art.tex("plaster") == Art.original("plaster"))
	var page := func(name: String) -> Image: return (Art.everything().get_shader_parameter("pages") as Texture2DArray).get_layer_data(Art.page(name))
	_check("the truck is skinned in the game, cars are not", Art.page("truck.metal") != Art.page("car.metal") and Art.page("car.metal") == Art.page("metal"))
	_check("with the right picture", _same(page.call("brick"), skinned, 0.01) and _same(page.call("metal"), Art.original("metal").get_image(), 0.01))
	Art.skins_at = out.path_join("no_skins")
	Art.forget()
	_check("without skins everything is as it was", _same(page.call("brick"), Art.original("brick").get_image(), 0.01) and Art.page("truck.metal") == Art.page("metal"))
	var tree := get_tree()
	var game: Node = load("res://main.tscn").instantiate()
	Online.wanted = false
	add_child(game)
	await _wait(1.0)
	_check("nothing about skins on the title screen", game.menu.find_children("*", "Button", true, false).all(func(b: Button) -> bool: return not "SKIN" in b.text))
	await _shot("title")
	tree.quit(1 if failed else 0)


func _far_apart(a: Color, b: Color) -> float:
	return (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)) / 3.0


func _same(a: Image, b: Image, by: float) -> bool:
	if b.is_compressed():
		b.decompress()
	var sum := 0.0
	for i in 400:
		var p := Vector2i(randi() % a.get_width(), randi() % a.get_height())
		sum += _far_apart(a.get_pixelv(p), b.get_pixelv(p))
	return a.get_size() == b.get_size() and sum / 400.0 < by


## The same in one small area.
func _near(a: Image, b: Image, u: float, v: float) -> bool:
	if b.is_compressed():
		b.decompress()
	var p := Vector2i(int(u * a.get_width()), int(v * a.get_height()))
	return _far_apart(a.get_pixelv(p), b.get_pixelv(p)) < 0.05


func _same_alpha(a: Image, b: Image) -> bool:
	if b.is_compressed():
		b.decompress()
	for i in 300:
		var p := Vector2i(randi() % a.get_width(), randi() % a.get_height())
		if absf(a.get_pixelv(p).a - b.get_pixelv(p).a) > 0.05:
			return false
	return true


func _colors(img: Image) -> int:
	var seen := {}
	for x in range(0, img.get_width(), 4):
		for y in range(0, img.get_height(), 4):
			seen[img.get_pixel(x, y).to_rgba32()] = true
	return seen.size()


func _join(img: Image) -> float:
	var sum := 0.0
	for i in 128:
		var t := i * 4
		sum += _far_apart(img.get_pixel(0, t), img.get_pixel(511, t)) + _far_apart(img.get_pixel(t, 0), img.get_pixel(t, 511))
	return sum / 256.0


func _check(what: String, ok: bool) -> void:
	failed = failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/k_%s.png" % [out, name])
