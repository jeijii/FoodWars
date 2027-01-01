extends Node
## Does one job for server.py and quits: godot --path . res://tools/model_maker/maker.tscn -- <job.json>
## The job says what to do; the answer goes to the file named in it as "answer".

const Shapes := preload("shapes.gd")
const Pictures := preload("pictures.gd")
const SIDE := 512  # the sheet of pictures, the same size as the customers have
const VIEW := Vector2i(560, 460)
const MANY := 2500  # triangles; customers have about 1,600
const ROOM := {"trash_bin": AABB(Vector3(-0.88, 0, -0.56), Vector3(1.76, 1.6, 1.12))}  # where something solid is smaller than it looks
## Everything that can be replaced, and what it is.
const ASSETS := {"trash_bin": "the big street bin you dig in", "bench": "street bench", "planter": "stone planter with leaves", "lamp_post": "street lamp", "tree": "palm tree",
	"truck": "the food truck, front to -Z", "car": "parked cars", "plane": "the giant flying hot dog, front to -Z",
	"crate": "crate of ingredients (or crate_1 scraps, crate_2 mystery meat, crate_3 fresh)", "storage": "bigger storage power-up", "fast": "chilli power-up", "price": "price power-up coin",
	"sausage": "raw sausage on the grill and in the tub", "noodles": "noodles in the pot", "dough": "naan dough", "tortilla": "tortilla on the griddle and in the tub", "ball": "ball of raw food in the tub",
	"dish_frank": "finished hot dog", "dish_lee": "finished noodle bowl", "dish_raj": "finished naan", "dish_tito": "finished taco",
	"bottle_0": "ketchup bottle", "bottle_1": "mustard bottle", "bowl_0": "bowl of scallions", "bowl_1": "bowl of eggs", "bowl_2": "bowl of curry", "bowl_3": "bowl of chutney", "bowl_4": "bowl of salsa", "bowl_5": "bowl of limes",
	"tongs": "Frank's tool, points to -Z", "ladle": "Lee's tool, points to -Z", "peel": "Raj's tool, points to -Z", "knife": "Tito's tool, points to -Z", "sauce": "the bottle Tito shakes",
	"pistol": "gun, points to -Z", "rocket": "rocket launcher, points to -Z", "shell": "flying rocket, points to -Z", "mine": "land mine", "bomb": "the bomber's bomb", "clipboard": "the inspector's clipboard"}

var _job := {}
var _said: Array[String] = []
var _images: Array[String] = []


func _ready() -> void:
	_job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	Art.packed = false
	var fine: bool = await call("_do_" + str(_job["do"]))
	var f := FileAccess.open(_job.answer, FileAccess.WRITE)
	f.store_string(JSON.stringify({"ok": fine, "text": "\n".join(_said), "images": _images}))
	f.close()
	get_tree().quit()


func _fail(why: String) -> bool:
	_said.append(why)
	return false


static func _folder(name: String) -> String:
	return ProjectSettings.globalize_path("res://models/" + name)


static func _original(asset: String) -> Geo:
	Geo.ignore_made = true
	var g := _model(asset)
	Geo.ignore_made = false
	return g


static func _model(asset: String) -> Geo:
	match asset:
		"trash_bin": return Town.dumpster_model()
		"bench": return Town.bench_model()
		"planter": return Town.planter_model()
		"lamp_post": return Town.lamp_post_model()
		"tree": return Town.tree_model(1.0)
		"crate": return Props.model("crate:1")
		"car": return Props.model("car:0")
	if asset.begins_with("dish_"):
		return Props.model("dish:%d" % Props.OWNERS.find(asset.trim_prefix("dish_")))
	var cut := asset.rfind("_")
	return Props.model(asset.left(cut) + ":" + asset.substr(cut + 1) if cut > 0 else asset)


static func _known(asset: String) -> bool:
	return ASSETS.has(asset) or asset in ["crate_1", "crate_2", "crate_3"]


static func _size(v: Vector3) -> String:
	return "%.2f wide, %.2f tall, %.2f deep" % [v.x, v.y, v.z]


# --- Jobs ----------------------------------------------------------------

func _do_list() -> bool:
	for asset: String in ASSETS:
		var made := FileAccess.file_exists("res://assets/models/%s.res" % asset)
		_said.append("%s: %s. %s m%s" % [asset, ASSETS[asset], _size(_original(asset).bounds().size), "   << REPLACED with your own model" if made else ""])
	return true


