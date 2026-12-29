class_name Props
## Models for everything people hold, eat, drive or trip over. Meshes are built once and shared.

const STEEL := Color(0.75, 0.76, 0.78)
const DARK := Color(0.25, 0.25, 0.27)
const WOODY := Color(0.85, 0.72, 0.58)

const OWNERS: Array[String] = ["frank", "lee", "raj", "fizz"]

static var _cache := {}


static func mesh(name: String) -> ArrayMesh:
	if not _cache.has(name):
		_cache[name] = model(name).build()
	return _cache[name]


static func model(name: String) -> Geo:
	var g := Geo.new()
	var parts := name.split(":")
	var n := int(parts[1]) if parts.size() > 1 else 0
	for called: String in ["dish_" + OWNERS[mini(n, 3)] if parts[0] == "dish" else name.replace(":", "_"), parts[0]]:
		var made := Geo.made(called)
		if made:
			return made
	g.asset = "dish_" + OWNERS[n] if parts[0] == "dish" else parts[0]
	_build(g, parts[0], n)
	return g


static func _build(g: Geo, name: String, n: int) -> void:
	match name:
		"crate":
			var tint: Color = Rules.TIER_COLORS[n].lerp(Color.WHITE, 0.35)
			g.box("crate", Vector3(0.52, 0.06, 0.4), Vector3(0, 0.03, 0), tint, 0.0)
			for z: float in [-0.19, 0.19]:
				g.box("crate", Vector3(0.52, 0.28, 0.03), Vector3(0, 0.16, z), tint, 0.0)
			for x: float in [-0.25, 0.25]:
				g.box("crate", Vector3(0.03, 0.28, 0.4), Vector3(x, 0.16, 0), tint, 0.0)
			if n == 1:
				g.box("trash", Vector3(0.47, 0.14, 0.35), Vector3(0, 0.22, 0), Color(1.2, 1.2, 1.1), 2.0, Vector3(0.05, 0, 0.08), Vector2(0.8, 0.8))
			for i in (9 if n > 1 else 3):
				var at := Vector3(-0.16 + 0.16 * (i % 3), 0.27 + 0.03 * (i % 2), -0.11 + 0.11 * (i / 3))
				var c: Color = [Color(0.6, 0.5, 0.35), Color(0.5, 0.42, 0.3), [Color(1.0, 0.5, 0.35), Color(1.0, 0.85, 0.35), Color(0.55, 0.85, 0.3)][i % 3], Color(0.7, 0.2, 0.2)][n]
				if i % 3 == 1:
					g.box("food", Vector3(0.13, 0.15, 0.08), at, c, 3.0, Vector3(0.2, i, 0.25))
				else:
					g.ball("food", Vector3(0.09, 0.075, 0.075), at, c, 6)
		"sausage":
			g.loft("food", [[-0.2, 0.014, 0.014], [-0.17, 0.042, 0.042], [0.0, 0.05, 0.05], [0.17, 0.042, 0.042], [0.2, 0.014, 0.014]], 7, Vector3.ZERO, Color.WHITE, Vector2(1, 3), Vector3(PI / 2, 0, 0))
		"noodles":
			for i in 5:
				g.ball("food", Vector3(0.055, 0.03, 0.055), Vector3(sin(i * 1.26) * 0.05, 0.01 * (i % 2), cos(i * 1.26) * 0.05), Color.WHITE, 6)
		"dough":
			g.loft("food", [[-0.012, 0.13, 0.15, 0.01], [0.012, 0.135, 0.16, 0.01], [0.022, 0.09, 0.1, 0.01]], 9)
		"ball":
			g.ball("food", Vector3(0.056, 0.044, 0.056), Vector3.ZERO, Color.WHITE, 7)
		"log":  # you know what this is
			g.crease = 1.0; g.boxy = 0.45
			g.loft("food", [[-0.1, 0.008, 0.008], [-0.085, 0.024, 0.026], [-0.05, 0.032, 0.03, 0.004], [-0.01, 0.028, 0.03], [0.03, 0.034, 0.032, -0.003], [0.075, 0.026, 0.026], [0.1, 0.009, 0.009, 0.006]], 6, Vector3.ZERO, Color(0.42, 0.25, 0.12))
		"bead":
			g.ball("grain", Vector3(1, 1, 1), Vector3.ZERO, Color.WHITE, 4)
		"fill":
			g.box("broth", Vector3(1, 1, 1), Vector3(0, 0.5, 0), Color.WHITE)
		"liquid":
			g.box("broth", Vector3(2, 0.004, 2), Vector3.ZERO, Color.WHITE, 0.5)
		"cup":
			g.loft("cloth", [[0.0, 0.038, 0.038], [0.15, 0.055, 0.055]], 9, Vector3.ZERO, Color(0.95, 0.95, 1.0), Vector2(2, 1))
			g.loft("cloth", [[0.05, 0.047, 0.047], [0.1, 0.052, 0.052]], 9, Vector3.ZERO, Color(0.85, 0.25, 0.2), Vector2(2, 1), Vector3.ZERO, false)
		"dish":
			_dish(g, n)
		"bottle":
			var c: Color = [Color(0.85, 0.12, 0.08), Color(0.98, 0.75, 0.08)][n]
			g.loft("grain", [[0, 0.042, 0.042], [0.02, 0.046, 0.046], [0.15, 0.044, 0.044], [0.18, 0.022, 0.022], [0.2, 0.02, 0.02], [0.27, 0.005, 0.005]], 8, Vector3.ZERO, c)
			g.box("cloth", Vector3(0.065, 0.07, 0.096), Vector3(0, 0.085, 0), Color(1, 0.98, 0.9))
		"bowl":
			g.loft("grain", [[0, 0.05, 0.05], [0.05, 0.1, 0.1], [0.075, 0.115, 0.115]], 9, Vector3.ZERO, Color(0.85, 0.87, 0.9), Vector2.ONE, Vector3.ZERO, true)
			g.loft("food", [[0.06, 0.1, 0.1], [0.08, 0.1, 0.1]], 9, Vector3.ZERO, [Color(0.35, 0.65, 0.2), Color(1.0, 0.9, 0.7), Color(0.95, 0.5, 0.08), Color(0.35, 0.7, 0.2), Color(0.75, 0.92, 1.0), Color(1.0, 0.88, 0.2)][n])
			for i in 5:
				var at := Vector3(sin(i * 1.26) * 0.05, 0.095, cos(i * 1.26) * 0.05)
				match n:
					0: g.box("food", Vector3(0.02, 0.02, 0.05), at, Color(0.4, 0.8, 0.3), 1.0, Vector3(0, i, 0.3))
					1: g.ball("food", Vector3(0.035, 0.045, 0.035), at, Color(1.0, 0.93, 0.82), 6)
					4: g.box("grain", Vector3(0.045, 0.045, 0.045), at, Color(0.85, 0.97, 1.05), 1.0, Vector3(i, i, 0))
					5: g.ball("food", Vector3(0.035, 0.03, 0.03), at, Color(1.05, 0.9, 0.15), 6)
		"tongs":
			for s: float in [-1.0, 1.0]:
				g.box("metal", Vector3(0.012, 0.016, 0.34), Vector3(s * 0.022, 0, -0.16), STEEL, 2.0, Vector3(0, s * 0.07, 0))
		"ladle":
			g.box("metal", Vector3(0.016, 0.016, 0.36), Vector3(0, 0, -0.16), STEEL, 2.0)
			g.loft("metal", [[-0.05, 0.03, 0.03], [0.0, 0.06, 0.06]], 8, Vector3(0, 0, -0.38), STEEL)
		"peel":
			g.box("wood", Vector3(0.025, 0.025, 0.4), Vector3(0, 0, -0.14), WOODY, 4.0)
			g.box("metal", Vector3(0.15, 0.01, 0.17), Vector3(0, 0, -0.4), STEEL, 3.0)
		"can":
			g.loft("metal", [[-0.075, 0.03, 0.03], [-0.065, 0.036, 0.036], [0.065, 0.036, 0.036], [0.075, 0.03, 0.03]], 9, Vector3.ZERO, Color(0.4, 0.65, 1.2))
			g.loft("cloth", [[-0.03, 0.037, 0.037], [0.035, 0.037, 0.037]], 9, Vector3.ZERO, Color(0.95, 0.35, 0.2), Vector2(2, 1), Vector3.ZERO, false)
		"bigsausage":  # one link of the floppy sword
			g.loft("food", [[0.0, 0.05, 0.05], [0.06, 0.062, 0.062], [0.2, 0.066, 0.066], [0.24, 0.055, 0.055]], 8, Vector3.ZERO, Color(0.85, 0.32, 0.18), Vector2(1, 2), Vector3(-PI / 2, 0, 0))
		"longsausage":  # the same as others see it
			g.loft("food", [[0.0, 0.05, 0.05], [0.08, 0.066, 0.066], [0.7, 0.07, 0.07, 0.05], [1.3, 0.066, 0.066, 0.16], [1.45, 0.03, 0.03, 0.2]], 8, Vector3.ZERO, Color(0.85, 0.32, 0.18), Vector2(1, 6), Vector3(-PI / 2, 0, 0))
		"noodlelink":
			g.loft("food", [[0.0, 0.018, 0.018], [0.26, 0.018, 0.018]], 6, Vector3.ZERO, Color(1.0, 0.88, 0.55), Vector2(1, 3), Vector3(-PI / 2, 0, 0))
		"gaspipe":
			g.ball("metal", Vector3(0.07, 0.09, 0.07), Vector3(0, -0.02, -0.06), Color(0.95, 0.6, 0.2))
			g.cylinder("metal", 0.02, 0.12, Vector3(0, 0.09, -0.06), STEEL)
		"pistol":
			g.box("metal", Vector3(0.034, 0.045, 0.24), Vector3(0, 0.03, -0.1), DARK, 3.0)
			g.box("metal", Vector3(0.026, 0.025, 0.19), Vector3(0, -0.004, -0.09), Color(0.35, 0.35, 0.38), 3.0)
			g.box("wood", Vector3(0.032, 0.12, 0.05), Vector3(0, -0.05, 0.0), Color(0.55, 0.4, 0.3), 5.0, Vector3(0.25, 0, 0))
			g.box("metal", Vector3(0.008, 0.012, 0.012), Vector3(0, 0.058, -0.21), DARK)
		"rocket":
			g.cylinder("metal", 0.055, 0.85, Vector3(0, 0.05, -0.12), Color(0.42, 0.48, 0.32), 9, -1.0, Vector3(PI / 2, 0, 0))
			g.cylinder("metal", 0.075, 0.1, Vector3(0, 0.05, 0.34), Color(0.35, 0.4, 0.28), 9, 0.055, Vector3(-PI / 2, 0, 0))
			g.cylinder("metal", 0.065, 0.2, Vector3(0, 0.05, -0.62), Color(0.8, 0.25, 0.18), 9, 0.01, Vector3(-PI / 2, 0, 0))
			g.box("wood", Vector3(0.035, 0.13, 0.05), Vector3(0, -0.06, -0.05), Color(0.5, 0.36, 0.26), 4.0)
		"shell":
			g.cylinder("metal", 0.06, 0.4, Vector3.ZERO, Color(0.45, 0.5, 0.35), 8, -1.0, Vector3(PI / 2, 0, 0))
			g.cylinder("metal", 0.065, 0.16, Vector3(0, 0, -0.27), Color(0.85, 0.25, 0.18), 8, 0.01, Vector3(-PI / 2, 0, 0))
		"mine":
			g.cylinder("metal", 0.2, 0.07, Vector3(0, 0.035, 0), Color(0.5, 0.52, 0.36), 10, 0.17)
			g.cylinder("metal", 0.06, 0.04, Vector3(0, 0.085, 0), Color(0.9, 0.2, 0.15), 8)
		"fast":
			g.loft("food", [[0, 0.02, 0.02, 0.1], [0.12, 0.05, 0.05, 0.02], [0.3, 0.075, 0.075], [0.36, 0.03, 0.03]], 8, Vector3.ZERO, Color(1.0, 0.18, 0.08))
			g.cylinder("food", 0.014, 0.12, Vector3(0, 0.41, 0), Color(0.3, 0.65, 0.2), 6)
		"storage":
			g.box("crate", Vector3(0.38, 0.38, 0.38), Vector3(0, 0.2, 0), Color(1.1, 0.95, 0.75), 0.0)
			g.box("cloth", Vector3(0.4, 0.06, 0.4), Vector3(0, 0.2, 0), Color(0.3, 0.55, 0.95))
		"price":
			g.cylinder("metal", 0.2, 0.05, Vector3(0, 0.22, 0), Color(1.25, 0.95, 0.25), 12, -1.0, Vector3(PI / 2, 0, 0))
			g.box("metal", Vector3(0.04, 0.24, 0.06), Vector3(0, 0.22, 0), Color(0.9, 0.62, 0.1))
			g.box("metal", Vector3(0.14, 0.035, 0.06), Vector3(0, 0.27, 0), Color(0.9, 0.62, 0.1), 1.0, Vector3(0, 0, 0.3))
			g.box("metal", Vector3(0.14, 0.035, 0.06), Vector3(0, 0.17, 0), Color(0.9, 0.62, 0.1), 1.0, Vector3(0, 0, 0.3))
		"bomb":
			g.ball("rubber", Vector3(0.17, 0.17, 0.17), Vector3(0, 0, 0), Color(1.0, 1.0, 1.1), 10)
			g.cylinder("metal", 0.05, 0.05, Vector3(0, 0.17, 0), DARK)
			g.cylinder("cloth", 0.012, 0.12, Vector3(0.02, 0.24, 0), Color(0.9, 0.8, 0.6), 5, -1.0, Vector3(0, 0, -0.4))
		"heap":
			for i in 9:
				var a := i * 2.4
				g.ball("food", Vector3(0.12 + 0.04 * (i % 3), 0.08, 0.1), Vector3(sin(a), 0, cos(a)) * (0.09 * (i % 4)) + Vector3(0, 0.05 + 0.02 * (i % 3), 0), [Color(0.62, 0.08, 0.07), Color(0.8, 0.28, 0.25), Color(0.45, 0.04, 0.05)][i % 3], 7)
			g.xf = Transform3D(Basis.from_euler(Vector3(0.2, 0.6, 0)), Vector3(0.12, 0.1, -0.1))
			_giblet(g, 1)
			g.xf = Transform3D(Basis.from_euler(Vector3(-1.2, 0.2, 0.5)), Vector3(-0.2, 0.16, 0.05))
			_giblet(g, 3)
			g.xf = Transform3D.IDENTITY
		"giblet":
			_giblet(g, n)
		"stump":  # where something came off, one metre across
			g.ball("food", Vector3(1.0, 0.5, 1.0), Vector3.ZERO, Color(0.55, 0.05, 0.04), 7)
			for i in 5:
				g.ball("food", Vector3(0.36, 0.3, 0.34), Vector3(0.58 * cos(i * 1.26), 0.3 + 0.12 * (i % 2), 0.58 * sin(i * 1.26)), [Color(0.75, 0.14, 0.11), Color(0.88, 0.45, 0.4), Color(0.6, 0.06, 0.05)][i % 3], 5)
			g.cylinder("grain", 0.24, 0.9, Vector3(0.06, 0.6, 0), Color(0.95, 0.9, 0.78), 6, 0.2, Vector3(0.12, 0, 0.15))
		"clipboard":
			g.box("wood", Vector3(0.2, 0.28, 0.015), Vector3(0, 0.02, -0.06), Color(0.8, 0.6, 0.42), 4.0, Vector3(-0.6, 0, 0))
			g.box("cloth", Vector3(0.17, 0.23, 0.018), Vector3(0, 0.015, -0.058), Color(1.05, 1.05, 1.0), 4.0, Vector3(-0.6, 0, 0))
		"truck":
			_truck(g)
		"car":
			_car(g, [Color(0.75, 0.25, 0.2), Color(0.35, 0.5, 0.65), Color(0.85, 0.8, 0.65), Color(0.35, 0.45, 0.35), Color(0.85, 0.65, 0.2)][n])
		"plane":  # Frank's ultimate: a hot dog the size of a bus, with wings. Front to -Z
			var lie := Vector3(PI / 2, 0, 0)
			var red := Color(0.92, 0.2, 0.15)
			for x: float in [-1.0, 1.0]:
				g.loft("food", [[-4.1, 0.3, 0.4], [-3.7, 0.75, 0.9], [-2.6, 0.95, 1.1], [2.6, 0.95, 1.1], [3.7, 0.75, 0.9], [4.1, 0.3, 0.4]], 10, Vector3(x * 0.72, -0.25, 0), Color(1.0, 0.72, 0.38), Vector2(3, 4), lie)
				# Wings and a tail out of diner napkins, red with a white stripe.
				for part: Array in [[Vector3(4.4, 0.14, 1.9), Vector3(x * 3.5, 0.1, -0.8), Vector3(0, x * -0.16, x * 0.08)], [Vector3(1.9, 0.12, 1.0), Vector3(x * 1.2, 0.5, 4.5), Vector3(0, x * -0.2, 0)]]:
					g.box("cloth", part[0], part[1], red, 0.5, part[2])
					g.box("cloth", part[0] * Vector3(1.01, 1.15, 0.26), part[1], Color(1.0, 0.98, 0.92), 0.5, part[2])
			g.box("cloth", Vector3(0.12, 1.7, 1.1), Vector3(0, 1.3, 4.5), red, 0.5, Vector3(-0.25, 0, 0))
			g.loft("food", [[-5.3, 0.12, 0.12], [-5.1, 0.42, 0.42], [-4.6, 0.66, 0.66], [-3.5, 0.76, 0.76], [3.5, 0.76, 0.76], [4.6, 0.66, 0.66], [5.1, 0.42, 0.42], [5.3, 0.12, 0.12]], 12, Vector3(0, 0.45, 0), Color(0.82, 0.32, 0.17), Vector2(2, 5), lie)
			for i in 11:  # mustard
				g.box("food", Vector3(1.05, 0.16, 0.26), Vector3(0, 1.2, -3.6 + 0.72 * i), Color(1.0, 0.82, 0.05), 1.0, Vector3(0, 0.75 if i % 2 else -0.75, 0))
			g.ball("metal", Vector3(0.24, 0.24, 0.3), Vector3(0, 0.45, -5.35), STEEL)
			for s: float in [-1.0, 1.0]:  # the propeller is two forks
				g.box("metal", Vector3(0.14, 1.1, 0.06), Vector3(0, 0.45 + s * 0.7, -5.45), STEEL)
				g.box("metal", Vector3(0.46, 0.14, 0.06), Vector3(0, 0.45 + s * 1.25, -5.45), STEEL)
				for x: float in [-0.19, 0.0, 0.19]:
					g.box("metal", Vector3(0.08, 0.55, 0.06), Vector3(x, 0.45 + s * 1.55, -5.45), STEEL)
		_:
			push_error("No model called " + name)


