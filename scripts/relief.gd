class_name Relief
extends Node3D
## Somebody ruining a rival's food in person. Only for show: the host decides when the deed is done.
## Leaves no stains, because nothing afterwards may give it away.

const BEADS := 44
const DROPS: Array[float] = [0.26, 0.5, 0.74]  # when each one starts to show, as a share of the whole
const PUSH := 0.13  # how long it hangs there

var _busy := 0
var _stream: MultiMeshInstance3D
var _splash: CPUParticles3D
var _sound: AudioStreamPlayer3D
var _logs: Array[MeshInstance3D] = []
var _landed := 0
var _grunts := 0
var _flow := 0.0
var _drip := 0.0


func _ready() -> void:
	top_level = true
	_stream = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Props.mesh("bead")
	mm.instance_count = BEADS
	mm.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 20, 120))
	_stream.multimesh = mm
	var m := Art.unique("grain", 0.0, 0.35)
	m.set_shader_parameter("tint", Color(1.0, 0.88, 0.22))
	m.set_shader_parameter("shine", 1.0)
	_stream.material_override = m
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stream.visible = false
	add_child(_stream)
	_splash = Sfx.smoke(self, Vector3.ZERO, Color(1.0, 0.92, 0.35, 0.8), 0.05, 1.1, 14, 0.35)
	_splash.spread = 60.0
	_splash.gravity = Vector3(0, -6, 0)
	for i in DROPS.size():
		var one := Geo.put(self, Props.mesh("log"))
		one.visible = false
		_logs.append(one)


## Returns true if there was something to stop.
func stop() -> bool:
	if _busy == 0:
		return false
	_busy = 0
	_stream.visible = false
	_splash.emitting = false
	if _sound:
		_sound.stop()
	for one in _logs:
		one.visible = false
	return true


func perform(delta: float, kind: int, done: float, stand: Vector3, person: Person, cart: Stall, sfx: Sfx) -> void:
	if _busy != kind:
		stop()
		_busy = kind
		_landed = 0
		_grunts = 0
		_flow = 0.0
	var target := cart.to_global(Props.target(cart.who))
	var away := Vector3(stand.x - target.x, 0, stand.z - target.z)
	away = away.normalized() if away.length() > 0.05 else cart.basis.z
	if kind == 1:
		person.global_transform = Transform3D(Basis.looking_at(-away), Vector3(stand.x, 0, stand.z))
		_pee(delta, done, person, target, cart, sfx)
	else:
		# Up on the counter, back to the food.
		person.global_transform = Transform3D(Basis.looking_at(away), Vector3(target.x, cart.position.y + 0.99, target.z) + away * 0.22)
		_poo(done, person, target, away, cart, sfx)


func _pee(delta: float, done: float, person: Person, target: Vector3, cart: Stall, sfx: Sfx) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _grunts == 0 and done > 0.12:
		_grunts = 1
		sfx.play("relief", person.global_position + Vector3(0, 1.5, 0), 2.0, 0.15)
	# Starts, steadies, then ends in spurts and a shake.
	var want := smoothstep(0.08, 0.16, done)
	if done > 0.8:
		want = maxf(sin(now * 17.0), 0.0) * (1.0 - smoothstep(0.93, 0.98, done))
		person.rotate_object_local(Vector3.RIGHT, sin(now * 26.0) * 0.05)
	_flow = lerpf(_flow, want, 1.0 - exp(-delta * 18.0))
	var from := person.hips() - person.global_basis.z * 0.2 + Vector3(0, -0.02, 0)
	var side := person.global_basis.x
	var to := target + side * sin(now * 2.3) * 0.05 + Vector3(0, -0.02, 0)
	var time := 0.42 + 0.1 * from.distance_to(to)
	var pull := Vector3(0, -9.0, 0)
	var push := (to - from) / time - pull * time / 2.0
	_stream.visible = _flow > 0.05
	for i in BEADS:
		var u := fposmod((i + now * 60.0) / BEADS, 1.0)
		var t := u * time
		var at := from + push * t + pull * t * t / 2.0
		var way := (push + pull * t)
		at += side * sin(now * 31.0 - u * 16.0) * 0.012 * u + Vector3(0, sin(now * 23.0 - u * 21.0) * 0.01 * u, 0)
		var wide := (0.015 + 0.007 * sin(i * 2.7) * u) * _flow
		var long := way.length() * time / BEADS * 0.95
		var basis_now := Basis(Quaternion(Vector3.UP, way.normalized()))
		_stream.multimesh.set_instance_transform(i, Transform3D(basis_now * Basis.from_scale(Vector3(wide, long, wide)), at))
	_splash.global_position = to
	_splash.emitting = _flow > 0.3
	if _sound == null:
		_sound = sfx.loop(self, "piss_loop", -4.0)
	_sound.global_position = to
	_sound.volume_db = linear_to_db(maxf(_flow, 0.001)) - 1.0
	if not _sound.playing:
		_sound.play()
	_drip -= delta
	if _drip < 0.0 and _flow > 0.4:
		_drip = randf_range(0.1, 0.3)
		if cart.who in [Rules.FRANK, Rules.RAJ]:  # hot metal
			sfx.burst(to, Color(0.95, 0.95, 0.85, 0.6), 3, 0.9, 0.22, 0.8, -0.8)


func _poo(done: float, person: Person, target: Vector3, away: Vector3, cart: Stall, sfx: Sfx) -> void:
	var mouth := person.global_position + Vector3(0, 1.2, 0)
	for cue: Array in [[0.1, "strain", 3.0], [0.2, "fart", 4.0], [0.42, "strain", 2.0], [0.66, "fart", 3.0], [0.92, "relief", 3.0]]:
		if _grunts == [0.1, 0.2, 0.42, 0.66, 0.92].find(cue[0]) and done > cue[0]:
			_grunts += 1
			sfx.play(cue[1], mouth, cue[2], 0.12)
	var exit := person.hips() - away * 0.15 + Vector3(0, -0.13, 0)
	for i in DROPS.size():
		var age := done - DROPS[i]
		var one := _logs[i]
		one.visible = age > 0.0 and i >= _landed
		if not one.visible:
			continue
		var out := clampf(age / PUSH, 0.0, 1.0)
		var size := 1.0 + 0.2 * i
		one.scale = Vector3(size, maxf(out, 0.05) * size, size)
		one.global_position = exit + Vector3(0, -0.1 * out * size, 0)
		one.rotation = Vector3(sin(age * 60.0) * 0.12 * out, i * 2.0, 0)
		if age > PUSH:
			var t := (age - PUSH) * Rules.POO_SECONDS
			one.global_position += Vector3(0, -5.5 * t * t, 0) + (Vector3(target.x, 0, target.z) - Vector3(one.global_position.x, 0, one.global_position.z)) * minf(t * 5.0, 1.0)
			one.rotation.x += t * 5.0
			if one.global_position.y < target.y:
				_landed = i + 1
				one.visible = false
				var wet := cart.who in [Rules.LEE, Rules.FIZZ]
				sfx.play("plop" if wet else "splat", target, 4.0, 0.15)
				sfx.burst(target, Color(0.4, 0.24, 0.12), 12, 2.4, 0.07, 0.5)
