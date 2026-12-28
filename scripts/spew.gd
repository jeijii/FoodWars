class_name Spew
extends Node3D
## A thick stream from a player to whatever is in the way: Raj's vomit, or Fizz's jet. Only for show.

const BEADS := 170
const LUMPS := 90

var _stream: MultiMeshInstance3D
var _paint: ShaderMaterial
var _lumps: MultiMeshInstance3D  # carrots, mostly
var _lump_paint: ShaderMaterial
var _sound: AudioStreamPlayer3D
var _splash := 0.0
var _on := 0.0


func _ready() -> void:
	top_level = true
	_paint = Art.unique("grain", 0.0, 0.12)
	_lump_paint = Art.unique("food", 0.0, 0.05)
	_stream = _many("bead", BEADS, _paint)
	_lumps = _many("bead", LUMPS, _lump_paint)


func _many(what: String, count: int, paint: ShaderMaterial) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Props.mesh(what)
	mm.instance_count = count
	mm.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 30, 120))
	node.multimesh = mm
	paint.set_shader_parameter("shine", 1.0)
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node


func stop() -> void:
	if not _stream.visible:
		return
	_stream.visible = false
	_lumps.visible = false
	_on = 0.0
	if _sound:
		_sound.stop()


func pour(delta: float, from: Vector3, to: Vector3, sick: bool, sfx: Sfx, mess: Mess) -> void:
	if not _stream.visible:
		_stream.visible = true
		_lumps.visible = true
		_paint.set_shader_parameter("tint", Color(0.5, 0.52, 0.13) if sick else Color(0.95, 0.8, 0.2))
		_lump_paint.set_shader_parameter("tint", Color(0.8, 0.42, 0.14) if sick else Color(1.0, 0.95, 0.6))
		sfx.play("vomit" if sick else "relief", from, 6.0)
		if _sound == null:
			_sound = sfx.loop(self, "puke_loop" if sick else "piss_loop", 4.0)
		_sound.stream = sfx.stream("puke_loop" if sick else "piss_loop")
		_sound.play()
	_on = minf(_on + delta * 6.0, 1.0)  # it has to get there first
	var way := (to - from) * _on
	var now := Time.get_ticks_msec() / 1000.0
	var side := way.cross(Vector3.UP).normalized()
	var turn := Basis(Quaternion(Vector3.UP, way.normalized())) if way.length() > 0.1 else Basis.IDENTITY
	var long := way.length() / BEADS * 2.0
	for i in BEADS:
		var u := fposmod((i + now * 90.0) / BEADS, 1.0)
		var wave := side * sin(now * 27.0 - u * 19.0) + Vector3.UP * sin(now * 21.0 - u * 23.0)
		# Narrow where it comes out, so that whoever is doing it can still see. Every bead has its own shape and place.
		var wide := (0.025 + 0.13 * sqrt(u)) * (0.45 + 0.8 * absf(sin(i * 2.7))) if sick else (0.022 + 0.06 * u) * (0.7 + 0.5 * absf(sin(i * 2.7)))
		var off := (side * sin(i * 5.1) + Vector3.UP * cos(i * 3.7)) * (0.2 if sick else 0.035) * sqrt(u)
		_stream.multimesh.set_instance_transform(i, Transform3D(turn * Basis(Vector3.UP, i * 1.9) * Basis.from_scale(Vector3(wide, long * (0.7 + 0.8 * absf(cos(i * 1.3))), wide * 0.8)), from + way * u + off + wave * (0.07 if sick else 0.03) * u))
	for i in LUMPS:
		var u := fposmod((i + now * 60.0) / LUMPS, 1.0)
		var off := (side * sin(i * 2.9 + now * 3.0) + Vector3.UP * cos(i * 4.3)) * (0.24 if sick else 0.09) * sqrt(u)
		var size := (0.025 + 0.035 * absf(sin(i * 1.7))) * (1.0 if sick else 0.45) * minf(u * 6.0, 1.0)
		_lumps.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(i, now * 9.0 + i, 0)) * Basis.from_scale(Vector3(size, size * 1.6, size)), from + way * u + off))
	_sound.global_position = from + way * 0.5
	_splash -= delta
	if _splash <= 0.0:
		_splash = 0.07
		var end := from + way * 0.98
		var back := -way.normalized() * 1.5 + Vector3.UP * 1.5
		mess.fling(end, "puke" if sick else "pee", 2, back, 2.0)
		sfx.burst(end, Color(0.6, 0.62, 0.16) if sick else Color(1.0, 0.92, 0.4), 6, 3.0, 0.22, 0.4, 8.0)