static func _giblet(g: Geo, n: int) -> void:
	match n:
		0:  # meat
			g.ball("food", Vector3(0.09, 0.06, 0.07), Vector3.ZERO, Color(0.68, 0.1, 0.08), 6)
			g.ball("food", Vector3(0.05, 0.05, 0.06), Vector3(0.05, 0.02, 0.02), Color(0.88, 0.5, 0.45), 6)
		1:  # bone
			g.cylinder("grain", 0.018, 0.24, Vector3.ZERO, Color(0.95, 0.9, 0.78), 6, -1.0, Vector3(0, 0, PI / 2))
			for s: float in [-1.0, 1.0]:
				g.ball("grain", Vector3(0.03, 0.028, 0.03), Vector3(0.12 * s, 0.014, 0.012), Color(0.95, 0.9, 0.78), 6)
				g.ball("grain", Vector3(0.03, 0.028, 0.03), Vector3(0.12 * s, -0.01, -0.014), Color(0.95, 0.9, 0.78), 6)
			g.ball("food", Vector3(0.06, 0.035, 0.035), Vector3(-0.05, 0, 0), Color(0.68, 0.1, 0.08), 6)
		2:  # guts
			for i in 7:
				g.ball("food", Vector3(0.05, 0.035, 0.035), Vector3(-0.15 + 0.05 * i, 0.02 * sin(i * 1.9), 0.045 * cos(i * 1.7)), Color(0.9, 0.5, 0.48), 6)
		3:  # hand
			g.box("grain", Vector3(0.075, 0.03, 0.09), Vector3.ZERO, Color(0.9, 0.7, 0.55))
			for i in 4:
				g.box("grain", Vector3(0.015, 0.02, 0.07), Vector3(-0.028 + 0.019 * i, 0.004, -0.075), Color(0.9, 0.7, 0.55), 1.0, Vector3(-0.3, 0, 0))
			g.ball("food", Vector3(0.035, 0.022, 0.03), Vector3(0, 0, 0.055), Color(0.6, 0.06, 0.06), 6)
		4:  # eye
			g.ball("grain", Vector3(0.045, 0.045, 0.045), Vector3.ZERO, Color(1.05, 1.03, 0.98), 8)
			g.ball("grain", Vector3(0.022, 0.022, 0.01), Vector3(0, 0, -0.04), Color(0.2, 0.35, 0.5), 6)
		5:  # boot, still occupied
			g.box("grain", Vector3(0.1, 0.09, 0.25), Vector3.ZERO, Color(0.24, 0.17, 0.12), 1.0, Vector3.ZERO, Vector2(0.8, 0.75))
			g.cylinder("food", 0.04, 0.08, Vector3(0, 0.07, 0.06), Color(0.68, 0.1, 0.08), 7)


