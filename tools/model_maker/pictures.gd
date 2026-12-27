extends RefCounted
## Cuts flat pictures out of photos and lays them all out on one sheet.

const GAP := 5  # pixels of padding around each, so that they do not run into each other from a distance

var sheet: Image
var notes: Array[String] = []
var _list := {}  # name -> {image, detail}
var _spots := {}  # name -> Rect2 on the sheet, 0 to 1
var _photos := {}


## `orientation` is what the camera wrote down about which way up it was held.
static func open(path: String, orientation := 1) -> Image:
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	match orientation:
		2: img.flip_x()
		3: img.rotate_180()
		4: img.flip_y()
		5: img.rotate_90(CLOCKWISE); img.flip_x()
		6: img.rotate_90(CLOCKWISE)
		7: img.rotate_90(COUNTERCLOCKWISE); img.flip_x()
		8: img.rotate_90(COUNTERCLOCKWISE)
	var most := maxi(img.get_width(), img.get_height())
	if most > 2400:
		img.resize(img.get_width() * 2400 / most, img.get_height() * 2400 / most, Image.INTERPOLATE_LANCZOS)
	return img


func add_image(name: String, img: Image, detail := 1.0) -> void:
	_list[name] = {"image": img, "detail": detail}


## {name, file, orientation, corners, detail, flatten, brightness} or {name, color}
func add(about: Dictionary) -> void:
	var name := str(about.get("name", ""))
	if about.has("color"):
		add_image(name, _plain(Color.from_string(str(about.color), Color.GRAY)), 0.0)
		return
	var file := str(about.get("file", ""))
	if not _photos.has(file):
		_photos[file] = open(file, int(about.get("orientation", 1)))
	if _photos[file] == null:
		notes.append("Could not open the photo for \"%s\"." % name)
		return
	var img := cut(_photos[file], about.get("corners", [[0, 0], [1, 0], [1, 1], [0, 1]]))
	_even_out(img, clampf(float(about.get("flatten", 0.0)), 0.0, 1.0), float(about.get("brightness", 1.0)))
	add_image(name, img, float(about.get("detail", 1.0)))


static func _plain(c: Color) -> Image:
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	img.fill(c)
	return img


## Straightens a four-cornered piece of a photo. Corners go top-left, top-right, bottom-right, bottom-left, from 0 to 1.
static func cut(photo: Image, corners: Array) -> Image:
	var full := Vector2(photo.get_size())
	var q: Array[Vector2] = []
	for c: Array in corners:
		q.append(Vector2(clampf(c[0], 0, 1), clampf(c[1], 0, 1)) * full)
	var wide := maxf(q[0].distance_to(q[1]), q[3].distance_to(q[2]))
	var tall := maxf(q[0].distance_to(q[3]), q[1].distance_to(q[2]))
	var shrink := minf(1.0, 512.0 / maxf(maxf(wide, tall), 1.0))
	var w := maxi(roundi(wide * shrink), 4)
	var h := maxi(roundi(tall * shrink), 4)
	var from := photo
	if shrink < 0.75:  # shrink first, or fine texture turns to noise
		from = photo.duplicate()
		from.resize(maxi(roundi(full.x * shrink), 1), maxi(roundi(full.y * shrink), 1), Image.INTERPOLATE_LANCZOS)
		for i in 4:
			q[i] *= shrink
	# From a unit square to the four corners, with perspective.
	var s := q[0] - q[1] + q[2] - q[3]
	var d1 := q[1] - q[2]
	var d2 := q[3] - q[2]
	var det := d1.cross(d2)
	var g := s.cross(d2) / det if absf(det) > 0.0001 else 0.0
	var k := d1.cross(s) / det if absf(det) > 0.0001 else 0.0
	var a := q[1] - q[0] + q[1] * g
	var b := q[3] - q[0] + q[3] * k
	var out := Image.create(w, h, false, Image.FORMAT_RGB8)
	var last := from.get_size() - Vector2i.ONE
	for y in h:
		for x in w:
			var u := (x + 0.5) / w
			var v := (y + 0.5) / h
			var p := (a * u + b * v + q[0]) / (g * u + k * v + 1.0) - Vector2(0.5, 0.5)
			p = p.clamp(Vector2.ZERO, Vector2(last))
			var c := Vector2i(p)
			var r := Vector2i(mini(c.x + 1, last.x), mini(c.y + 1, last.y))
			var f := p - Vector2(c)
			out.set_pixel(x, y, from.get_pixel(c.x, c.y).lerp(from.get_pixel(r.x, c.y), f.x).lerp(from.get_pixel(c.x, r.y).lerp(from.get_pixel(r.x, r.y), f.x), f.y))
	return out


