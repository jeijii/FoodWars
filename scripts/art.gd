class_name Art
## A mid-2000s shooter look: full resolution, smooth filtered textures with fine detail up close, and soft shine.

const WORLD := """
shader_type spatial;

global uniform float night;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float grime = 0.0;
uniform float shine = 0.0;
uniform float panes = 0.0;
varying float height;
varying float upward;

void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(1.7));
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	upward = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
}

void fragment() {
	vec4 t = texture(tex, UV);
	if (t.a < 0.4) {
		discard;
	}
	vec3 c = t.rgb * COLOR.rgb * tint.rgb;
	c *= 0.72 + 0.56 * texture(detail, UV * 5.3).g;
	// Fake baked light: undersides are darker, and walls get dirtier where they meet the ground.
	c *= 0.86 + 0.14 * upward;
	c *= mix(1.0, mix(0.55, 1.0, smoothstep(-0.1, 1.5, height)), grime);
	float pane = panes * (1.0 - smoothstep(0.55, 0.9, t.a));
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.28, max(shine, pane * 0.8));
	SPECULAR = 0.5 * max(shine, pane);
	EMISSION = c * glow + pane * night * (t.rgb * 1.6 + 0.12) * vec3(1.0, 0.68, 0.3) * 2.0;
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


static func shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]


static func tex(name: String) -> Texture2D:
	if not _textures.has(name):  # held on to, or it would be freed before it is drawn
		_textures[name] = load("res://assets/textures/%s.webp" % name)
	return _textures[name]


## Shared material. Use `unique` for things that change colour on their own.
static func mat(texture: String, grime := 0.0, glow := 0.0) -> ShaderMaterial:
	var key := "%s/%s/%s" % [texture, grime, glow]
	if not _materials.has(key):
		_materials[key] = unique(texture, grime, glow)
	return _materials[key]


static func unique(texture: String, grime := 0.0, glow := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(WORLD)
	m.set_shader_parameter("tex", tex(texture))
	m.set_shader_parameter("detail", tex("detail"))
	m.set_shader_parameter("shine", 0.25 if texture.begins_with("head_") else SHINE.get(texture, 0.0))
	m.set_shader_parameter("panes", 1.0 if texture.begins_with("window_") or texture == "shopfront" else 0.0)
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
		_materials[key] = m
	return _materials[key]