## Finished food. Toppings are added separately so they can be switched on.
static func _dish(g: Geo, who: int) -> void:
	match who:
		Rules.FRANK:
			var bun := Color(1.0, 0.72, 0.38)
			for s: float in [-1.0, 1.0]:
				g.loft("food", [[-0.14, 0.015, 0.02], [-0.11, 0.035, 0.04], [0.11, 0.035, 0.04], [0.14, 0.015, 0.02]], 7, Vector3(s * 0.035, 0.035, 0), bun, Vector2.ONE, Vector3(PI / 2, 0, 0))
			g.loft("food", [[-0.16, 0.01, 0.01], [-0.14, 0.026, 0.026], [0.14, 0.026, 0.026], [0.16, 0.01, 0.01]], 7, Vector3(0, 0.06, 0), Color(0.78, 0.34, 0.18), Vector2.ONE, Vector3(PI / 2, 0, 0))
		Rules.LEE:
			g.loft("grain", [[0, 0.05, 0.05], [0.05, 0.095, 0.095], [0.085, 0.11, 0.11]], 9, Vector3.ZERO, Color(0.95, 0.96, 1.0))
			g.loft("cloth", [[0.055, 0.1, 0.1], [0.07, 0.106, 0.106]], 9, Vector3.ZERO, Color(0.25, 0.4, 0.8), Vector2.ONE, Vector3.ZERO, false)
			g.cylinder("broth", 0.1, 0.012, Vector3(0, 0.082, 0), Color(0.85, 0.55, 0.25), 9)
			for i in 4:
				g.ball("food", Vector3(0.045, 0.022, 0.045), Vector3(sin(i * 1.57) * 0.04, 0.095, cos(i * 1.57) * 0.04), Color(1.0, 0.86, 0.5), 6)
		Rules.RAJ:
			g.cylinder("metal", 0.14, 0.015, Vector3(0, 0.008, 0), STEEL, 10)
			g.loft("food", [[0.015, 0.1, 0.12, 0.01], [0.035, 0.105, 0.125, 0.01], [0.045, 0.06, 0.07, 0.01]], 9, Vector3(-0.02, 0, 0), Color(0.98, 0.78, 0.48))
		Rules.FIZZ:
			g.loft("cloth", [[0.0, 0.04, 0.04], [0.16, 0.058, 0.058]], 9, Vector3.ZERO, Color(0.95, 0.95, 1.0))
			g.loft("cloth", [[0.05, 0.048, 0.048], [0.11, 0.055, 0.055]], 9, Vector3.ZERO, Color(0.25, 0.45, 0.9), Vector2(2, 1), Vector3.ZERO, false)
			g.cylinder("broth", 0.053, 0.01, Vector3(0, 0.155, 0), Color(0.6, 0.28, 0.12), 9)
			g.cylinder("cloth", 0.007, 0.16, Vector3(0.025, 0.2, 0), Color(1.0, 0.4, 0.35), 5, -1.0, Vector3(0, 0, -0.2))


