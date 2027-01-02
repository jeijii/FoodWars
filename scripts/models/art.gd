class_name Art
## A mid-2000s shooter look: full resolution, smooth filtered textures with fine detail up close, and soft shine.

const WORLD := "shader_type spatial;\n" + SURFACE  # one texture, for things that change colour on their own
const PACKED := "shader_type spatial;\n#define PACKED\n" + SURFACE  # all of them, see `everything`
const CROWD := "#define CROWD\n"  # for customers, who bend; see Person
const PAGES := 512  # room for textures and skins; the last 64 are for signs, which are wider
const SIGNS := 448

const SURFACE := """
global uniform float night;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
#ifdef PACKED
uniform sampler2DArray pages : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray signs : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 looks[512];
varying flat float page;
#else
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float grime = 0.0;
uniform float shine = 0.0;
uniform float panes = 0.0;
uniform float plain = 0.0;  // 1 = show the picture as it is, without the model's own paint
#endif
#ifdef CROWD
uniform sampler2D crowd : filter_nearest, repeat_disable;  // a line per person, three pixels per bone
instance uniform float line = 0.0;
instance uniform float cut = 0.0;  // the bones that came off, as bits; see Ragdoll
const int UP[13] = int[13](0, 0, 1, 1, 3, 1, 5, 0, 7, 8, 0, 10, 11);  // what each bone hangs on
#endif
varying flat vec4 look;  // shine, panes, plain, glow
varying flat float dirt;
varying float height;
varying float upward;

void vertex() {
#ifdef CROWD
	vec4 a = vec4(0.0);
	vec4 b = vec4(0.0);
	vec4 c = vec4(0.0);
	int bones[4] = int[4](int(CUSTOM0.x + 0.5), int(CUSTOM0.y + 0.5), int(CUSTOM0.z + 0.5), int(CUSTOM0.w + 0.5));
	vec4 weight = CUSTOM1;
	if (cut > 0.5) {  // skin does not reach across a cut
		int off = int(cut + 0.5);
		int mine = int(COLOR.a * 255.0 / 16.0 + 0.5);
		for (int i = 0; i < 4; i++) {
			int bone = bones[i];
			bool held = bone == mine || (UP[bone] == mine && (off & (1 << bone)) == 0) || (UP[mine] == bone && (off & (1 << mine)) == 0);
			weight[i] = held ? weight[i] : 0.0;
		}
		float all = weight.x + weight.y + weight.z + weight.w;
		if (all < 0.01) {
			bones[0] = mine;
			weight = vec4(1.0, 0.0, 0.0, 0.0);
			all = 1.0;
		}
		weight /= all;
	}
	for (int i = 0; i < 4; i++) {
		int bone = bones[i] * 3;
		a += texelFetch(crowd, ivec2(bone, int(line + 0.5)), 0) * weight[i];
		b += texelFetch(crowd, ivec2(bone + 1, int(line + 0.5)), 0) * weight[i];
		c += texelFetch(crowd, ivec2(bone + 2, int(line + 0.5)), 0) * weight[i];
	}
	vec4 at = vec4(VERTEX, 1.0);
	VERTEX = vec3(dot(a, at), dot(b, at), dot(c, at));
	NORMAL = normalize(vec3(dot(a.xyz, NORMAL), dot(b.xyz, NORMAL), dot(c.xyz, NORMAL)));
#endif
#ifdef PACKED
	page = UV2.x;
	look = looks[int(UV2.x + 0.5)];
	look.w = floor(UV2.y / 128.0) / 50.0;
	dirt = mod(UV2.y, 128.0) / 100.0;
#else
	look = vec4(shine, panes, plain, glow);
	dirt = grime;
#endif
	COLOR.rgb = mix(pow(COLOR.rgb, vec3(1.7)), vec3(1.0), look.z);
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	upward = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
}

void fragment() {
#ifdef PACKED
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec4 t = page < 447.5 ? textureGrad(pages, vec3(UV, page), dx, dy) : textureGrad(signs, vec3(UV, page - 448.0), dx, dy);
#else
	vec4 t = texture(tex, UV);
#endif
#ifndef PACKED  // merely mentioning this makes every shadow several times slower to draw
	if (t.a < 0.4) {
		discard;
	}
#endif
	vec3 c = t.rgb * COLOR.rgb;
#ifndef PACKED
	c *= tint.rgb;
#endif
	c *= 0.72 + 0.56 * texture(detail, UV * 5.3).g;
	// Fake baked light: undersides are darker, and walls get dirtier where they meet the ground.
	c *= 0.86 + 0.14 * upward;
	c *= mix(1.0, mix(0.55, 1.0, smoothstep(-0.1, 1.5, height)), dirt);
	float pane = look.y * (1.0 - smoothstep(0.55, 0.9, t.a));
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.28, max(look.x, pane * 0.8));
	SPECULAR = 0.5 * max(look.x, pane);
	EMISSION = c * look.w + pane * night * (t.rgb * 1.6 + 0.12) * vec3(1.0, 0.68, 0.3) * 2.0;
}
"""