func _do_show() -> bool:
	if not _known(_job.asset):
		return _fail("There is no asset called %s. See list_assets." % _job.asset)
	var g := _original(_job.asset) if _job.get("original", false) else _model(_job.asset)
	var mesh := g.build()
	var count := 0
	for i in mesh.get_surface_count():
		count += (mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	_said.append("%s: %s m, %d triangles. Seen from the front (-Z)." % [_job.asset, _size(mesh.get_aabb().size), count])
	await _portrait(mesh, null, true)
	return true


## A photo, turned the right way up, with a grid to read positions from.
func _do_photo() -> bool:
	var img := Pictures.open(_job.file, int(_job.get("orientation", 1)))
	if img == null:
		return _fail("Could not open that photo.")
	var area: Array = _job.get("area", [0, 0, 1, 1])
	var from := Vector2(clampf(area[0], 0, 0.99), clampf(area[1], 0, 0.99))
	var to := Vector2(clampf(area[2], from.x + 0.01, 1), clampf(area[3], from.y + 0.01, 1))
	var full := Vector2(img.get_size())
	img = img.get_region(Rect2i(from * full, (to - from) * full))
	var by := 1200.0 / maxf(img.get_width(), img.get_height())
	img.resize(maxi(int(img.get_width() * by), 1), maxi(int(img.get_height() * by), 1), Image.INTERPOLATE_LANCZOS)
	var view := SubViewport.new()
	view.size = img.get_size()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var back := TextureRect.new()
	back.texture = ImageTexture.create_from_image(img)
	view.add_child(back)
	if _job.get("grid", true):
		var span := to - from
		var step := 0.1 if maxf(span.x, span.y) > 0.55 else (0.05 if maxf(span.x, span.y) > 0.25 else 0.02)
		for axis in 2:
			var at := ceilf(from[axis] / step) * step
			while at < to[axis]:
				var spot := (at - from[axis]) / span[axis] * img.get_size()[axis]
				var line := ColorRect.new()
				line.color = Color(1, 1, 0, 0.55)
				line.position = Vector2(spot, 0) if axis == 0 else Vector2(0, spot)
				line.size = Vector2(1, img.get_height()) if axis == 0 else Vector2(img.get_width(), 1)
				view.add_child(line)
				var label := Label.new()
				label.text = "%.2f" % at
				label.add_theme_font_size_override("font_size", 17)
				label.add_theme_color_override("font_color", Color.YELLOW)
				label.add_theme_color_override("font_outline_color", Color.BLACK)
				label.add_theme_constant_override("outline_size", 6)
				label.position = Vector2(spot + 2, 0) if axis == 0 else Vector2(2, spot)
				view.add_child(label)
				at += step
	await _keep(view, "photo")
	_said.append("%d x %d pixels, upright. Positions run from 0 to 1, left to right and top to bottom, over the whole photo." % [full.x, full.y])
	return true


func _do_build() -> bool:
	var recipe: Dictionary = _job.recipe
	var pictures := Pictures.new()
	for about: Dictionary in recipe.get("pictures", []):
		pictures.add(about)
	var shapes := Shapes.new()
	shapes.build(recipe.get("parts", []))
	if shapes.points.is_empty():
		return _fail("Nothing came out.\n" + "\n".join(shapes.notes + pictures.notes))
	for patch in shapes.patches:
		if pictures.has(patch):
			continue
		if not patch.begins_with("#"):
			pictures.notes.append("There is no picture called \"%s\", so that part is pink." % patch)
		pictures.add({"name": patch, "color": patch if patch.begins_with("#") else "#ff00ff"})
	pictures.lay_out(SIDE)
	_said.append_array(shapes.notes)
	_said.append_array(pictures.notes)
	var uvs := PackedVector2Array()
	for i in shapes.points.size():
		uvs.append(pictures.place(shapes.patches[i / 3], shapes.uvs[i]))
	return await _finish(PackedVector3Array(shapes.points), PackedVector3Array(shapes.normals), uvs, pictures.sheet, float(recipe.get("shine", 0.0)))


## A model from somewhere else: a scan, Blender, or a download.
func _do_import() -> bool:
	var root: Node3D
	var surfaces: Array = []  # [points, normals, uvs, picture or colour]
	var file: String = _job.file
	if file.get_extension().to_lower() == "obj":
		surfaces = _read_obj(file)
	else:
		var state := GLTFState.new()
		var doc := GLTFDocument.new()
		if doc.append_from_file(file, state) != OK:
			return _fail("Could not read that file.")
		root = doc.generate_scene(state)
		for node: Node in [root] + root.find_children("*", "", true, false):
			var mesh: Mesh = node.mesh.get_mesh() if node is ImporterMeshInstance3D else (node.mesh if node is MeshInstance3D else null)
			if mesh == null:
				continue
			var place := Transform3D.IDENTITY
			var up := node
			while up is Node3D:
				place = (up as Node3D).transform * place
				up = up.get_parent()
			for i in mesh.get_surface_count():
				var a := mesh.surface_get_arrays(i)
				var index: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size()))
				var m := mesh.surface_get_material(i) as BaseMaterial3D
				if m == null and node is MeshInstance3D:
					m = node.get_active_material(i) as BaseMaterial3D
				var img: Image = m.albedo_texture.get_image() if m and m.albedo_texture else Pictures._plain(m.albedo_color if m else Color.GRAY)
				surfaces.append([place * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array), a[Mesh.ARRAY_TEX_UV], index, img])
		root.free()
	if surfaces.is_empty():
		return _fail("There are no models in that file.")
	var total := 0
	for s: Array in surfaces:
		total += s[2].size() / 3
	var want := int(_job.get("triangles", 1500))
	var pictures := Pictures.new()
	for i in surfaces.size():
		var img: Image = surfaces[i][3]
		if img.is_compressed():
			img.decompress()
		pictures.add_image(str(i), img, 0.0 if img.get_width() <= 8 else sqrt(float(surfaces[i][2].size()) / 3.0 / total))
	pictures.lay_out(SIDE)
	var shapes := Shapes.new()
	var uvs := PackedVector2Array()
	for i in surfaces.size():
		var s: Array = surfaces[i]
		var index: PackedInt32Array = s[2]
		if total > want:
			var fewer := SurfaceTool.new()
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = s[0]
			a[Mesh.ARRAY_INDEX] = index
			if s[1]:
				a[Mesh.ARRAY_TEX_UV] = s[1]
			var whole := ArrayMesh.new()
			whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			index = _thin_out(whole, maxi(int(float(index.size()) / total * want / 3.0) * 3, 12))
		for t in range(0, index.size(), 3):  # these files go clockwise by the time Godot has read them
			for k: int in [0, 2, 1]:
				shapes.points.append(s[0][index[t + k]])
				shapes.normals.append(Vector3.ZERO)
				uvs.append(pictures.place(str(i), (s[1][index[t + k]] as Vector2).posmod(1.0001) if s[1] else Vector2(0.5, 0.5)))
	shapes._smooth(0, deg_to_rad(50.0))
	var size := AABB(shapes.points[0], Vector3.ZERO)
	for p in shapes.points:
		size = size.expand(p)
	_said.append("Read %d triangles, kept %d." % [total, shapes.points.size() / 3])
	return await _finish(PackedVector3Array(shapes.points), PackedVector3Array(shapes.normals), uvs, pictures.sheet, float(_job.get("shine", 0.0)))