static func topping(who: int, which: int) -> ArrayMesh:
	var key := "top/%d/%d" % [who, which]
	if _cache.has(key):
		return _cache[key]
	var g := Geo.new()
	g.asset = "dish_" + OWNERS[who]
	var i := who * 2 + which
	match i:
		0, 1:
			for k in 7:
				g.box("food", Vector3(0.012, 0.012, 0.045), Vector3((0.014 if k % 2 else -0.014) + (0.012 if i else -0.012), 0.09, -0.11 + 0.036 * k), Color(0.95, 0.1, 0.05) if i == 0 else Color(1.0, 0.82, 0.05), 1.0, Vector3(0, 0.7 if k % 2 else -0.7, 0))
		2:
			for k in 7:
				g.cylinder("food", 0.012, 0.012, Vector3(sin(k * 2.4) * 0.06, 0.115, cos(k * 2.4) * 0.05), Color(0.35, 0.85, 0.25), 6)
		3:
			g.ball("food", Vector3(0.036, 0.02, 0.03), Vector3(0.03, 0.115, -0.02), Color(1.1, 1.1, 1.05))
			g.ball("food", Vector3(0.018, 0.012, 0.018), Vector3(0.03, 0.13, -0.02), Color(1.1, 0.6, 0.1))
		4:
			g.ball("food", Vector3(0.06, 0.015, 0.05), Vector3(-0.03, 0.05, 0.03), Color(1.0, 0.5, 0.05))
		5:
			g.ball("food", Vector3(0.05, 0.015, 0.045), Vector3(0.0, 0.052, -0.05), Color(0.35, 0.75, 0.15))
		6:
			for k in 3:
				g.box("grain", Vector3(0.03, 0.03, 0.03), Vector3(sin(k * 2.1) * 0.025, 0.165, cos(k * 2.1) * 0.025), Color(0.85, 0.97, 1.05), 1.0, Vector3(k, k, 0))
		7:
			g.cylinder("food", 0.032, 0.01, Vector3(-0.045, 0.17, 0), Color(1.05, 0.9, 0.15), 9, -1.0, Vector3(PI / 2, 0, 0.2))
	_cache[key] = g.build()
	return _cache[key]


