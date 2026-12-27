class_name Art
## Old GoldSrc / PS1 look: tiny procedural textures, hard pixels, vertex lighting, wobbly vertices.

const SHADER := """
shader_type spatial;
render_mode vertex_lighting, specular_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform float tex_scale = 0.5;
uniform float snap = 220.0;
varying vec2 tiled_uv;

void vertex() {
	vec3 n = abs(NORMAL);
	vec2 face = n.y > 0.5 ? VERTEX.xz : (n.x > 0.5 ? vec2(VERTEX.z, -VERTEX.y) : vec2(VERTEX.x, -VERTEX.y));
	tiled_uv = face * tex_scale + 0.5;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (clip.w > 0.0) {
		clip.xy = floor(clip.xy / clip.w * snap + 0.5) / snap * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = texture(tex, tiled_uv).rgb * tint.rgb;
}
"""

static var _shader: Shader
static var _textures := {}


static func material(color: Color, kind := "grain", scale := 0.5) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var result := ShaderMaterial.new()
	result.shader = _shader
	result.set_shader_parameter("tint", color)
	result.set_shader_parameter("tex", texture(kind))
	result.set_shader_parameter("tex_scale", scale)
	return result


## 64x64 greyscale patterns, coloured by the material tint.
static func texture(kind: String) -> ImageTexture:
	if _textures.has(kind):
		return _textures[kind]
	var random := RandomNumberGenerator.new()
	random.seed = hash(kind)
	var blotches := FastNoiseLite.new()
	blotches.seed = hash(kind)
	blotches.frequency = 0.07
	var image := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var v := 0.88 + random.randf_range(-0.07, 0.07) + blotches.get_noise_2d(x, y) * 0.12
			match kind:
				"brick":
					var shifted := x + (16 if (y / 16) % 2 == 1 else 0)
					if y % 16 < 2 or shifted % 32 < 2:
						v *= 0.62
					elif y % 16 == 2:
						v *= 1.12
				"paving":
					if x % 32 < 1 or y % 32 < 1:
						v *= 0.72
				"wood":
					v += sin(y * 0.9 + blotches.get_noise_2d(x * 0.3, y * 3.0) * 6.0) * 0.07
					if y % 16 < 1:
						v *= 0.6
				"crate":
					if x < 7 or x > 56 or y < 7 or y > 56 or absi(x - y) < 4:
						v *= 0.75
					if x % 57 < 1 or y % 57 < 1:
						v *= 0.6
				"metal":
					if x % 16 < 2:
						v *= 0.78
				"stripes":
					if x % 32 >= 16:
						v *= 1.0
					else:
						v *= 0.45
			v = clampf(v, 0.0, 1.0)
			image.set_pixel(x, y, Color(v, v, v))
	image.generate_mipmaps()
	_textures[kind] = ImageTexture.create_from_image(image)
	return _textures[kind]