## Leaves out the triangles that matter least.
static func _thin_out(mesh: ArrayMesh, indices: int) -> PackedInt32Array:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0))
	im.generate_lods(60.0, -1.0, [])
	var best: PackedInt32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	for i in im.get_surface_lod_count(0):
		var fewer := im.get_surface_lod_indices(0, i)
		if absi(fewer.size() - indices) < absi(best.size() - indices):
			best = fewer
	return best


static func _read_obj(file: String) -> Array:
	var points := PackedVector3Array()
	var spots := PackedVector2Array()
	var pictures := {}
	var groups := {}
	var group := ""
	for line in FileAccess.get_file_as_string(file).split("\n"):
		var w := line.strip_edges().split(" ", false)
		if w.is_empty():
			continue
		match w[0]:
			"v": points.append(Vector3(float(w[1]), float(w[2]), float(w[3])))
			"vt": spots.append(Vector2(float(w[1]), 1.0 - float(w[2])))
			"usemtl": group = w[1]
			"mtllib":
				var called := ""
				for l in FileAccess.get_file_as_string(file.get_base_dir().path_join(line.strip_edges().substr(7))).split("\n"):
					var m := l.strip_edges().split(" ", false)
					if m.size() > 1 and m[0] == "newmtl":
						called = m[1]
					elif m.size() > 3 and m[0] == "Kd" and not pictures.has(called):
						pictures[called] = Pictures._plain(Color(float(m[1]), float(m[2]), float(m[3])))
					elif m.size() > 1 and m[0] == "map_Kd":
						var img := Image.load_from_file(file.get_base_dir().path_join(m[-1]))
						if img:
							pictures[called] = img
			"f":
				if not groups.has(group):
					groups[group] = [PackedVector3Array(), PackedVector2Array(), PackedInt32Array(), {}]
				var g: Array = groups[group]
				var face: Array[int] = []
				for corner in w.slice(1):
					if not g[3].has(corner):
						var n := corner.split("/")
						g[3][corner] = g[0].size()
						g[0].append(points[int(n[0]) - 1 if int(n[0]) > 0 else points.size() + int(n[0])])
						g[1].append(spots[int(n[1]) - 1 if int(n[1]) > 0 else spots.size() + int(n[1])] if n.size() > 1 and n[1] else Vector2(0.5, 0.5))
					face.append(g[3][corner])
				for k in range(1, face.size() - 1):  # clockwise, like Godot
					g[2].append_array(PackedInt32Array([face[0], face[k + 1], face[k]]))
	return groups.keys().map(func(k: String) -> Array: return [groups[k][0], groups[k][1], groups[k][2], pictures.get(k, Pictures._plain(Color.GRAY))])