static func _wheel(g: Geo, at: Vector3, r: float) -> void:
	g.cylinder("rubber", r, 0.24, at, Color(1, 1, 1), 10, -1.0, Vector3(0, 0, PI / 2))
	g.cylinder("metal", r * 0.55, 0.26, at, STEEL, 8, -1.0, Vector3(0, 0, PI / 2))


static func _truck(g: Geo) -> void:
	var green := Color(0.35, 0.6, 0.42)
	for z: float in [-2.1, 1.7]:
		for x: float in [-0.95, 0.95]:
			_wheel(g, Vector3(x, 0.45, z), 0.45)
	g.box("metal", Vector3(1.7, 0.25, 5.6), Vector3(0, 0.62, 0), DARK)
	g.box("metal", Vector3(2.2, 2.2, 3.7), Vector3(0, 1.85, 0.95), Color(0.98, 0.96, 0.9), 0.4)
	g.box("metal", Vector3(2.24, 0.3, 3.74), Vector3(0, 0.95, 0.95), green, 0.5)
	g.box("metal", Vector3(2.05, 1.0, 1.7), Vector3(0, 1.15, -1.95), green, 0.5)
	g.box("metal", Vector3(2.0, 0.85, 1.35), Vector3(0, 2.05, -1.8), green, 0.5, Vector3.ZERO, Vector2(0.88, 0.8))
	g.box("rubber", Vector3(1.6, 0.6, 0.06), Vector3(0, 2.05, -2.42), Color(2.2, 2.8, 3.2), 1.0, Vector3(-0.16, 0, 0))
	for x: float in [-0.96, 0.96]:
		g.box("rubber", Vector3(0.06, 0.55, 0.7), Vector3(x, 2.05, -1.8), Color(2.2, 2.8, 3.2), 1.0)
		g.ball("grain", Vector3(0.13, 0.13, 0.06), Vector3(x * 0.78, 1.1, -2.82), Color(1.2, 1.15, 0.9))
		g.box("sign_truck", Vector3(0.04, 0.8, 3.0), Vector3(x * 1.16, 2.1, 0.95), Color.WHITE, 0.0)
	g.box("rubber", Vector3(1.1, 0.35, 0.05), Vector3(0, 1.05, -2.81), Color.WHITE)
	g.box("metal", Vector3(2.1, 0.18, 0.16), Vector3(0, 0.65, -2.88), STEEL)


