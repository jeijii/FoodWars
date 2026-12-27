class_name Sfx
extends Node3D
## Sounds, particles and other short-lived things. Every peer runs its own; nothing here affects the rules.

var _streams := {}
var _planes: Array[Dictionary] = []
var _shells: Array[Dictionary] = []


func stream(name: String) -> AudioStreamWAV:
	if not _streams.has(name):
		var s: AudioStreamWAV = load("res://assets/sounds/%s.wav" % name)
		if name.ends_with("_loop"):
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.get_length() * s.mix_rate)
		_streams[name] = s
	return _streams[name]


func play(name: String, at: Vector3, volume := 0.0, pitch_spread := 0.08) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(name)
	p.volume_db = volume
	p.unit_size = 7.0
	p.max_distance = 60.0
	p.pitch_scale = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)


func play_flat(name: String, volume := -6.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream(name)
	p.volume_db = volume
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func loop(parent: Node3D, name: String, volume := -8.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(name)
	p.volume_db = volume
	p.unit_size = 4.0
	p.max_distance = 30.0
	parent.add_child(p)
	return p


func burst(at: Vector3, color: Color, count := 14, speed := 3.0, size := 0.12, life := 0.7, gravity := 9.0, texture := "puff") -> void:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = Art.sprite(texture, Color.WHITE, true)
	p.mesh = quad
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = count
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -gravity, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	p.color = color
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(life + 0.4).timeout.connect(p.queue_free)


## Steady smoke, steam or gas. Turn it on and off with `emitting`.
static func smoke(parent: Node3D, at: Vector3, color: Color, size := 0.16, rise := 0.6, amount := 8, life := 1.1) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = Art.sprite("puff", Color.WHITE, true)
	p.mesh = quad
	p.amount = amount
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 14.0
	p.initial_velocity_min = rise * 0.6
	p.initial_velocity_max = rise
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.7
	p.color = color
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	p.position = at
	parent.add_child(p)
	return p


## A dirty funnel, drawn as rings that turn at different speeds.
static func tornado(parent: Node3D) -> Node3D:
	var node := Node3D.new()
	node.visible = false
	parent.add_child(node)
	for i in 9:
		var g := Geo.new()
		var low := pow(i / 9.0, 1.5) * 5.0 + 0.5
		var high := pow((i + 1.6) / 9.0, 1.5) * 5.0 + 0.5
		for inside: bool in [false, true]:
			g.inward = inside
			g.loft("grain", [[i * 2.0, low, low], [i * 2.0 + 3.0, high, high]], 9, Vector3.ZERO, Color.WHITE, Vector2(5, 1), Vector3.ZERO, false)
		var ring := g.attach(node)
		ring.material_override = Art.sprite("puff", Color(0.46, 0.41, 0.34, 0.85).lightened(0.12 * (i % 2)))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 14:
		var junk := put_junk(node, i)
		junk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dust := smoke(node, Vector3(0, 0.4, 0), Color(0.55, 0.48, 0.38, 0.8), 2.2, 1.6, 26, 1.3)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 2.6
	dust.emitting = true
	return node


static func put_junk(node: Node3D, i: int) -> MeshInstance3D:
	return Geo.put(node, Props.mesh(["crate:1", "sausage", "mine", "giblet:5", "bowl:0", "clipboard", "can"][i % 7]))


static func spin(node: Node3D) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for i in 9:
		var ring: Node3D = node.get_child(i)
		ring.rotation.y = -now * (7.0 - i * 0.45)
		ring.position = Vector3(sin(now * 1.7 + i * 0.5), 0, cos(now * 1.3 + i * 0.5)) * 0.12 * i
	for i in 14:
		var junk: Node3D = node.get_child(9 + i)
		var up := fposmod(now * 0.35 + i / 14.0, 1.0)
		var turn := -now * 5.0 + i * 2.1
		junk.position = Vector3(cos(turn), 0, sin(turn)) * (1.2 + 5.0 * up) + Vector3(0, 0.5 + 15.0 * up, 0)
		junk.rotation = Vector3(now * 4.0 + i, now * 3.0, 0)


func text(at: Vector3, words: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = words
	l.font = Hud.font()
	l.font_size = 64
	l.outline_size = 18
	l.pixel_size = 0.006
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	add_child(l)
	l.global_position = at
	var t := create_tween()
	t.tween_property(l, "global_position", at + Vector3(0, 1.0, 0), 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.6)
	t.tween_callback(l.queue_free)


func gas(at: Vector3, life: float) -> void:
	var p := smoke(self, at + Vector3(0, 0.35, 0), Color(0.62, 0.78, 0.2, 0.55), 1.1, 0.25, 9, 1.8)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.9
	p.emitting = true
	get_tree().create_timer(life - 1.5).timeout.connect(func() -> void: p.emitting = false)
	get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)


func explosion(at: Vector3) -> void:
	play("explode", at, 8.0)
	burst(at + Vector3(0, 0.6, 0), Color(1.0, 0.65, 0.2), 26, 9.0, 0.9, 0.55, 2.0)
	burst(at + Vector3(0, 0.6, 0), Color(0.95, 0.3, 0.1), 18, 6.0, 1.2, 0.7, 0.0)
	burst(at + Vector3(0, 0.8, 0), Color(0.22, 0.2, 0.19), 22, 4.0, 1.5, 1.6, -1.5)
	burst(at + Vector3(0, 0.3, 0), Color(0.3, 0.24, 0.2), 24, 11.0, 0.16, 1.2, 14.0, "grain")
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.3)
	light.omni_range = 14.0
	light.light_energy = 7.0
	add_child(light)
	light.global_position = at + Vector3(0, 1.5, 0)
	var t := create_tween()
	t.tween_property(light, "light_energy", 0.0, 0.5)
	t.tween_callback(light.queue_free)
	for i in range(_shells.size() - 1, -1, -1):
		if _shells[i].node.global_position.distance_to(at) < 4.0:
			_shells[i].node.queue_free()
			_shells.remove_at(i)


func tracer(from: Vector3, to: Vector3) -> void:
	var g := Geo.new()
	var n := from.distance_to(to)
	g.box("grain", Vector3(0.025, 0.025, n), Vector3(0, 0, -n / 2), Color(1.3, 1.1, 0.5))
	var node := g.attach(self, from)
	node.set_surface_override_material(0, Art.mat("grain", 0.0, 1.5))
	if n > 0.1:
		node.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.95 else Vector3.RIGHT)
	get_tree().create_timer(0.05).timeout.connect(node.queue_free)
	burst(to, Color(0.8, 0.75, 0.65), 6, 2.0, 0.1, 0.3)


