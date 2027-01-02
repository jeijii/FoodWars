extends Node3D
## Saves pictures of the models and town to a folder: godot --path . res://tests/measure/gallery.tscn -- <folder>

var out := "user://"


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var town := Town.new()
	add_child(town)
	var people: Array[Person] = []
	var looks: Array = Person.CHARS + [Person.INSPECTOR, Person.BOMBER, Person.customer(3, true), Person.customer(1), Person.customer(4), Person.customer(5)]
	for i in looks.size():
		var holder := Node3D.new()
		add_child(holder)
		holder.position = Vector3(-4.5 + i, 0, 10)
		var p := Person.new()
		holder.add_child(p)
		p.build(looks[i])
		p.pose = [Person.WALK, Person.CARRY, Person.WALK, Person.COOK, Person.WALK, Person.WALK, Person.ZOMBIE_WALK, Person.WALK, Person.VOMIT, Person.SCARED][i]
		p.speed = 3.0 if i in [0, 7] else 0.0
		people.append(p)
	for i in 4:
		Geo.put(self, Props.cart(i, Rules.COLORS[i]), Vector3(-4.8 + 3.2 * i, 0, 5))
	Geo.put(self, Props.mesh("truck"), Vector3(15, 0, -2))
	for i in Person.LOOKS:  # everybody, in two rows out in the open
		people.append(_stand(Person.customer(i), Vector3(200 + (i % 18) * 0.7, 0, 2.2 * (i / 18)), Person.WALK))
	var poses: Array[int] = [Person.WALK, Person.WALK, Person.CARRY, Person.VOMIT, Person.SQUAT, Person.SCARED, Person.ZOMBIE_WALK, Person.DEAD]
	for i in poses.size() * 2:
		var p := _stand(Person.customer([1, 19, 12, 17, 7, 27, 21, 6][i % 8], i % 8 == 6), Vector3(230 + (i % 8) * 1.4, 0, 30.0 * (i / 8)), poses[i % 8])
		p.get_parent().rotation.y = PI / 2 if i >= 8 else 0.0
		p.speed = 3.5 if i % 8 in [1, 5, 6] else 0.0
		people.append(p)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 75
	for i in 40:
		for p in people:
			p.animate(0.03)
		await get_tree().process_frame
	var shots := [["people", Vector3(0, 1.4, 6.7), Vector3(0, 1.0, 10), 11.0], ["carts", Vector3(0, 1.9, 0.2), Vector3(0, 1.3, 5), 14.0], ["cook", Vector3(-4.8, 1.65, 6.3), Vector3(-4.8, 1.05, 4.8), 12.0], ["cook2", Vector3(-1.6, 1.65, 6.3), Vector3(-1.6, 1.05, 4.8), 12.0],
		["street", Vector3(-20, 1.7, 9), Vector3(30, 3, -4), 10.0], ["subway", Vector3(3.5, 1.9, -10.6), Vector3(10, 0.6, -7.6), 15.0], ["alley", Vector3(-24, 1.7, -9), Vector3(-24, 1.6, -25), 13.0], ["corner", Vector3(36, 1.7, 10), Vector3(56, 2, -4), 17.7],
		["theater_night", Vector3(24, 1.7, 0), Vector3(34, 4, -12), 23.0], ["street_night", Vector3(-20, 1.7, 9), Vector3(30, 3, -4), 22.0], ["above", Vector3(-30, 45, 48), Vector3(0, 0, 0), 11.0], ["truck", Vector3(10, 1.8, -7), Vector3(15, 1.6, -2), 10.0],
		["everyone", Vector3(205.6, 3.2, -6.6), Vector3(205.6, 0.75, 1), 11.0], ["poses", Vector3(234.9, 1.7, -5.4), Vector3(234.9, 0.95, 0), 11.0], ["poses_side", Vector3(234.9, 1.7, 24.6), Vector3(234.9, 0.95, 30), 11.0]]
	for s: Array in shots:
		cam.look_at_from_position(s[1], s[2])
		cam.far = 300
		town.set_hour(s[3])
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/g_%s.png" % [out, s[0]])
	get_tree().quit()


func _stand(look: Dictionary, at: Vector3, pose: int) -> Person:
	var holder := Node3D.new()
	add_child(holder)
	holder.position = at
	var p := Person.new()
	holder.add_child(p)
	p.build(look)
	p.pose = pose as int
	return p
