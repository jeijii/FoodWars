class_name Art
## The GoldSrc / PS1 look: nearest-filtered textures, wobbly vertices, and a crushed, dithered final image.

const WORLD := """
shader_type spatial;
render_mode specular_disabled;

global uniform float night;
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float grime = 0.0;
uniform float snap = 300.0;
varying float height;

void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(1.7));
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (clip.w > 0.3) {
		clip.xy = floor(clip.xy / clip.w * snap + 0.5) / snap * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	vec4 t = texture(tex, UV);
	if (t.a < 0.25) {
		discard;
	}
	vec3 c = t.rgb * COLOR.rgb * tint.rgb;
	// Fake baked light: walls get darker and dirtier where they meet the ground.
	c *= mix(1.0, mix(0.5, 1.0, smoothstep(-0.1, 1.5, height)), grime);
	float pane = step(t.a, 0.75) * step(0.0, 0.75 - t.a);
	ALBEDO = c;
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
		vec2 q = floor(p * 60.0) / 60.0;
		float n = noise(q * 1.6 + TIME * 0.01) * 0.6 + noise(q * 4.0 + TIME * 0.02) * 0.4;
		c = mix(c, mix(horizon * 1.15, vec3(0.16, 0.18, 0.28), night), smoothstep(0.52, 0.72, n) * smoothstep(0.02, 0.2, up) * 0.75);
		vec2 s = floor(p * 90.0);
		c += step(0.993, hash(s)) * night * smoothstep(0.1, 0.4, up) * (1.0 - smoothstep(0.5, 0.65, n));
	}
	if (LIGHT0_ENABLED) {
		float d = distance(EYEDIR, LIGHT0_DIRECTION);
		c = mix(c, LIGHT0_COLOR * 1.5, 1.0 - smoothstep(0.05, 0.06, d));
	}
	COLOR = c;
}
"""

## Final pass: 5 bits per channel with ordered dithering, a touch of warmth and a vignette.
const POST := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec2 pixels = vec2(640.0, 360.0);
uniform vec3 wash = vec3(0.0);
uniform float wash_amount = 0.0;
const float bayer[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
void fragment() {
	ivec2 cell = ivec2(floor(SCREEN_UV * pixels));
	vec3 c = texture(screen, (vec2(cell) + 0.5) / pixels).rgb;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 1.08);
	c = (c - 0.5) * 1.08 + 0.5;
	vec2 v = SCREEN_UV - 0.5;
	c *= 1.0 - dot(v, v) * 0.55;
	c = mix(c, wash, wash_amount * (0.35 + dot(v, v) * 2.2));
	float d = bayer[(cell.y % 4) * 4 + cell.x % 4] / 16.0 - 0.47;
	COLOR = vec4(floor(c * 31.0 + d + 0.5) / 31.0, 1.0);
}
"""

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
		_textures[name] = load("res://assets/textures/%s.png" % name)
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
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.vertex_color_use_as_albedo = true
		if billboard:
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.billboard_keep_scale = true
		_materials[key] = m
	return _materials[key]
