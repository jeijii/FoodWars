class_name Sfx
extends Node3D
## Sounds, particles and other short-lived things. Every peer runs its own; nothing here affects the rules.

## Semitones by which a sound moves up or down each time, unless told otherwise. 12 would be an octave.
const DRIFT := 1.0
const VOICES: Array[String] = ["m1", "m2", "f1", "f2"]

var speaker := Callable()  # given a place, says who is there: [one of VOICES, semitones]
var _takes := {}  # by name: every recording of it
var _last := {}  # by name: the one played most recently
var _planes: Array[Dictionary] = []
var _shells: Array[Dictionary] = []


## Loads them all, so that nothing hitches the first time it is heard. "gun_2.wav" is another take of "gun".
func prepare() -> void:
	for file in ResourceLoader.list_directory("res://assets/sounds"):
		if not file.ends_with(".wav"):
			continue
		var name := file.get_basename()
		var s: AudioStreamWAV = load("res://assets/sounds/" + file)
		if name.ends_with("_loop"):
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = roundi(s.get_length() * s.mix_rate)
		else:
			name = name.left(name.rfind("_"))
		if not _takes.has(name):
			_takes[name] = []
		_takes[name].append(s)


## Any take but the one heard last.
func stream(name: String) -> AudioStreamWAV:
	var all: Array = _takes[name]
	var i := randi() % all.size()
	if all.size() > 1 and i == _last.get(name, -1):
		i = (i + 1 + randi() % (all.size() - 1)) % all.size()
	_last[name] = i
	return all[i]


static func semitones(n: float) -> float:
	return pow(2.0, n / 12.0)


func play(name: String, at: Vector3, volume := 0.0, drift := DRIFT) -> void:
	var tone := randf_range(-drift, drift)
	var bus := "Effects"
	if not _takes.has(name):  # somebody's voice, which stays theirs
		var voice: Array = speaker.call(at) if speaker.is_valid() else [VOICES[0], 0.0]
		name += "_" + voice[0]
		bus = "Voices"
		tone = tone * 0.6 + voice[1]
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(name)
	p.volume_db = volume + randf_range(-1.0, 1.0)
	p.unit_size = 7.0
	p.max_distance = 60.0
	p.bus = bus
	p.pitch_scale = semitones(tone)
	add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)


