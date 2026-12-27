class_name Town
## The market square. Only the floor, walls, corner buildings, crates and bins are solid.

const SAND := Color(0.82, 0.69, 0.47)
const STONE := Color(0.76, 0.62, 0.42)
const DARK := Color(0.16, 0.12, 0.09)
const WOOD := Color(0.62, 0.43, 0.24)


static func build(root: Node3D, bins: Array[Vector3]) -> void:
	_light(root)
	Box.solid(root, Vector3(50, 1, 50), Vector3(0, -0.5, 0), SAND, "paving", 0.35)

	# Each side is built facing +Z, then turned around the square.
	for turn in 4:
		var side := Node3D.new()
		side.rotation.y = turn * PI / 2
		root.add_child(side)
		_wall(side)
	var plaster: Array[Color] = [Color(0.86, 0.72, 0.5), Color(0.8, 0.55, 0.38), Color(0.62, 0.66, 0.6), Color(0.9, 0.82, 0.62)]
	var index := 0
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_building(root, Vector3(18 * x, 0, 18 * z), x, z, plaster[index])
			index += 1
	for bin in bins:
		_dumpster(root, bin)


static func _light(root: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_color = Color(1.0, 0.92, 0.75)
	sun.light_energy = 1.1
	root.add_child(sun)
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.32, 0.52, 0.78)
	sky.sky_horizon_color = Color(0.85, 0.8, 0.68)
	sky.ground_horizon_color = Color(0.85, 0.8, 0.68)
	sky.ground_bottom_color = Color(0.5, 0.42, 0.3)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_SKY
	world.environment.sky = Sky.new()
	world.environment.sky.sky_material = sky
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.55, 0.53, 0.56)
	root.add_child(world)


static func _wall(side: Node3D) -> void:
	Box.solid(side, Vector3(50, 5, 1), Vector3(0, 2.5, -25), STONE, "brick")
	Box.mesh(side, Vector3(50, 0.35, 1.3), Vector3(0, 5.15, -25), STONE.lightened(0.2))
	Box.mesh(side, Vector3(50, 0.6, 0.1), Vector3(0, 0.3, -24.45), STONE.darkened(0.3), "brick")
	# Archway the customers walk in through.
	Box.mesh(side, Vector3(3.2, 3.4, 0.1), Vector3(0, 1.7, -24.45), DARK)
	for x: float in [-1.85, 1.85]:
		Box.mesh(side, Vector3(0.5, 3.8, 0.4), Vector3(x, 1.9, -24.35), STONE.lightened(0.15), "brick")
	Box.mesh(side, Vector3(4.4, 0.55, 0.5), Vector3(0, 3.9, -24.3), STONE.lightened(0.15))
	# Crates and barrels, kept away from the archway.
	for spot: Vector3 in [Vector3(-10, 0.7, -23.7), Vector3(-8.5, 0.55, -23.8), Vector3(9, 0.7, -23.7)]:
		var size := spot.y * 2.0
		Box.solid(side, Vector3(size, size, size), spot, WOOD, "crate", 1.0 / size)
	Box.solid(side, Vector3(0.9, 0.9, 0.9), Vector3(-9.8, 1.85, -23.7), WOOD.lightened(0.1), "crate", 1.0 / 0.9)
	for x: float in [10.6, 11.5]:
		Box.cylinder(side, 0.42, 1.2, Vector3(x, 0.6, -23.9), Color(0.35, 0.45, 0.4), "metal")
	# Rooftops beyond the wall.
	for house: Array in [[-17.0, 9.0, 8.0], [-4.0, 7.0, 11.0], [8.0, 11.0, 7.0], [19.0, 8.0, 9.0]]:
		Box.mesh(side, Vector3(house[2], house[1], 5), Vector3(house[0], house[1] / 2, -30), SAND.darkened(0.12), "brick", 0.35)
		Box.mesh(side, Vector3(house[2] + 0.5, 0.4, 5.5), Vector3(house[0], house[1] + 0.2, -30), STONE.darkened(0.2))
		for x: float in [-2.0, 2.0]:
			Box.mesh(side, Vector3(1.1, 1.4, 0.1), Vector3(house[0] + x, house[1] - 1.5, -27.45), DARK)


## Two-storey corner shop. Windows and doors go on the two faces that look into the square.
static func _building(root: Node3D, at: Vector3, x: float, z: float, color: Color) -> void:
	Box.solid(root, Vector3(8, 6, 8), at + Vector3(0, 3, 0), color, "grain", 0.3)
	Box.mesh(root, Vector3(8.5, 0.4, 8.5), at + Vector3(0, 6.2, 0), color.darkened(0.3))
	Box.mesh(root, Vector3(8.1, 0.8, 8.1), at + Vector3(0, 0.4, 0), color.darkened(0.35), "brick")
	for facing: Vector3 in [Vector3(-x, 0, 0), Vector3(0, 0, -z)]:
		var face := Node3D.new()
		face.position = at + facing * 4.0
		face.rotation.y = atan2(facing.x, facing.z)
		root.add_child(face)
		for offset: float in [-2.2, 2.2]:
			Box.mesh(face, Vector3(1.5, 1.6, 0.1), Vector3(offset, 4.3, 0.04), DARK)
			Box.mesh(face, Vector3(1.8, 0.15, 0.3), Vector3(offset, 3.45, 0.1), color.lightened(0.2))
			for shutter: float in [-1.0, 1.0]:
				Box.mesh(face, Vector3(0.45, 1.6, 0.1), Vector3(offset + shutter, 4.3, 0.1), Color(0.25, 0.42, 0.4), "wood", 1.0)
		Box.mesh(face, Vector3(1.6, 2.7, 0.1), Vector3(-1.8, 1.35, 0.06), WOOD.darkened(0.25), "wood", 1.0)
		Box.mesh(face, Vector3(2.4, 1.5, 0.1), Vector3(1.6, 1.7, 0.06), Color(0.25, 0.35, 0.42), "metal")
		var awning := Box.mesh(face, Vector3(3.2, 0.1, 1.2), Vector3(1.6, 2.8, 0.55), Color(0.75, 0.3, 0.2), "stripes", 1.0)
		awning.rotation.x = 0.35


static func _dumpster(root: Node3D, at: Vector3) -> void:
	var green := Color(0.3, 0.45, 0.28)
	Box.solid(root, Vector3(1.4, 1.1, 1.1), at + Vector3(0, 0.6, 0), green, "metal", 0.8)
	var lid := Box.mesh(root, Vector3(1.45, 0.08, 0.9), at + Vector3(0, 1.45, -0.55), green.darkened(0.3), "metal")
	lid.rotation.x = 1.0
	for junk: Array in [[-0.35, 0.1, Color(0.7, 0.65, 0.55)], [0.25, -0.15, Color(0.6, 0.3, 0.2)], [0.05, 0.2, Color(0.8, 0.75, 0.3)]]:
		var bag := Box.mesh(root, Vector3(0.45, 0.3, 0.4), at + Vector3(junk[0], 1.22, junk[1]), junk[2])
		bag.rotation = Vector3(junk[0], junk[1] * 6.0, 0.3)
	Box.label(root, at + Vector3(0, 2.0, 0), "SCRAPS", 40)