func shell(from: Vector3, velocity: Vector3) -> void:
	play("rocket", from, 2.0)
	var node := Geo.put(self, Props.mesh("shell"), from)
	node.look_at(from + velocity)
	smoke(node, Vector3(0, 0, 0.3), Color(0.8, 0.8, 0.8, 0.7), 0.4, 0.2, 24, 0.8).emitting = true
	_shells.append({"node": node, "v": velocity, "t": 0.0})


func plane(target: Vector3, seconds: float) -> void:
	play_flat("plane", 2.0)
	var node := Geo.put(self, Props.mesh("plane"))
	var from := target + Vector3(55, 48, 30)
	node.position = from
	node.look_at(target)
	smoke(node, Vector3(0, 0, 2), Color(0.15, 0.14, 0.14, 0.9), 2.4, 0.5, 40, 2.0).emitting = true
	_planes.append({"node": node, "from": from, "to": target, "t": 0.0, "for": seconds})


func _process(delta: float) -> void:
	for i in range(_planes.size() - 1, -1, -1):
		var p := _planes[i]
		p.t += delta
		var u: float = minf(p.t / p.for, 1.0)
		p.node.position = p.from.lerp(p.to, u * u * 0.4 + u * 0.6)
		p.node.rotation.z += delta * 1.5
		if u >= 1.0:
			p.node.queue_free()
			_planes.remove_at(i)
	for i in range(_shells.size() - 1, -1, -1):
		var s := _shells[i]
		s.t += delta
		s.node.position += s.v * delta
		if s.t > 4.0:
			s.node.queue_free()
			_shells.remove_at(i)