const SKY := """
shader_type sky;
global uniform float night;
uniform vec3 top = vec3(0.2, 0.42, 0.72);
uniform vec3 horizon = vec3(0.85, 0.78, 0.62);

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 c = mix(horizon, top, pow(up, 0.55));
	if (EYEDIR.y > 0.02) {
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.12);
		vec2 q = p * 1.1 + TIME * 0.006;
		float n = 0.0;
		float weight = 0.52;
		for (int i = 0; i < 5; i++) {
			n += noise(q) * weight;
			q = q * 2.07 + vec2(3.1, 1.7);
			weight *= 0.5;
		}
		c = mix(c, mix(mix(vec3(1.0), horizon, 0.35) * mix(1.12, 0.82, smoothstep(0.6, 0.85, n)), vec3(0.16, 0.18, 0.28), night), smoothstep(0.5, 0.74, n) * smoothstep(0.02, 0.25, up) * 0.85);
		vec2 s = floor(p * 90.0);
		float star = step(0.985, hash(s)) * (1.0 - smoothstep(0.08, 0.3, length(fract(p * 90.0) - 0.5)));
		c += star * night * smoothstep(0.1, 0.4, up) * (1.0 - smoothstep(0.5, 0.65, n));
	}
	if (LIGHT0_ENABLED) {
		float d = distance(EYEDIR, LIGHT0_DIRECTION);
		c += LIGHT0_COLOR * (exp(-d * 9.0) * 0.35 + exp(-d * 2.5) * 0.12) * (1.0 - night * 0.7);
		c = mix(c, LIGHT0_COLOR * 1.5, 1.0 - smoothstep(0.03, 0.045, d));
	}
	COLOR = c;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	COLOR = pow(max(c, vec3(0.0)), vec3(2.2));  // the colours above are as they should look on screen
#endif
}
"""