## Centres the model on the ground, saves it and takes its picture.
func _finish(points: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, sheet: Image, shine: float) -> bool:
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	var shift := -Vector3(box.get_center().x, box.position.y, box.get_center().z)
	for i in points.size():
		points[i] += shift
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, points.size(), 3):
		for k: int in [0, 2, 1]:  # Godot goes clockwise
			st.set_normal(normals[t + k])
			st.set_uv(uvs[t + k])
			st.add_vertex(points[t + k])
	st.index()
	var mesh := st.commit()
	mesh.set_meta("shine", shine)
	var folder := _folder(_job.name)
	DirAccess.make_dir_recursive_absolute(folder)
	ResourceSaver.save(mesh, folder.path_join("model.res"), ResourceSaver.FLAG_COMPRESS)
	sheet.save_png(folder.path_join("picture.png"))
	_export(mesh, sheet, folder.path_join("model.glb"))
	var count := points.size() / 3
	_said.append("%s: %s m, %d triangles%s." % [_job.name, _size(box.size), count, ". That is a lot: customers have about 1,600" if count > MANY else ""])
	await _portrait(mesh, sheet, false)
	return true


## For Blender, or anything else.
func _export(mesh: ArrayMesh, sheet: Image, file: String) -> void:
	var copy: ArrayMesh = mesh.duplicate()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(sheet)
	m.roughness = 0.9
	copy.surface_set_material(0, m)
	var node := MeshInstance3D.new()
	node.name = str(_job.name)
	node.mesh = copy
	var state := GLTFState.new()
	var doc := GLTFDocument.new()
	doc.append_from_scene(node, state)
	doc.write_to_filesystem(state, file)
	node.free()


## Fits a finished model into the place of an asset, the same size and on the same spot.
func _do_install() -> bool:
	if not _known(_job.asset):
		return _fail("There is no asset called %s. See list_assets." % _job.asset)
	var from := _folder(_job.name)
	if not FileAccess.file_exists(from.path_join("model.res")):
		return _fail("There is no model called %s yet." % _job.name)
	var mesh: ArrayMesh = load(from.path_join("model.res"))
	var old: AABB = ROOM.get(_job.asset, _original(_job.asset).bounds())
	# The front of a recipe is +Z and the front of things in the game is -Z.
	var turn := Basis.from_euler(Shapes.vec(_job.get("turn")) * PI / 180.0) * Basis(Vector3.UP, PI)
	var box := Transform3D(turn, Vector3.ZERO) * mesh.get_aabb()
	var room := old.size / box.size.max(Vector3.ONE * 0.0001)
	var by := room if _job.get("stretch", false) else Vector3.ONE * minf(room.x, minf(room.y, room.z))
	by *= float(_job.get("scale", 1.0))
	var size := box.size * by
	var shift := Vector3(old.get_center().x, old.position.y + size.y / 2.0, old.get_center().z) - box.get_center() * by
	var place := Transform3D(Basis.from_scale(by) * turn, shift)
	var a := mesh.surface_get_arrays(0)
	var tilt := place.basis.inverse().transposed()
	for i in a[Mesh.ARRAY_VERTEX].size():
		a[Mesh.ARRAY_VERTEX][i] = place * a[Mesh.ARRAY_VERTEX][i]
		a[Mesh.ARRAY_NORMAL][i] = (tilt * a[Mesh.ARRAY_NORMAL][i]).normalized()
	var fitted := ArrayMesh.new()
	fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	fitted.set_meta("shine", mesh.get_meta("shine", 0.0))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/models"))
	ResourceSaver.save(fitted, "res://assets/models/%s.res" % _job.asset, ResourceSaver.FLAG_COMPRESS)
	var sheet := Image.load_from_file(from.path_join("picture.png"))
	sheet.save_webp("res://assets/textures/model_%s.webp" % _job.asset, true, 0.92)
	_said.append("%s is now %s in the game: %s m, where the old one was %s m." % [_job.name, _job.asset, _size(size), _size(old.size)])
	await _portrait(fitted, sheet, true)
	return true