static func _car(g: Geo, c: Color) -> void:
	for z: float in [-1.3, 1.3]:
		for x: float in [-0.78, 0.78]:
			_wheel(g, Vector3(x, 0.32, z), 0.32)
	g.box("metal", Vector3(1.7, 0.5, 4.1), Vector3(0, 0.62, 0), c, 0.6, Vector3.ZERO, Vector2(0.94, 0.97))
	g.box("rubber", Vector3(1.56, 0.5, 2.3), Vector3(0, 1.1, 0.2), Color(2.0, 2.5, 2.9), 1.0, Vector3.ZERO, Vector2(0.82, 0.66))
	g.box("metal", Vector3(1.32, 0.06, 1.6), Vector3(0, 1.38, 0.2), c, 0.6)
	for x: float in [-1.0, 1.0]:
		g.box("metal", Vector3(0.05, 0.52, 0.09), Vector3(x * 0.71, 1.1, 0.25), c, 1.0, Vector3(0, 0, x * 0.27))
		g.ball("grain", Vector3(0.11, 0.11, 0.05), Vector3(x * 0.58, 0.68, -2.0), Color(1.2, 1.15, 0.95))
		g.box("grain", Vector3(0.24, 0.12, 0.05), Vector3(x * 0.6, 0.7, 2.0), Color(0.8, 0.1, 0.08))
	for z: float in [-2.05, 2.05]:
		g.box("metal", Vector3(1.72, 0.14, 0.14), Vector3(0, 0.45, z), STEEL)