func play_flat(name: String, volume := -6.0, from := 0.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream(name)
	p.bus = "Voices" if name.contains("_") else "Effects"
	p.volume_db = volume
	add_child(p)
	p.play(from)
	p.finished.connect(p.queue_free)


func loop(parent: Node3D, name: String, volume := -8.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(name)
	p.volume_db = volume
	p.unit_size = 4.0
	p.max_distance = 30.0
	p.bus = "Effects"
	p.pitch_scale = semitones(randf_range(-DRIFT, DRIFT))  # two grills side by side do not hum in step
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
	return Geo.put(node, Props.mesh(["crate:1", "sausage", "mine", "giblet:5", "bowl:0", "clipboard", "sauce"][i % 7]))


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
	l.outline_modulate = Color(0, 0, 0, color.a)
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


## With `sauce` it is ketchup and mustard that fly around, not fire.
func explosion(at: Vector3, sauce := false) -> void:
	play("explode", at, 8.0)
	burst(at + Vector3(0, 0.6, 0), Color(1.0, 0.8, 0.08) if sauce else Color(1.0, 0.65, 0.2), 26, 9.0, 0.9, 0.55, 2.0)
	burst(at + Vector3(0, 0.6, 0), Color(0.85, 0.08, 0.04) if sauce else Color(0.95, 0.3, 0.1), 18, 6.0, 1.2, 0.7, 0.0)
	burst(at + Vector3(0, 0.8, 0), Color(0.95, 0.72, 0.42) if sauce else Color(0.22, 0.2, 0.19), 22, 4.0, 1.5, 1.6, -1.5)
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
		if not _shells[i].has("end") and _shells[i].node.global_position.distance_to(at) < 4.0:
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


## Lee's noodle, thrown out and snapped back.
func rope(from: Vector3, to: Vector3) -> void:
	var long := from.distance_to(to)
	if long < 0.2:
		return
	var node := Node3D.new()
	add_child(node)
	node.global_position = from
	node.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.95 else Vector3.RIGHT)
	for i in 3:
		var g := Geo.new()
		var pieces := 14
		for k in pieces:  # not quite straight
			var a := Vector3(sin(k * 1.3 + i * 2.0), cos(k * 1.1 + i), 0) * 0.05 * sin(PI * k / pieces) + Vector3(0, 0, -long * k / pieces)
			var b := Vector3(sin((k + 1) * 1.3 + i * 2.0), cos((k + 1) * 1.1 + i), 0) * 0.05 * sin(PI * (k + 1) / pieces) + Vector3(0, 0, -long * (k + 1) / pieces)
			var turn := Basis.looking_at(b - a).get_euler()
			g.box("food", Vector3(0.035, 0.035, a.distance_to(b) * 1.05), (a + b) / 2.0, Color(1.0, 0.88, 0.55), 1.0, turn)
		g.attach(node).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3(1, 1, 0.1)
	var t := create_tween()
	t.tween_property(node, "scale:z", 1.0, 0.07)
	t.tween_interval(0.12)
	t.tween_property(node, "scale:z", 0.05, 0.28)
	t.tween_callback(node.queue_free)
	burst(to, Color(1.0, 0.9, 0.6), 8, 2.5, 0.1, 0.35)


## Curry on its way.
func lob(from: Vector3, velocity: Vector3, seconds: float) -> void:
	var g := Geo.new()
	g.ball("broth", Vector3(0.2, 0.17, 0.2), Vector3.ZERO, Color(1.0, 0.6, 0.15), 7)
	var node := g.attach(self, from)
	smoke(node, Vector3.ZERO, Color(0.95, 0.55, 0.12, 0.9), 0.25, 0.3, 14, 0.4).emitting = true
	_shells.append({"node": node, "v": velocity, "t": 0.0, "fall": Player.GRAVITY, "end": seconds})


func puddle(at: Vector3, radius: float, seconds: float) -> void:
	burst(at + Vector3(0, 0.2, 0), Color(0.95, 0.55, 0.12), 26, 5.0, 0.22, 0.7, 12.0)
	var node := Node3D.new()
	add_child(node)
	node.global_position = at + Vector3(0, 0.085, 0)
	for i in 5:
		var quad := PlaneMesh.new()
		quad.size = Vector2.ONE * radius * (2.5 if i == 0 else randf_range(0.9, 1.5))
		quad.material = Art.sprite("splat%d" % (i % 3), Color(0.86, 0.46, 0.07) if i % 2 == 0 else Color(0.95, 0.6, 0.14))
		var piece := MeshInstance3D.new()
		piece.mesh = quad
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.position = Vector3(cos(i * 1.7), 0, sin(i * 1.7)) * radius * (0.0 if i == 0 else 0.5) + Vector3(0, 0.004 * i, 0)
		piece.rotation.y = randf() * TAU
		node.add_child(piece)
	var bubbles := smoke(node, Vector3(0, 0.1, 0), Color(1.0, 0.7, 0.25, 0.5), 0.28, 0.5, 14, 1.1)
	bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bubbles.emission_sphere_radius = radius * 0.8
	bubbles.emitting = true
	node.scale = Vector3(0.1, 1, 0.1)
	var t := create_tween()
	t.tween_property(node, "scale", Vector3.ONE, 0.15)
	t.tween_interval(maxf(seconds - 0.65, 0.1))
	t.tween_property(node, "scale", Vector3(0.05, 1, 0.05), 0.5)
	t.tween_callback(node.queue_free)


## Lee's steam. Whoever made it has only wisps in front of them.
func steam(at: Vector3, radius: float, seconds: float, mine: bool) -> void:
	for layer: Array in [[0.6, 24 if mine else 90, 0.14 if mine else 0.8], [radius, 70, 0.4 if mine else 0.8]]:
		var p := smoke(self, at + Vector3(0, 1.2, 0), Color(0.94, 0.95, 0.93, layer[2]), 3.0 if mine else 5.0, 0.5, layer[1], 2.6)
		if layer[0] < radius:  # all over
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(radius * 0.7, 1.2, radius * 0.7)
		else:  # a wall along the edge, so that everyone can see how far it goes
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
			p.emission_ring_axis = Vector3.UP
			p.emission_ring_height = 1.5
			p.emission_ring_radius = radius
			p.emission_ring_inner_radius = radius - 1.0
		p.emitting = true
		get_tree().create_timer(maxf(seconds - 1.0, 0.1)).timeout.connect(func() -> void: p.emitting = false)
		get_tree().create_timer(seconds + 2.0).timeout.connect(p.queue_free)


func _disc(at: Vector3, color: Color) -> MeshInstance3D:
	var quad := PlaneMesh.new()
	quad.size = Vector2(2, 2)
	quad.material = Art.sprite("blob", color)
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_position = at + Vector3(0, 0.12, 0)
	return node


## Dust running outwards from where somebody heavy landed.
func ring(at: Vector3, radius: float) -> void:
	for i in 16:
		var out := Vector3(radius * 0.22, 0.15, 0).rotated(Vector3.UP, TAU * i / 16.0)
		burst(at + out, Color(0.62, 0.56, 0.46), 5, 4.5, 0.5, 0.6, 3.0)
		burst(at + out * 3.4, Color(0.5, 0.45, 0.38), 4, 3.0, 0.4, 0.6, 5.0, "grain" if i % 4 == 0 else "puff")
	var crack := _disc(at, Color(0.1, 0.08, 0.06, 0.9))
	crack.scale = Vector3(0.2, 1, 0.2)
	var t := create_tween()
	t.tween_property(crack, "scale", Vector3(radius, 1, radius), 0.18)
	t.tween_interval(1.0)
	t.tween_property(crack, "transparency", 1.0, 0.8)
	t.tween_callback(crack.queue_free)


## Where the hot dog is about to land: a shadow that grows inside a red line.
func target(at: Vector3, radius: float, seconds: float) -> void:
	var shade := _disc(at, Color(0.05, 0.02, 0.02, 0.95))
	shade.scale = Vector3(0.3, 1, 0.3)
	var g := Geo.new()
	for i in 28:
		if i % 2 == 0:
			var a := TAU * i / 28.0
			g.box("grain", Vector3(radius * 0.3, 0.05, 0.28), Vector3(cos(a), 0, sin(a)) * radius, Color(1.0, 0.16, 0.08), 1.0, Vector3(0, -a + PI / 2, 0))
	var line := g.attach(self, at + Vector3(0, 0.13, 0))
	line.set_surface_override_material(0, Art.mat("grain", 0.0, 1.0))
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var t := create_tween()
	t.tween_property(shade, "scale", Vector3(radius, 1, radius), seconds)
	t.parallel().tween_property(line, "rotation:y", 1.6, seconds)
	t.tween_callback(shade.queue_free)
	t.tween_callback(line.queue_free)


func shell(from: Vector3, velocity: Vector3) -> void:
	play("rocket", from, 2.0)
	var node := Geo.put(self, Props.mesh("shell"), from)
	node.look_at(from + velocity)
	smoke(node, Vector3(0, 0, 0.3), Color(0.8, 0.8, 0.8, 0.7), 0.4, 0.2, 24, 0.8).emitting = true
	_shells.append({"node": node, "v": velocity, "t": 0.0})


## A plain hot dog, end over end.
func toss(from: Vector3, velocity: Vector3) -> void:
	var node := Geo.put(self, Props.mesh("dish:0"), from)
	node.scale = Vector3.ONE * 1.4
	_shells.append({"node": node, "v": velocity, "t": 0.0, "spin": 14.0, "end": 4.0})


## It hit something.
func land(at: Vector3) -> void:
	for s in _shells:
		if s.has("spin") and s.node.position.distance_to(at) < 5.0:
			s.end = 0.0
			return


## A hot dog with wings on its way down.
func plane(target: Vector3, seconds: float) -> void:
	play_flat("plane", 2.0, maxf(stream("plane").get_length() - seconds, 0.0))  # it gets louder up to the end
	var node := Geo.put(self, Props.mesh("plane"))
	var from := target + Vector3(55, 48, 30)
	node.position = from
	node.look_at(target)
	smoke(node, Vector3(0, 0, 4), Color(1.0, 0.96, 0.9, 0.75), 2.4, 0.5, 40, 2.0).emitting = true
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
		s.node.rotation.x += s.get("spin", 0.0) * delta
		s.v.y -= s.get("fall", 0.0) * delta
		if s.t > s.get("end", 4.0):
			s.node.queue_free()
			_shells.remove_at(i)