## Final pass: a little contrast, and a coloured wash when the player is hurt or gassed.
const POST := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec3 wash = vec3(0.0);
uniform float wash_amount = 0.0;
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.96);
	c = (c - 0.5) * 1.06 + 0.5;
	vec2 v = SCREEN_UV - 0.5;
	c *= 1.0 - dot(v, v) * 0.22;
	c = mix(c, wash, wash_amount * (0.35 + dot(v, v) * 2.2));
	COLOR = vec4(c, 1.0);
}
"""

## How glossy each surface is; anything not listed is dull.
const SHINE := {"metal": 0.55, "corrugated": 0.35, "food": 0.45, "broth": 0.95, "water": 1.0, "rubber": 0.4, "skin": 0.22, "wood": 0.12, "coals": 0.1,
	"splat0": 0.9, "splat1": 0.9, "splat2": 0.9, "splat3": 0.9}

static var _shaders := {}
static var _materials := {}
static var _textures := {}
static var _paint := {}  # skinned texture -> keep the model's own colours?
static var _pages := {}  # name -> its place in the one material
static var _everything: ShaderMaterial
static var _everybody: ShaderMaterial
static var packed := true  # the skin editor turns this off
static var skins_at := ""  # tests keep their skins elsewhere

## Surfaces shared by many things that only differ in paint. Skins for these keep the paint unless told otherwise.
const PAINTED: Array[String] = ["cloth", "food", "skin", "grain", "metal", "rubber", "broth", "stripes", "wood", "corrugated", "splat0", "splat1", "splat2", "splat3", "puff"]


static func shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]


## Names are either a texture, "metal", or that texture on one kind of thing only, "truck.metal".
static func base(name: String) -> String:
	return name.get_slice(".", 1) if "." in name else name


static func tex(name: String) -> Texture2D:
	if not _textures.has(name):  # held on to, or it would be freed before it is drawn
		var skin := _load_skin(name)
		_textures[name] = skin if skin else (original(name) if name == base(name) else tex(base(name)))
	return _textures[name]


static func original(name: String) -> Texture2D:
	return load("res://assets/textures/%s.webp" % base(name))


# --- Every texture in one material ---

## Used on models, as opposed to icons, smoke and stains.
static func on_models(name: String) -> bool:
	return not (name.begins_with("icon_") or name.begins_with("splat") or name in ["puff", "blob", "detail"])


## Has holes in it, so it cannot go in with the rest.
static func holes(name: String) -> bool:
	return base(name.trim_suffix(".webp")) == "leaf"


## The one material nearly everything is drawn with.
static func everything() -> ShaderMaterial:
	if _everything == null:
		_pack()
	return _everything


## The same, for customers.
static func everybody() -> ShaderMaterial:
	if _everybody == null:
		_everybody = everything().duplicate()
		_everybody.shader = shader(PACKED.replace("#define PACKED\n", "#define PACKED\n" + CROWD))
		_everybody.set_shader_parameter("crowd", Person.crowd())
	return _everybody


static func page(name: String) -> int:
	everything()
	return _pages.get(name, _pages[base(name)])


static func _pack() -> void:
	var names: Array[String] = []
	for file in ResourceLoader.list_directory("res://assets/textures"):
		if file.ends_with(".webp") and on_models(file.get_basename()) and not holes(file):
			names.append(file.get_basename())
	for file in DirAccess.get_files_at(skins()) if DirAccess.dir_exists_absolute(skins()) else PackedStringArray():
		var name := file.get_basename()
		if file.ends_with(".png") and "." in name and base(name) in names:
			names.append(name)
	var looks := PackedVector4Array()
	looks.resize(PAGES)
	var square: Array[Image] = []
	var wide: Array[Image] = []
	for name in names:
		var sign := base(name).begins_with("sign_")
		var list := wide if sign else square
		if list.size() >= (PAGES - SIGNS if sign else SIGNS):
			push_warning("Too many skins, leaving out " + name)
			continue
		var skin := _skin_image(name)
		var img := skin if skin else original(name).get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var size := Vector2i(1024, 256) if sign else Vector2i(512, 512)
		if img.get_size() != size:
			img.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
		img.generate_mipmaps()
		_pages[name] = list.size() + (SIGNS if sign else 0)
		looks[_pages[name]] = Vector4(_shine(name), _panes(name), _plain(name), 0.0)
		list.append(img)
	_everything = ShaderMaterial.new()
	_everything.shader = shader(PACKED)
	_everything.set_shader_parameter("detail", tex("detail"))
	_everything.set_shader_parameter("looks", looks)
	for set: Array in [["pages", square], ["signs", wide]]:
		var pages := Texture2DArray.new()
		pages.create_from_images(set[1])
		_everything.set_shader_parameter(set[0], pages)


static func _shine(name: String) -> float:
	if name.begins_with("model_") and ResourceLoader.exists("res://assets/models/%s.res" % name.trim_prefix("model_")):
		return load("res://assets/models/%s.res" % name.trim_prefix("model_")).get_meta("shine", 0.0)
	return 0.25 if base(name).begins_with("head_") else SHINE.get(base(name), 0.0)


static func _panes(name: String) -> float:
	return 1.0 if base(name).begins_with("window_") or base(name) == "shopfront" else 0.0


static func _plain(name: String) -> float:
	return 0.0 if _paint.get(name, _paint.get(base(name), true)) else 1.0


# --- Skins: a PNG named after a texture replaces it. Made with tools/skin_editor, or by hand. ---

static func skins() -> String:
	if skins_at:
		return skins_at
	var folder := ProjectSettings.globalize_path("res://skins")
	return folder if folder.is_absolute_path() else "res://skins"  # a finished build has them packed inside


static func has_skin(name: String) -> bool:
	return FileAccess.file_exists(skins().path_join(name + ".png"))


static func _skin_image(name: String) -> Image:
	if not has_skin(name):
		return null
	var img := Image.load_from_file(skins().path_join(name + ".png"))
	if img == null or img.is_empty():
		push_warning("Could not read the skin for " + name)
		return null
	_paint[name] = skin_settings(name).get("paint", base(name) in PAINTED)
	return img


static func _load_skin(name: String) -> Texture2D:
	var img := _skin_image(name)
	if img == null:
		return null
	# The same size as the texture it replaces, since icons and faces are measured in pixels.
	var size := Vector2i(original(name).get_size())
	if img.get_size() != size:
		img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## The recipe the editor saved next to a skin, if there is one.
static func skin_settings(name: String) -> Dictionary:
	var path := skins().path_join(name + ".json")
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


## Drops everything built so far, so that changed skins are picked up.
static func forget() -> void:
	_textures.clear()
	_materials.clear()
	_paint.clear()
	_pages.clear()
	_everything = null
	_everybody = null
	Props._cache.clear()
	Person._meshes.clear()


## Shows an unsaved picture in place of a texture, on everything that is already standing. The skin editor only.
static func try_on(name: String, texture: Texture2D, paint: bool) -> void:
	_textures[name] = texture
	_paint[name] = paint
	_redress(name)


## Forgets what was tried on and goes back to what is saved.
static func take_off(name: String) -> void:
	_textures.erase(name)
	_paint.erase(name)
	tex(name)
	_redress(name)


static func _redress(name: String) -> void:
	for m: Material in _materials.values():
		var wears: String = m.get_meta("wears")
		if wears != name and not (base(wears) == name and not has_skin(wears)):
			continue
		if wears != name:
			_textures[wears] = tex(name)
		if m is ShaderMaterial:
			m.set_shader_parameter("tex", tex(wears))
			m.set_shader_parameter("plain", _plain(wears))
		else:
			(m as StandardMaterial3D).albedo_texture = tex(wears)


## Shared material. Use `unique` for things that change colour on their own.
static func mat(texture: String, grime := 0.0, glow := 0.0) -> ShaderMaterial:
	var key := "%s/%s/%s" % [texture, grime, glow]
	if not _materials.has(key):
		_materials[key] = unique(texture, grime, glow)
		_materials[key].set_meta("wears", texture)
	return _materials[key]


## For the skin editor, where every texture is on its own.
static func body(texture: String) -> ShaderMaterial:
	var key := "body/" + texture
	if not _materials.has(key):
		var m := unique(texture)
		m.shader = shader(WORLD.replace("spatial;\n", "spatial;\n" + CROWD))
		m.set_shader_parameter("crowd", Person.crowd())
		m.set_meta("wears", texture)
		_materials[key] = m
	return _materials[key]


static func unique(texture: String, grime := 0.0, glow := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(WORLD)
	m.set_shader_parameter("tex", tex(texture))
	m.set_shader_parameter("detail", tex("detail"))
	m.set_shader_parameter("plain", _plain(texture))
	m.set_shader_parameter("shine", _shine(texture))
	m.set_shader_parameter("panes", _panes(texture))
	m.set_shader_parameter("grime", grime)
	m.set_shader_parameter("glow", glow)
	return m


## Flat see-through material for smoke, blobs and icons.
static func sprite(texture: String, color := Color.WHITE, billboard := false) -> StandardMaterial3D:
	var key := "sprite/%s/%s/%s" % [texture, color, billboard]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = tex(texture)
		m.albedo_color = color
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		m.vertex_color_use_as_albedo = true
		if billboard:
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.billboard_keep_scale = true
		m.set_meta("wears", texture)
		_materials[key] = m
	return _materials[key]