## The cart body. The owner stands at +Z, customers at -Z, the counter is at y = 1.
static func cart(who: int, team: Color) -> ArrayMesh:
	var key := "cart/%d/%s" % [who, team]
	if _cache.has(key):
		return _cache[key]
	var g := Geo.new()
	g.asset = "cart_" + OWNERS[who]
	var paint: Color = [Color(0.86, 0.26, 0.2), Color(0.26, 0.52, 0.42), Color(0.92, 0.56, 0.2), Color(0.28, 0.46, 0.82)][who]
	# Planked body with a painted frame and skirting.
	g.box("wood", Vector3(2.0, 0.5, 0.92), Vector3(0, 0.67, 0), paint.lightened(0.15), 1.0)
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.46, 0.46]:
			g.box("wood", Vector3(0.08, 0.62, 0.08), Vector3(x, 0.66, z), paint.darkened(0.3), 2.0)
	for z: float in [-0.47, 0.47]:
		g.box("wood", Vector3(2.0, 0.07, 0.05), Vector3(0, 0.41, z), paint.darkened(0.3), 2.0)
		g.box("wood", Vector3(2.0, 0.07, 0.05), Vector3(0, 0.89, z), paint.darkened(0.3), 2.0)
	g.box("wood", Vector3(2.2, 0.06, 1.1), Vector3(0, 0.96, 0), WOODY, 1.0)
	g.box("metal", Vector3(2.22, 0.03, 0.03), Vector3(0, 0.96, -0.56), STEEL)
	# Serving shelf facing the customers.
	g.box("wood", Vector3(1.7, 0.035, 0.24), Vector3(0, 1.13, -0.46), WOODY.lightened(0.15), 1.5)
	for x: float in [-0.75, 0, 0.75]:
		g.box("wood", Vector3(0.05, 0.14, 0.16), Vector3(x, 1.05, -0.46), WOODY.darkened(0.2), 2.0)
	# Spoked wheels, axle and push handles.
	for x: float in [-1.09, 1.09]:
		var hub := Vector3(x, 0.36, -0.12)
		for i in 12:
			var a := TAU * i / 12.0
			g.box("wood", Vector3(0.07, 0.05, 0.2), hub + Vector3(0, cos(a), sin(a)) * 0.34, paint.darkened(0.45), 2.0, Vector3(a, 0, 0))
		for i in 4:
			g.box("wood", Vector3(0.035, 0.66, 0.035), hub, WOODY.darkened(0.15), 2.0, Vector3(TAU * i / 8.0, 0, 0))
		g.cylinder("metal", 0.06, 0.13, hub, STEEL, 8, -1.0, Vector3(0, 0, PI / 2))
	g.cylinder("metal", 0.03, 2.1, Vector3(0, 0.36, -0.12), DARK, 6, -1.0, Vector3(0, 0, PI / 2))
	for x: float in [-0.85, 0.85]:
		g.box("wood", Vector3(0.06, 0.36, 0.06), Vector3(x, 0.18, 0.36), WOODY.darkened(0.3), 2.0)
		g.box("wood", Vector3(0.05, 0.05, 0.42), Vector3(x, 0.8, 0.66), WOODY.darkened(0.1), 2.0)
	g.cylinder("wood", 0.025, 1.8, Vector3(0, 0.8, 0.86), WOODY.darkened(0.1), 7, -1.0, Vector3(0, 0, PI / 2))
	# Awning on turned poles: two sloped halves with a scalloped edge in the team colour.
	for x: float in [-0.98, 0.98]:
		for z: float in [-0.44, 0.44]:
			g.cylinder("wood", 0.028, 1.62, Vector3(x, 1.78, z), WOODY, 6)
	for s: float in [-1.0, 1.0]:
		g.box("stripes", Vector3(2.5, 0.04, 0.86), Vector3(0, 2.72, s * 0.39), team.lightened(0.25), 1.0, Vector3(s * 0.32, 0, 0))
		for i in 10:
			g.box("cloth", Vector3(0.25, 0.17, 0.02), Vector3(-1.125 + 0.25 * i, 2.5, s * 0.81), team if i % 2 == 0 else Color(1, 0.96, 0.88), 2.0, Vector3(PI, 0, 0), Vector2(1.0, 1.0))
	g.cylinder("wood", 0.03, 2.5, Vector3(0, 2.86, 0), WOODY, 6, -1.0, Vector3(0, 0, PI / 2))
	var sign_name: String = ["sign_hotdog", "sign_noodle", "sign_naan", "sign_drink"][who]
	g.box(sign_name, Vector3(1.8, 0.45, 0.03), Vector3(0, 0.66, -0.485), Color.WHITE, 0.0)
	g.box("wood", Vector3(1.92, 0.36, 0.05), Vector3(0, 2.36, -0.5), paint.darkened(0.3), 1.0)
	g.box(sign_name, Vector3(1.84, 0.3, 0.07), Vector3(0, 2.36, -0.5), Color.WHITE, 0.0)
	g.cylinder("metal", 0.05, 0.12, Vector3(0.7, 2.52, 0.0), DARK, 6)
	g.ball("grain", Vector3(0.06, 0.07, 0.06), Vector3(0.7, 2.44, 0.0), Color(1.2, 1.1, 0.8))
	# Cooking gear.
	match who:
		Rules.FRANK:
			g.box("metal", Vector3(1.3, 0.1, 0.56), Vector3(-0.2, 1.03, 0.1), DARK, 1.0)
			g.box("coals", Vector3(1.22, 0.02, 0.48), Vector3(-0.2, 1.075, 0.1), Color(0.75, 0.6, 0.55), 1.5)
			for i in 22:
				g.box("metal", Vector3(0.016, 0.014, 0.52), Vector3(-0.8 + 0.057 * i, 1.105, 0.1), Color(0.3, 0.29, 0.29))
			_tub(g)
		Rules.LEE:
			for i in Rules.SLOTS:
				var at := slot_pos(i)
				_sight_glass(g, sight_glass(who, i))
				_pot(g, at, [[-0.13, 0.15, 0.15], [0.09, 0.17, 0.17]], -0.075)
				for side: float in [-1.0, 1.0]:
					g.box("metal", Vector3(0.36, 0.02, 0.02), at + Vector3(0, 0.09, side * 0.175), STEEL)
					g.box("metal", Vector3(0.02, 0.02, 0.36), at + Vector3(side * 0.175, 0.09, 0), STEEL)
			for i in 3:
				g.loft("grain", [[0, 0.05, 0.05], [0.05, 0.1, 0.1], [0.07, 0.11, 0.11]], 9, Vector3(0.72, 0.99 + 0.045 * i, 0.34), Color(0.95, 0.96, 1.0))
		Rules.RAJ:
			g.cylinder("metal", 0.34, 0.07, Vector3(-0.2, 1.02, 0.1), Color(0.2, 0.19, 0.19), 12)
			g.box("metal", Vector3(1.36, 0.05, 0.6), Vector3(-0.2, 1.05, 0.1), Color(0.62, 0.6, 0.6), 1.0)
			g.box("coals", Vector3(1.2, 0.05, 0.5), Vector3(-0.2, 1.01, 0.12), Color.WHITE, 1.5)
			_tub(g)
		Rules.FIZZ:
			_sight_glass(g, sight_glass(who, 0))
			_pot(g, Vector3(-0.2, 1.05, -0.12), [[-0.05, 0.36, 0.15], [0.06, 0.46, 0.2], [0.2, 0.48, 0.21], [0.23, 0.45, 0.19]], 0.09)
			for i in Rules.SLOTS:
				g.cylinder("metal", 0.075, 0.015, slot_pos(i) + Vector3(0, -0.12, 0.2), STEEL, 9)
			for i in 3:
				g.loft("cloth", [[0, 0.058, 0.058], [0.13, 0.04, 0.04]], 9, Vector3(0.72, 0.99 + 0.05 * i, 0.36), Color(0.95, 0.95, 1.0))
	_cache[key] = g.build()
	return _cache[key]


## A pot you can see into, with a red line where it is time to fetch more.
static func _pot(g: Geo, at: Vector3, rings: Array, floor_y: float) -> void:
	g.boxy = 1.0
	g.loft("metal", rings, 8, at, Color(0.62, 0.62, 0.66), Vector2(2, 1), Vector3.ZERO, false)
	var last: Array = rings[-1]
	var top: float = last[0]
	var x: float = last[1] - 0.008
	var z: float = last[2] - 0.008
	g.inward = true
	g.loft("metal", [[floor_y, x * 0.88, z * 0.86], [top, x, z]], 8, at, Color(0.5, 0.49, 0.5), Vector2(2, 1))
	var line := lerpf(floor_y, top, 0.27)
	g.loft("grain", [[line, x * 0.905, z * 0.89], [line + 0.012, x * 0.912, z * 0.895]], 8, at, Color(0.95, 0.12, 0.08), Vector2(2, 1), Vector3.ZERO, false)
	g.inward = false
	g.boxy = 0.0