# --- Pictures ------------------------------------------------------------

## Front, corner, side / back, above, next to a customer. In the light of the game at noon.
func _portrait(mesh: ArrayMesh, sheet: Image, front_is_back: bool) -> void:
	var view := SubViewport.new()
	view.size = VIEW
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.7, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.64, 0.69, 0.8)
	env.ambient_light_energy = 0.76
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.55, 0)
	sun.light_color = Color(1.0, 0.93, 0.78)
	sun.light_energy = 1.18
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	view.add_child(sun)
	var stage := Node3D.new()
	view.add_child(stage)
	if front_is_back:
		stage.rotation.y = PI
	var node := Geo.put(stage, mesh)
	if sheet:
		Art._textures["model_preview"] = ImageTexture.create_from_image(sheet)
		var m := Art.unique("model_preview")
		m.set_shader_parameter("shine", mesh.get_meta("shine", 0.0))
		node.material_override = m
	var box := stage.transform * mesh.get_aabb()
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 60.0
	ground.mesh = plane
	ground.position.y = box.position.y - 0.002
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.5, 0.49, 0.46)
	ground.material_override = grey
	view.add_child(ground)
	var person := Person.new()
	view.add_child(person)
	person.build(Person.customer(4))
	person.rotation.y = PI
	person.hide()
	var camera := Camera3D.new()
	camera.fov = 32.0
	camera.near = 0.01
	view.add_child(camera)
	var mid := box.get_center()
	var far := maxf(box.size.length(), 0.02) * 0.41 / tan(deg_to_rad(15.0))
	sun.directional_shadow_max_distance = far * 3.0
	var all := Image.create(VIEW.x * 3, VIEW.y * 2, false, Image.FORMAT_RGB8)
	var ways: Array[Vector3] = [Vector3(0, 0.12, 1), Vector3(0.75, 0.5, 1), Vector3(1, 0.12, 0), Vector3(-0.3, 0.15, -1), Vector3(0.1, 1.6, 0.6)]
	for i in 6:
		if i < 5:
			camera.position = mid + ways[i].normalized() * far
			camera.look_at(mid)
		else:
			person.show()
			person.position = Vector3(box.position.x - 0.55, box.position.y, mid.z)
			var both := box.merge(AABB(person.position - Vector3(0.3, 0, 0.2), Vector3(0.6, 1.8, 0.4)))
			var away := both.size.length() / 2.0 / tan(deg_to_rad(16.0))
			sun.directional_shadow_max_distance = away * 3.0
			camera.position = both.get_center() + Vector3(0.25, 0.2, 1).normalized() * away
			camera.look_at(both.get_center())
			person.animate(0.0)
		for k in 3:
			await RenderingServer.frame_post_draw
		var shot := view.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		all.blit_rect(shot, Rect2i(Vector2i.ZERO, VIEW), Vector2i(i % 3, i / 3) * VIEW)
	view.queue_free()
	_store(all, "views")
	_said.append("The picture shows, top row: front, front corner, right side. Bottom row: back, above, and next to a customer for size.")
	if sheet:
		_store(sheet, "sheet")
		_said.append("The second picture is the sheet of cut-out pictures it is painted with.")


func _keep(view: SubViewport, name: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	_store(view.get_texture().get_image(), name)
	view.queue_free()


func _store(img: Image, name: String) -> void:
	var file: String = _job.answer.get_basename() + "_" + name + ".jpg"
	var copy: Image = img.duplicate()
	copy.convert(Image.FORMAT_RGB8)
	copy.save_jpg(file, 0.88)
	_images.append(file)
