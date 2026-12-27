extends Node
## Lays a picture over one of the game's textures and hands back the result. The graphics card does the work, so it is instant.

const DEFAULTS := {"x": 0.0, "y": 0.0, "zoom": 1.0, "stretch": 1.0, "turn": 0.0, "flip_h": false, "flip_v": false, "repeat": false, "seamless": 0.0,
	"feather": 0.0, "opacity": 1.0, "backdrop": false, "backdrop_color": "808080", "key": false, "key_color": "ffffff", "key_range": 0.18,
	"bright": 0.0, "contrast": 1.0, "saturation": 1.0, "hue": 0.0, "grime": 0.0, "detail": 0, "crisp": true, "colors": 0, "cutout": true}
const DETAIL: Array[int] = [1, 2, 4, 8, 16, 32]  # how many times smaller the picture is made

const CODE := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D picture : filter_linear_mipmap, repeat_enable;
uniform sampler2D base : filter_linear_mipmap, repeat_enable;
uniform vec2 canvas = vec2(512.0);
uniform vec2 shown = vec2(512.0);  // size of the picture on the canvas
uniform vec2 offset = vec2(0.0);
uniform vec2 flip = vec2(1.0);
uniform float turn = 0.0;
uniform float lod = 0.0;
uniform float base_lod = 0.0;
uniform bool repeating = false;
uniform float seamless = 0.0;
uniform float feather = 0.0;
uniform float opacity = 1.0;
uniform float backdrop = 0.0;
uniform vec3 backdrop_color = vec3(0.5);
uniform float key_on = 0.0;
uniform vec3 key_color = vec3(1.0);
uniform float key_range = 0.18;
uniform float bright = 0.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform float hue = 0.0;
uniform float grime = 0.0;
uniform float colors = 0.0;
uniform float cutout = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p, float wrap) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(mod(i, wrap)), hash(mod(i + vec2(1, 0), wrap)), f.x), mix(hash(mod(i + vec2(0, 1), wrap)), hash(mod(i + vec2(1, 1), wrap)), f.x), f.y);
}
vec4 layer(vec2 uv) {
	vec2 p = (uv - 0.5 - offset) * canvas;
	float s = sin(-turn); float c = cos(-turn);
	p = vec2(p.x * c - p.y * s, p.x * s + p.y * c);
	vec2 q = p / shown * flip + 0.5;
	vec4 t = textureLod(picture, q, lod);
	if (!repeating) {
		vec2 e = min(q, 1.0 - q) * shown;
		float d = min(e.x, e.y);
		t.a *= feather > 0.0 ? smoothstep(0.0, feather * 0.5 * min(shown.x, shown.y), d) : step(-0.01, d);
	}
	t.a *= mix(1.0, smoothstep(key_range * 0.75, key_range + 0.02, distance(t.rgb, key_color)), key_on);
	return t;
}
// Fades each edge into the opposite one, so that the texture can repeat without a visible join.
vec4 joined_x(vec2 uv) {
	float m = seamless > 0.0 ? 1.0 - smoothstep(0.0, seamless * 0.5, min(uv.x, 1.0 - uv.x)) : 0.0;
	return m > 0.0 ? mix(layer(uv), layer(vec2(fract(uv.x + 0.5), uv.y)), m) : layer(uv);
}
vec4 joined(vec2 uv) {
	float m = seamless > 0.0 ? 1.0 - smoothstep(0.0, seamless * 0.5, min(uv.y, 1.0 - uv.y)) : 0.0;
	return m > 0.0 ? mix(joined_x(uv), joined_x(vec2(uv.x, fract(uv.y + 0.5))), m) : joined_x(uv);
}
vec3 adjust(vec3 c) {
	vec3 k = vec3(0.57735);
	c = c * cos(hue) + cross(k, c) * sin(hue) + k * dot(k, c) * (1.0 - cos(hue));
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, saturation);
	return clamp((c - 0.5) * contrast + 0.5 + bright, 0.0, 1.0);
}
void fragment() {
	vec4 under = textureLod(base, UV, base_lod);
	vec4 top = joined(UV);
	vec3 c = mix(mix(under.rgb, backdrop_color, backdrop), adjust(top.rgb), top.a * opacity);
	if (grime > 0.0) {
		float n = noise(UV * 4.0, 4.0) * 0.5 + noise(UV * 11.0, 11.0) * 0.3 + noise(UV * 37.0, 37.0) * 0.2;
		c *= mix(vec3(1.0), mix(vec3(0.42, 0.34, 0.24), vec3(1.0), smoothstep(0.3, 0.62, n)), grime);
	}
	if (colors > 1.0) {
		ivec2 p = ivec2(FRAGCOORD.xy) % 4;
		int bayer[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
		float d = (float(bayer[p.x + p.y * 4]) + 0.5) / 16.0 - 0.5;
		c = clamp(floor(c * (colors - 1.0) + 0.5 + d * 0.9) / (colors - 1.0), 0.0, 1.0);
	}
	COLOR = vec4(c, mix(1.0, under.a, cutout));
}
"""

var _view: SubViewport
var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	_view = SubViewport.new()
	_view.disable_3d = true
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_mat = ShaderMaterial.new()
	_mat.shader = Art.shader(CODE)
	_rect = ColorRect.new()
	_rect.material = _mat
	_view.add_child(_rect)


## How much bigger than life the picture is when it just covers the canvas.
static func cover(canvas: Vector2, picture: Vector2) -> float:
	return maxf(canvas.x / picture.x, canvas.y / picture.y)


static func shown_size(r: Dictionary, canvas: Vector2, picture: Vector2) -> Vector2:
	return picture * cover(canvas, picture) * float(r.zoom) * Vector2(r.stretch, 1.0)


## `picture` needs mipmaps. The result is always as big as `base`; lower detail is baked in.
func mix(r: Dictionary, picture: Texture2D, base: Texture2D) -> Image:
	var canvas := base.get_size()
	var small := Vector2i((canvas / DETAIL[int(r.detail)]).round()).max(Vector2i(2, 2))
	var shown := shown_size(r, canvas, picture.get_size())
	var per_pixel := maxf(picture.get_width() / shown.x * canvas.x / small.x, picture.get_height() / shown.y * canvas.y / small.y)
	for p: Array in [["picture", picture], ["base", base], ["canvas", canvas], ["shown", shown], ["offset", Vector2(r.x, r.y)], ["flip", Vector2(-1.0 if r.flip_h else 1.0, -1.0 if r.flip_v else 1.0)],
			["turn", deg_to_rad(r.turn)], ["lod", maxf(log(per_pixel) / log(2.0), 0.0)], ["base_lod", log(canvas.x / small.x) / log(2.0)], ["repeating", r.repeat], ["seamless", r.seamless], ["feather", r.feather], ["opacity", r.opacity],
			["backdrop", float(r.backdrop)], ["backdrop_color", _rgb(r.backdrop_color)], ["key_on", float(r.key)], ["key_color", _rgb(r.key_color)], ["key_range", r.key_range],
			["bright", r.bright], ["contrast", r.contrast], ["saturation", r.saturation], ["hue", deg_to_rad(r.hue)], ["grime", r.grime], ["colors", float(r.colors)], ["cutout", float(r.cutout)]]:
		_mat.set_shader_parameter(p[0], p[1])
	_view.size = small
	_rect.size = small
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := _view.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if img.get_size() != Vector2i(canvas):
		img.resize(int(canvas.x), int(canvas.y), Image.INTERPOLATE_NEAREST if r.crisp else Image.INTERPOLATE_BILINEAR)
	return img


static func _rgb(html: String) -> Vector3:
	var c := Color.html(html)
	return Vector3(c.r, c.g, c.b)