## An open steel tub that raw food is piled into.
static func _tub(g: Geo) -> void:
	var at := Vector3(0.76, 0.99, 0.33)
	g.box("metal", Vector3(0.54, 0.015, 0.34), at + Vector3(0, 0.008, 0), Color(0.45, 0.44, 0.45), 1.0)
	for z: float in [-0.165, 0.165]:
		g.box("metal", Vector3(0.54, 0.09, 0.012), at + Vector3(0, 0.045, z), STEEL, 1.0)
	for x: float in [-0.265, 0.265]:
		g.box("metal", Vector3(0.012, 0.09, 0.34), at + Vector3(x, 0.045, 0), STEEL, 1.0)


## The level window on the outside of a pot: its foot, width and height.
static func sight_glass(who: int, i: int) -> Array:
	if who == Rules.LEE:
		return [slot_pos(i) + Vector3(0, -0.115, 0.166), 0.042, 0.175]
	return [Vector3(0.03, 1.05, 0.066), 0.06, 0.2]


static func _sight_glass(g: Geo, s: Array) -> void:
	var tall: float = s[2]
	g.box("metal", Vector3(s[1] + 0.02, tall + 0.02, 0.012), s[0] + Vector3(0, tall / 2, -0.004), STEEL, 2.0)
	g.box("rubber", Vector3(s[1], tall, 0.012), s[0] + Vector3(0, tall / 2, 0), Color(0.5, 0.5, 0.55))
	g.box("grain", Vector3(s[1] + 0.024, 0.006, 0.016), s[0] + Vector3(0, tall * 0.2, 0.002), Color(1.0, 0.15, 0.1))


## Where a saboteur aims.
static func target(who: int) -> Vector3:
	return [Vector3(-0.2, 1.11, 0.1), slot_pos(1) + Vector3(0, 0.05, 0), Vector3(-0.2, 1.08, 0.1), Vector3(-0.2, 1.24, -0.12)][who]


## Where each of the 20 raw pieces lies in the tub, bottom layer first.
static func pile_at(who: int, i: int) -> Transform3D:
	var at := Vector3(0.76, 1.01, 0.33)
	var jitter := sin(i * 12.9) * 0.5
	if who == Rules.FRANK:
		var layer: int = i / 7
		return Transform3D(Basis.from_euler(Vector3(0, jitter * 0.12, 0)).scaled(Vector3.ONE * 0.7), at + Vector3(-0.21 + 0.07 * (i % 7) + 0.02 * (layer % 2), 0.034 + 0.062 * layer, jitter * 0.02))
	var spots: Array = [Vector2i(4, 3), Vector2i(3, 2), Vector2i(2, 1)]
	var left := i
	for layer in 3:
		var n: Vector2i = spots[layer]
		if left < n.x * n.y:
			return Transform3D(Basis.from_euler(Vector3(0, i, 0)), at + Vector3((left % n.x - (n.x - 1) / 2.0) * 0.122, 0.045 + 0.075 * layer, (left / n.x - (n.y - 1) / 2.0) * 0.103))
		left -= n.x * n.y
	return Transform3D(Basis.IDENTITY, at)


## The surface of what is left in a pot: centre when empty, centre when full, and its size at each.
static func liquid(who: int, i: int) -> Array:
	if who == Rules.LEE:
		return [slot_pos(i) + Vector3(0, -0.068, 0), slot_pos(i) + Vector3(0, 0.078, 0), Vector2(0.144, 0.144), Vector2(0.161, 0.161)]
	return [Vector3(-0.2, 1.148, -0.12), Vector3(-0.2, 1.268, -0.12), Vector2(0.4, 0.165), Vector2(0.44, 0.181)]


static func slot_pos(i: int) -> Vector3:
	return Vector3(-0.62 + 0.42 * i, 1.12, 0.1)


static func top_pos(i: int) -> Vector3:
	return Vector3(0.62 + 0.24 * i, 0.99, 0.02)


static func tray_pos(i: int) -> Vector3:
	return Vector3(-0.6 + 0.38 * i, 1.15, -0.46)


## What the food on the heat is painted with, which changes colour as it cooks.
static func slot_picture(who: int) -> String:
	var name: String = ["sausage", "noodles", "dough", "cup"][who]
	return "model_" + name if Geo.made(name) else "food"


static func slot_mesh(who: int) -> ArrayMesh:
	return mesh(["sausage", "noodles", "dough", "cup"][who])


static func top_mesh(who: int, which: int) -> ArrayMesh:
	return mesh("bottle:%d" % which) if who == Rules.FRANK else mesh("bowl:%d" % ((who - 1) * 2 + which))


## A whirl of noodles, for Lee to hide behind.
static func noodle_fan(parent: Node3D, size: float) -> Node3D:
	var fan := Node3D.new()
	fan.visible = false
	parent.add_child(fan)
	for layer in 2:
		var g := Geo.new()
		for i in 9:
			var from := Vector3.ZERO
			for k in 7:  # each one trails behind its own middle
				var turn := TAU * i / 9.0 + 0.17 * k * (1.0 + 0.3 * sin(i * 2.3)) + layer * 0.35
				var to := Vector3(cos(turn), sin(turn), 0) * size * 0.13 * (k + 1) * (0.85 + 0.15 * sin(i * 1.7 + layer))
				g.box("food", Vector3(0.028 * size, 0.028 * size, from.distance_to(to) * 1.12), (from + to) / 2.0 + Vector3(0, 0, 0.03 * layer), Color(1.0, 0.87, 0.52).darkened(0.16 * (i % 3) + 0.1 * layer), 1.0, Basis.looking_at(to - from, Vector3.BACK).get_euler())
				from = to
		g.attach(fan).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return fan


static func hand_tool(who: int) -> ArrayMesh:
	return mesh(["tongs", "ladle", "peel", "can"][who])


static func weapon(kind: int) -> ArrayMesh:
	return mesh(["", "pistol", "rocket", "mine"][kind])