## The game adds its own light, so shadows and glare that are already in the photo get in the way.
static func _even_out(img: Image, amount: float, brightness: float) -> void:
	if amount <= 0.0 and is_equal_approx(brightness, 1.0):
		return
	var soft: Image = img.duplicate()
	soft.resize(6, 6, Image.INTERPOLATE_LANCZOS)
	var mean := 0.0
	for y in 6:
		for x in 6:
			mean += soft.get_pixel(x, y).get_luminance() / 36.0
	soft.resize(img.get_width(), img.get_height(), Image.INTERPOLATE_CUBIC)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var by := brightness * lerpf(1.0, clampf(mean / maxf(soft.get_pixel(x, y).get_luminance(), 0.02), 0.4, 2.5), amount)
			img.set_pixel(x, y, Color(c.r * by, c.g * by, c.b * by).clamp())


func has(name: String) -> bool:
	return _list.has(name)


## Fits everything on one square sheet, as large as it will go.
func lay_out(side: int) -> void:
	var names := _list.keys()
	var big := 4.0
	while big > 0.02:
		var sizes := {}
		for name: String in names:
			var img: Image = _list[name].image
			var by: float = big * _list[name].detail
			sizes[name] = Vector2i(8, 8) if by <= 0.0 else Vector2i(clampi(roundi(img.get_width() * by), 4, side), clampi(roundi(img.get_height() * by), 4, side))
		names.sort_custom(func(a: String, b: String) -> bool: return sizes[a].y > sizes[b].y)
		var spots := {}
		var pen := Vector2i.ZERO
		var row := 0
		var fits := true
		for name: String in names:
			var need: Vector2i = sizes[name] + Vector2i.ONE * GAP * 2
			if pen.x + need.x > side:
				pen = Vector2i(0, pen.y + row)
				row = 0
			if need.x > side or pen.y + need.y > side:
				fits = false
				break
			spots[name] = Rect2i(pen + Vector2i.ONE * GAP, sizes[name])
			pen.x += need.x
			row = maxi(row, need.y)
		if fits:
			_paint(side, spots)
			return
		big *= 0.96
	notes.append("Too many pictures to fit on one sheet. Use fewer, or lower their detail.")
	_paint(side, {})


func _paint(side: int, spots: Dictionary) -> void:
	sheet = Image.create(side, side, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.4, 0.4, 0.4))
	for name: String in spots:
		var r: Rect2i = spots[name]
		var img: Image = _list[name].image.duplicate()
		img.convert(Image.FORMAT_RGB8)
		img.resize(r.size.x, r.size.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, r.size), r.position)
		for i in range(1, GAP + 1):  # smear the edges outwards
			sheet.blit_rect(sheet, Rect2i(r.position.x, r.position.y, r.size.x, 1), r.position - Vector2i(0, i))
			sheet.blit_rect(sheet, Rect2i(r.position.x, r.end.y - 1, r.size.x, 1), Vector2i(r.position.x, r.end.y - 1 + i))
		for i in range(1, GAP + 1):
			sheet.blit_rect(sheet, Rect2i(r.position.x, r.position.y - GAP, 1, r.size.y + GAP * 2), Vector2i(r.position.x - i, r.position.y - GAP))
			sheet.blit_rect(sheet, Rect2i(r.end.x - 1, r.position.y - GAP, 1, r.size.y + GAP * 2), Vector2i(r.end.x - 1 + i, r.position.y - GAP))
		_spots[name] = Rect2((Vector2(r.position) + Vector2(0.5, 0.5)) / side, (Vector2(r.size) - Vector2.ONE) / side)


## Where a spot on one of the pictures ended up on the sheet.
func place(name: String, uv: Vector2) -> Vector2:
	var r: Rect2 = _spots.get(name, Rect2(0, 0, 0.001, 0.001))
	return r.position + uv.clamp(Vector2.ZERO, Vector2.ONE) * r.size
