class_name Props
## Models for everything people hold, eat, drive or trip over. Meshes are built once and shared.

const STEEL := Color(0.75, 0.76, 0.78)
const DARK := Color(0.25, 0.25, 0.27)
const WOODY := Color(0.85, 0.72, 0.58)

const OWNERS: Array[String] = ["frank", "lee", "raj", "tito"]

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
			g.box("trash", Vector3(0.47, 0.1, 0.35), Vector3(0, 0.17, 0), [Color.WHITE, Color.WHITE, Color(0.5, 0.42, 0.3), Color(0.75, 0.25, 0.22)][n], 2.0)
			var full: Array = [[], [["bones", -0.09, 0.265, 0.09, 0.2, 1.2, 1.1], ["pizza", 0.13, 0.262, 0.08, 0.35, -0.6, 0.15], ["tin", 0.15, 0.225, -0.075, 0.7, -0.35, 0.0], ["peel", -0.15, 0.24, -0.08, 0.1, 0.5, 0.0], ["core", 0.03, 0.26, -0.11, 0.9, 0.0, 0.7], ["bottle", -0.02, 0.27, 0.0, 1.35, 0.5, 0.0], ["drumstick", 0.04, 0.26, 0.1, 0.15, 1.9, 0.0]],
				[["tomato", -0.17, 0.28, 0.1, 0.1, 0.0, 0.1], ["tomato", -0.18, 0.28, -0.02, -0.2, 1.0, 0.0], ["tomato", -0.1, 0.32, 0.045, 0.2, 2.0, -0.2], ["lettuce", 0.15, 0.3, 0.07, 0.2, 0.4, -0.15], ["lettuce", 0.0, 0.28, 0.1, -0.2, 1.0, 0.1], ["corn", 0.13, 0.31, -0.08, 0.15, 1.3, 0.0], ["corn", 0.1, 0.27, -0.13, 0.1, 1.7, 0.0], ["aubergine", -0.1, 0.29, -0.11, 0.1, -1.2, 0.0], ["carrot", 0.02, 0.33, 0.0, 0.0, 0.7, 0.0], ["fish", -0.02, 0.33, -0.06, 0.2, 2.0, 1.2]],
				[["steak", -0.13, 0.27, 0.09, 0.25, 0.5, 0.1], ["ribs", 0.09, 0.27, 0.05, 0.1, 0.25, 0.15], ["ham", -0.11, 0.27, -0.09, 0.15, 1.0, 0.0], ["links", 0.16, 0.28, -0.1, 0.2, 0.7, 0.0], ["steak", 0.03, 0.25, -0.02, -0.2, 2.0, 0.0], ["rat", -0.01, 0.31, 0.09, 0.0, 1.9, 2.7]]][n]
			for it: Array in full:
				Food.add(g, it[0], Vector3(it[1], it[2], it[3]), Vector3(it[4], it[5], it[6]))
			if n == 3:  # best not to ask
				var turn := g.place(Vector3(0.05, 0.31, -0.1), Vector3(1.25, 0.7, 0.15))
				Hands.add(g, Person.SKIN.pale, Hands.OPEN, 1.0, 0.0)
				g.xf = turn
		"sausage":
			Food._link(g, 0.18, 0.046, Color.WHITE)
		"noodles":
			Food.nest(g, 0.125, 0.011, 8, Color.WHITE)
		"dough":  # tear-shaped, with bubbles
			g.crease = 1.0
			var lie := g.place(Vector3(0, 0.005, 0), Vector3(-PI / 2, 0, 0))
			g.slab("food", NAAN, 0.026, Color.WHITE, 0.9)
			for i in 7:
				g.loft("food", [[0.0, 0.026 - 0.002 * i, 0.022], [0.007, 0.014, 0.013], [0.009, 0.003, 0.003]], 6, Vector3(0.075 * sin(i * 2.4), 0.03 + 0.08 * cos(i * 1.9), 0.012), Color(0.86, 0.8, 0.74) if i % 2 else Color(1.0, 0.97, 0.92), Vector2.ONE, Vector3(PI / 2, 0, 0))
			g.xf = lie
		"ball":
			g.crease = 1.0
			g.loft("food", [[-0.044, 0.024, 0.024], [-0.03, 0.05, 0.048], [-0.002, 0.057, 0.055], [0.028, 0.04, 0.042, 0.003], [0.04, 0.012, 0.014, 0.004]], 8)
		"log":  # you know what this is
			g.crease = 1.0; g.boxy = 0.45
			g.loft("food", [[-0.1, 0.008, 0.008], [-0.085, 0.024, 0.026], [-0.05, 0.032, 0.03, 0.004], [-0.01, 0.028, 0.03], [0.03, 0.034, 0.032, -0.003], [0.075, 0.026, 0.026], [0.1, 0.009, 0.009, 0.006]], 6, Vector3.ZERO, Color(0.42, 0.25, 0.12))
		"bead":
			g.ball("grain", Vector3(1, 1, 1), Vector3.ZERO, Color.WHITE, 4)
		"fill":
			g.box("broth", Vector3(1, 1, 1), Vector3(0, 0.5, 0), Color.WHITE)
		"liquid":
			g.box("broth", Vector3(2, 0.004, 2), Vector3.ZERO, Color.WHITE, 0.5)
		"tortilla":  # limp, a bit scorched
			g.crease = 1.0
			g.loft("food", [[0.0, 0.128, 0.122], [0.007, 0.136, 0.13], [0.014, 0.13, 0.125, 0.003], [0.017, 0.07, 0.066, 0.006]], 11, Vector3.ZERO, Color.WHITE)
			for i in 8:
				g.loft("food", [[0.0, 0.017 - 0.001 * i, 0.014], [0.003, 0.009, 0.008]], 6, Vector3(0.088 * sin(i * 2.4), 0.0155 - 0.002 * (i % 2), 0.085 * cos(i * 1.9)), Color(0.72, 0.52, 0.36) if i % 3 else Color(1.0, 0.97, 0.9), Vector2.ONE, Vector3(0, i, 0))
		"dish":
			_dish(g, n)
		"bottle":
			var c: Color = [Color(0.85, 0.12, 0.08), Color(0.98, 0.75, 0.08)][n]
			g.crease = 1.0
			g.loft("grain", [[0, 0.038, 0.038], [0.006, 0.045, 0.045], [0.05, 0.046, 0.046], [0.1, 0.042, 0.042], [0.15, 0.045, 0.045], [0.172, 0.034, 0.034], [0.178, 0.024, 0.024]], 9, Vector3.ZERO, c)
			g.loft("grain", [[0.176, 0.028, 0.028], [0.196, 0.027, 0.027], [0.2, 0.017, 0.017], [0.25, 0.009, 0.009], [0.268, 0.005, 0.005]], 8, Vector3.ZERO, c.darkened(0.25))
			g.loft("cloth", [[0.052, 0.0468, 0.0468], [0.1, 0.043, 0.043], [0.13, 0.0446, 0.0446]], 9, Vector3.ZERO, Color(1, 0.98, 0.9), Vector2(2, 1), Vector3.ZERO, false)
			g.loft("grain", [[0.078, 0.0455, 0.0455], [0.092, 0.0446, 0.0446]], 9, Vector3.ZERO, c.darkened(0.1), Vector2(2, 1), Vector3.ZERO, false)
		"bowl":
			g.crease = 1.0
			g.loft("grain", [[0, 0.052, 0.052], [0.01, 0.054, 0.054], [0.03, 0.084, 0.084], [0.07, 0.112, 0.112], [0.077, 0.116, 0.116], [0.077, 0.106, 0.106], [0.066, 0.103, 0.103]], 10, Vector3.ZERO, Color(0.85, 0.87, 0.9), Vector2(3, 1), Vector3.ZERO, false)
			g.loft("food", [[0.055, 0.1, 0.1], [0.066, 0.1, 0.1], [0.074, 0.05, 0.05]], 9, Vector3.ZERO, [Color(0.35, 0.65, 0.2), Color(1.0, 0.95, 0.85), Color(0.95, 0.5, 0.08), Color(0.35, 0.7, 0.2), Color(0.82, 0.16, 0.06), Color(0.55, 0.78, 0.25)][n])
			for i in ([14, 5, 6, 6, 9, 5] as Array[int])[n]:
				var a := i * 2.4
				var out := sqrt((i + 0.5) / float(([14, 5, 6, 6, 9, 5] as Array[int])[n])) * 0.082
				var at := Vector3(sin(a) * out, 0.084 - out * 0.12, cos(a) * out)
				match n:
					0: g.tube("food", [at - Vector3(0, 0.008, 0), at + Vector3(0.004, 0.009, 0.003)], [0.012, 0.012], 6, [Color(0.45, 0.82, 0.3), Color(0.72, 0.92, 0.5), Color(0.92, 1.0, 0.8)][i % 3], Vector3.BACK)
					1: g.loft("food", [[-0.03, 0.012, 0.012], [-0.012, 0.03, 0.03], [0.01, 0.028, 0.028], [0.032, 0.014, 0.014], [0.036, 0.004, 0.004]], 7, at + Vector3(0, 0.014, 0), Color(1.0, 0.93, 0.82) if i % 2 else Color(0.95, 0.78, 0.6), Vector2.ONE, Vector3(1.2, a, 0))
					2: Food._chunk(g, at, 0.024, i, [Color(0.85, 0.42, 0.12), Color(1.0, 0.72, 0.25), Color(0.7, 0.25, 0.08)][i % 3])
					3:
						var turn := g.place(at + Vector3(0, 0.002, 0), Vector3(-0.25, a, 0.2))
						Food._leaf(g, [Vector3(0, 0, -0.028), Vector3(0, 0.01, 0), Vector3(0, 0.004, 0.032)], [0.004, 0.017, 0.003], Color(0.25, 0.5, 0.18), Color(0.62, 1.0, 0.45) if i % 2 else Color(0.2, 0.45, 0.16))
						g.xf = turn
					4: Food._chunk(g, at, 0.017, i, [Color(0.95, 0.22, 0.1), Color(1.0, 0.95, 0.88), Color(0.3, 0.62, 0.2)][i % 3])
					5: _lime(g, at + Vector3(0, 0.014, 0), 0.036, Vector3(0.5 + 0.2 * i, a, 0.2))
		"tongs":
			for s: float in [-1.0, 1.0]:
				g.tube("metal", [Vector3(s * 0.004, 0, 0.055), Vector3(s * 0.013, 0, 0.03), Vector3(s * 0.014, 0, -0.06), Vector3(s * 0.034, 0, -0.18), Vector3(s * 0.026, 0, -0.3)], [Vector2(0.007, 0.002), Vector2(0.008, 0.002), Vector2(0.008, 0.002), Vector2(0.007, 0.002), Vector2(0.007, 0.002)], 4, STEEL)
				var tip := g.place(Vector3(s * 0.024, 0, -0.315), Vector3(0, PI / 2 + s * 0.14, 0))
				g.slab("metal", [-0.022, -0.009, 0.0, -0.017, 0.012, -0.013, 0.018, -0.004, 0.014, 0.0, 0.018, 0.004, 0.012, 0.013, 0.0, 0.017, -0.022, 0.009], 0.004, STEEL.lightened(0.15))
				g.xf = tip
			g.cylinder("cloth", 0.012, 0.03, Vector3(0, 0, 0.05), Color(1.0, 0.45, 0.35), 7)
		"ladle":
			g.crease = 1.0
			g.tube("rubber", [Vector3(0, 0, 0.09), Vector3(0, 0, 0.08), Vector3(0, 0, -0.03), Vector3(0, 0, -0.04)], [0.007, 0.011, 0.01, 0.007], 6, Color.WHITE)
			g.tube("metal", [Vector3(0, 0, -0.03), Vector3(0, 0.004, -0.2), Vector3(0, 0.012, -0.3), Vector3(0, 0.002, -0.33)], [Vector2(0.004, 0.007), Vector2(0.004, 0.007), Vector2(0.004, 0.008), Vector2(0.004, 0.012)], 4, STEEL)
			g.loft("metal", [[-0.045, 0.022, 0.022], [-0.032, 0.046, 0.046], [0.0, 0.058, 0.058]], 9, Vector3(0, 0, -0.385), STEEL, Vector2(2, 1), Vector3.ZERO, false)
			g.inward = true
			g.loft("metal", [[-0.04, 0.02, 0.02], [-0.028, 0.043, 0.043], [0.0, 0.058, 0.058]], 9, Vector3(0, 0, -0.385), STEEL.darkened(0.25))
			g.inward = false
			g.cylinder("broth", 0.047, 0.004, Vector3(0, -0.02, -0.385), Color(0.85, 0.55, 0.25), 9)
		"peel":
			g.tube("wood", [Vector3(0, 0, 0.1), Vector3(0, 0, 0.09), Vector3(0, 0, 0.03), Vector3(0, 0, -0.05), Vector3(0, 0, -0.06)], [0.008, 0.014, 0.011, 0.0125, 0.009], 6, WOODY, Vector3.UP, Vector2(0.3, 1))
			g.tube("metal", [Vector3(0, 0, -0.05), Vector3(0, 0.008, -0.17), Vector3(0, 0.002, -0.27)], [Vector2(0.004, 0.007), Vector2(0.004, 0.007), Vector2(0.003, 0.014)], 4, STEEL)
			var blade := g.place(Vector3(0, 0, -0.33), Vector3(-PI / 2, 0, 0))
			g.slab("metal", [-0.062, 0.075, -0.066, -0.03, -0.05, -0.062, -0.015, -0.072, 0.015, -0.072, 0.05, -0.062, 0.066, -0.03, 0.062, 0.075], 0.005, STEEL)
			for x: float in [-0.032, 0.0, 0.032]:
				g.box("rubber", Vector3(0.01, 0.085, 0.0056), Vector3(x, 0.01, 0), Color(0.8, 0.8, 0.8))
			g.xf = blade
		"knife":  # for shaving meat off the spit, longer than it needs to be
			g.crease = 1.0
			g.tube("wood", [Vector3(0, 0, 0.09), Vector3(0, 0.002, 0.08), Vector3(0, 0, 0.0), Vector3(0, 0.002, -0.05)], [Vector2(0.01, 0.007), Vector2(0.016, 0.011), Vector2(0.013, 0.01), Vector2(0.015, 0.01)], 6, Color(0.5, 0.32, 0.22), Vector3.UP, Vector2(0.3, 1))
			for z: float in [-0.03, 0.025, 0.06]:
				g.cylinder("metal", 0.004, 0.024, Vector3(0, 0.001, z), STEEL, 6, -1.0, Vector3(0, 0, PI / 2))
			g.box("metal", Vector3(0.016, 0.036, 0.012), Vector3(0, 0.002, -0.055), STEEL)
			var blade := g.place(Vector3(0, 0, -0.06), Vector3(0, PI / 2, 0))
			g.slab("metal", [0.0, -0.02, 0.1, -0.024, 0.24, -0.018, 0.31, 0.004, 0.335, 0.026, 0.2, 0.021, 0.0, 0.018], 0.004, STEEL.lightened(0.25))
			g.xf = blade
		"sauce":  # the bottle Tito shakes
			g.crease = 1.0
			g.loft("grain", [[-0.095, 0.03, 0.03], [-0.088, 0.036, 0.036], [0.035, 0.036, 0.036], [0.062, 0.016, 0.016], [0.1, 0.014, 0.014]], 9, Vector3.ZERO, Color(0.82, 0.12, 0.06))
			g.loft("cloth", [[-0.066, 0.0368, 0.0368], [0.02, 0.0368, 0.0368]], 9, Vector3.ZERO, Color(1.0, 0.86, 0.3), Vector2(2, 1), Vector3.ZERO, false)
			g.loft("cloth", [[-0.036, 0.0374, 0.0374], [-0.012, 0.0374, 0.0374]], 9, Vector3.ZERO, Color(0.12, 0.5, 0.25), Vector2(2, 1), Vector3.ZERO, false)
			g.loft("grain", [[0.096, 0.019, 0.019], [0.126, 0.018, 0.018], [0.134, 0.008, 0.008]], 8, Vector3.ZERO, Color(0.12, 0.5, 0.25))
		"bigsausage":  # one link of the floppy sword
			g.crease = 1.0
			g.loft("food", [[0.0, 0.05, 0.05], [0.06, 0.062, 0.062], [0.2, 0.066, 0.066], [0.24, 0.055, 0.055]], 8, Vector3.ZERO, Color(0.85, 0.32, 0.18), Vector2(1, 2), Vector3(-PI / 2, 0, 0))
		"longsausage":  # the same as others see it
			g.crease = 1.0
			g.loft("food", [[0.0, 0.05, 0.05], [0.08, 0.066, 0.066], [0.7, 0.07, 0.07, 0.05], [1.3, 0.066, 0.066, 0.16], [1.45, 0.03, 0.03, 0.2]], 8, Vector3.ZERO, Color(0.85, 0.32, 0.18), Vector2(1, 6), Vector3(-PI / 2, 0, 0))
		"noodlelink":
			g.loft("food", [[0.0, 0.018, 0.018], [0.26, 0.018, 0.018]], 6, Vector3.ZERO, Color(1.0, 0.88, 0.55), Vector2(1, 3), Vector3(-PI / 2, 0, 0))
		"gaspipe":
			g.ball("metal", Vector3(0.07, 0.09, 0.07), Vector3(0, -0.02, -0.06), Color(0.95, 0.6, 0.2))
			g.cylinder("metal", 0.02, 0.12, Vector3(0, 0.09, -0.06), STEEL)
		"pistol":
			g.crease = 1.0
			var side := g.place(Vector3.ZERO, Vector3(0, PI / 2, 0))  # x runs forwards from here
			var steel := Color(0.42, 0.42, 0.46)
			g.slab("metal", [-0.04, 0.066, 0.19, 0.066, 0.196, 0.072, 0.196, 0.098, 0.186, 0.104, -0.034, 0.104, -0.044, 0.094], 0.03, steel, 0.985)
			g.slab("metal", [-0.036, 0.046, 0.05, 0.046, 0.06, 0.054, 0.172, 0.054, 0.172, 0.067, -0.044, 0.067, -0.056, 0.074, -0.05, 0.058], 0.024, steel.darkened(0.25))
			g.slab("wood", [-0.05, -0.066, -0.004, -0.066, 0.0, -0.05, 0.012, 0.047, -0.038, 0.047, -0.034, 0.02], 0.03, Color(0.62, 0.42, 0.28), 0.93)
			g.slab("metal", [-0.054, -0.074, -0.002, -0.074, 0.0, -0.064, -0.052, -0.064], 0.026, steel.darkened(0.3))
			g.tube("metal", [Vector3(0.01, 0.014, 0), Vector3(0.036, 0.01, 0), Vector3(0.056, 0.022, 0), Vector3(0.058, 0.048, 0)], [Vector2(0.002, 0.005), Vector2(0.002, 0.005), Vector2(0.002, 0.005), Vector2(0.002, 0.005)], 4, steel.darkened(0.25))
			g.box("metal", Vector3(0.005, 0.024, 0.006), Vector3(0.024, 0.034, 0), STEEL, 3.0, Vector3(0, 0, 0.25))
			g.box("metal", Vector3(0.012, 0.022, 0.008), Vector3(-0.05, 0.092, 0), steel.darkened(0.3), 3.0, Vector3(0, 0, 0.5))
			g.box("metal", Vector3(0.05, 0.016, 0.002), Vector3(0.07, 0.092, -0.0152), STEEL.lightened(0.2))
			for i in 5:
				g.box("rubber", Vector3(0.004, 0.026, 0.0315), Vector3(-0.03 + 0.009 * i, 0.086, 0), Color(0.7, 0.7, 0.7))
			g.box("metal", Vector3(0.01, 0.009, 0.004), Vector3(0.182, 0.108, 0), steel.darkened(0.3))
			for z: float in [-0.006, 0.006]:
				g.box("metal", Vector3(0.008, 0.009, 0.006), Vector3(-0.03, 0.108, z), steel.darkened(0.3))
			g.cylinder("metal", 0.009, 0.004, Vector3(0.1965, 0.086, 0), STEEL, 7, -1.0, Vector3(0, 0, PI / 2))
			g.cylinder("rubber", 0.006, 0.006, Vector3(0.1965, 0.086, 0), Color(0.3, 0.3, 0.3), 6, -1.0, Vector3(0, 0, PI / 2))
			g.xf = side
		"rocket":  # everybody knows this one: a tube, a wooden sleeve, two grips and a fat green onion on the end
			g.crease = 1.0
			var green := Color(0.46, 0.52, 0.34)
			var lie := g.place(Vector3(0, 0.09, 0), Vector3(-PI / 2, 0, 0))  # y runs forwards from here
			g.loft("metal", [[-0.42, 0.062, 0.062], [-0.4, 0.06, 0.06], [-0.3, 0.032, 0.032], [0.38, 0.032, 0.032]], 9, Vector3.ZERO, green.darkened(0.25), Vector2(2, 3))
			g.loft("wood", [[-0.24, 0.036, 0.036], [-0.225, 0.043, 0.043], [-0.06, 0.043, 0.043], [-0.045, 0.036, 0.036]], 9, Vector3.ZERO, Color(0.72, 0.48, 0.3), Vector2(1, 1))
			g.loft("metal", [[0.34, 0.036, 0.036], [0.36, 0.037, 0.037], [0.39, 0.036, 0.036]], 9, Vector3.ZERO, green.darkened(0.4))
			g.loft("metal", [[0.38, 0.018, 0.018], [0.43, 0.026, 0.026], [0.47, 0.056, 0.056], [0.55, 0.056, 0.056], [0.65, 0.022, 0.022], [0.665, 0.01, 0.01]], 9, Vector3.ZERO, green)
			g.loft("metal", [[0.485, 0.0572, 0.0572], [0.505, 0.0572, 0.0572]], 9, Vector3.ZERO, Color(0.9, 0.72, 0.2), Vector2(2, 1), Vector3.ZERO, false)
			g.xf = lie
			var side := g.place(Vector3.ZERO, Vector3(0, PI / 2, 0))
			g.slab("wood", [-0.05, -0.062, -0.006, -0.062, 0.012, 0.046, -0.032, 0.046], 0.03, Color(0.55, 0.38, 0.26), 0.93)
			g.box("metal", Vector3(0.12, 0.02, 0.026), Vector3(0.0, 0.054, 0), green.darkened(0.45))
			g.tube("metal", [Vector3(0.01, 0.012, 0), Vector3(0.05, 0.012, 0), Vector3(0.058, 0.05, 0)], [Vector2(0.002, 0.005), Vector2(0.002, 0.005), Vector2(0.002, 0.005)], 4, green.darkened(0.45))
			g.box("wood", Vector3(0.036, 0.09, 0.028), Vector3(0.17, 0.012, 0), Color(0.55, 0.38, 0.26), 3.0, Vector3(0, 0, -0.12), Vector2(1.15, 1))
			g.box("metal", Vector3(0.008, 0.05, 0.012), Vector3(0.3, 0.145, 0), DARK)
			g.box("metal", Vector3(0.012, 0.05, 0.02), Vector3(0.02, 0.145, 0), DARK)
			g.xf = side
		"shell":
			g.crease = 1.0
			var green := Color(0.46, 0.52, 0.34)
			g.loft("metal", [[-0.24, 0.02, 0.02], [-0.22, 0.026, 0.026], [0.02, 0.022, 0.022], [0.08, 0.066, 0.066], [0.18, 0.066, 0.066], [0.31, 0.024, 0.024], [0.33, 0.01, 0.01]], 9, Vector3.ZERO, green, Vector2(2, 2), Vector3(-PI / 2, 0, 0))
			g.loft("metal", [[0.1, 0.0672, 0.0672], [0.125, 0.0672, 0.0672]], 9, Vector3.ZERO, Color(0.9, 0.72, 0.2), Vector2(2, 1), Vector3(-PI / 2, 0, 0), false)
			for i in 4:
				var fin := g.place(Vector3.ZERO, Vector3(0, 0, TAU * i / 4.0))
				g.box("metal", Vector3(0.006, 0.07, 0.09), Vector3(0, 0.05, 0.19), green.darkened(0.3), 2.0, Vector3(0.3, 0, 0))
				g.xf = fin
		"mine":
			g.crease = 0.7
			var green := Color(0.52, 0.55, 0.36)
			g.loft("metal", [[0.0, 0.17, 0.17], [0.012, 0.195, 0.195], [0.04, 0.195, 0.195], [0.062, 0.15, 0.15], [0.062, 0.105, 0.105], [0.054, 0.1, 0.1]], 12, Vector3.ZERO, green, Vector2(6, 1))
			g.loft("rubber", [[0.05, 0.092, 0.092], [0.074, 0.088, 0.088], [0.08, 0.07, 0.07]], 10, Vector3.ZERO, Color(1.3, 1.3, 1.1))
			for i in 6:
				var turn := g.place(Vector3.ZERO, Vector3(0, TAU * i / 6.0, 0))
				g.box("metal", Vector3(0.022, 0.03, 0.02), Vector3(0, 0.028, 0.196), green.darkened(0.3))
				g.box("metal", Vector3(0.014, 0.008, 0.055), Vector3(0, 0.081, 0.045), green.darkened(0.35))
				g.xf = turn
			g.cylinder("metal", 0.026, 0.02, Vector3(0, 0.088, 0), Color(0.95, 0.2, 0.14), 8, 0.02)
			g.tube("metal", [Vector3(-0.05, 0.02, 0.19), Vector3(-0.045, 0.022, 0.235), Vector3(0.045, 0.022, 0.235), Vector3(0.05, 0.02, 0.19)], [0.006, 0.006, 0.006, 0.006], 4, DARK)
		"fast":  # a chilli, bent the way they are
			g.tube("food", [Vector3(0.1, 0.0, 0), Vector3(0.07, 0.05, 0), Vector3(0.02, 0.13, 0), Vector3(-0.004, 0.23, 0), Vector3(0.0, 0.31, 0), Vector3(0.0, 0.345, 0)], [0.004, 0.014, 0.034, 0.05, 0.05, 0.02], 8, Color(1.0, 0.18, 0.08), Vector3.BACK)
			g.tube("food", [Vector3(0, 0.318, 0), Vector3(0, 0.345, 0), Vector3(0.006, 0.38, 0), Vector3(0.03, 0.43, 0)], [0.052, 0.032, 0.012, 0.014], 7, Color(0.35, 0.65, 0.2), Vector3.BACK)
		"storage":  # a crate on somebody's back: straps, a buckle and a lid
			g.box("crate", Vector3(0.38, 0.33, 0.38), Vector3(0, 0.175, 0), Color(1.1, 0.95, 0.75), 0.0)
			g.box("wood", Vector3(0.41, 0.04, 0.41), Vector3(0, 0.36, 0), WOODY, 2.0, Vector3.ZERO, Vector2(0.94, 0.94))
			for x: float in [-0.11, 0.11]:
				g.box("cloth", Vector3(0.045, 0.39, 0.4), Vector3(x, 0.192, 0), Color(0.3, 0.55, 0.95))
				g.box("cloth", Vector3(0.045, 0.012, 0.42), Vector3(x, 0.386, 0), Color(0.3, 0.55, 0.95))
				for z: float in [-0.205, 0.205]:
					g.box("metal", Vector3(0.065, 0.045, 0.012), Vector3(x, 0.24, z), Color(1.1, 0.95, 0.5))
			for x: float in [-0.2, 0.2]:
				g.tube("wood", [Vector3(x, 0.2, -0.07), Vector3(x * 1.13, 0.22, -0.06), Vector3(x * 1.13, 0.22, 0.06), Vector3(x, 0.2, 0.07)], [0.009, 0.009, 0.009, 0.009], 4, WOODY.darkened(0.3))
		"price":  # a fat coin
			var gold := Color(1.25, 0.95, 0.25)
			var stand := g.place(Vector3(0, 0.22, 0), Vector3(PI / 2, 0, 0))
			g.loft("metal", [[-0.026, 0.19, 0.19], [-0.02, 0.2, 0.2], [0.02, 0.2, 0.2], [0.026, 0.19, 0.19], [0.026, 0.168, 0.168], [0.018, 0.162, 0.162]], 16, Vector3.ZERO, gold, Vector2(4, 0.3))
			g.loft("metal", [[-0.027, 0.162, 0.162], [-0.018, 0.168, 0.168]], 16, Vector3.ZERO, gold.darkened(0.15))
			g.xf = stand
			for part: Array in [[0.12, 0.03, 0.0, 0.295], [0.03, 0.07, -0.055, 0.26], [0.12, 0.03, 0.0, 0.222], [0.03, 0.07, 0.055, 0.185], [0.12, 0.03, 0.0, 0.148], [0.022, 0.23, 0.0, 0.222]]:
				g.box("metal", Vector3(part[0], part[1], 0.062), Vector3(part[2], part[3], 0), Color(0.85, 0.56, 0.1))
		"rat":
			var fur := Color(0.42, 0.37, 0.34)
			var skin := Color(0.95, 0.62, 0.6)
			g.loft("cloth", [[-0.17, 0.02, 0.02], [-0.13, 0.085, 0.08], [-0.02, 0.1, 0.095], [0.1, 0.07, 0.07], [0.19, 0.048, 0.045], [0.255, 0.014, 0.014]], 9, Vector3(0, 0.105, 0), fur, Vector2(2, 2), Vector3(-PI / 2, 0, 0))
			g.ball("grain", Vector3(0.016, 0.014, 0.014), Vector3(0, 0.107, -0.262), skin, 6)
			g.tube("grain", [Vector3(0, 0.1, 0.15), Vector3(0.03, 0.05, 0.25), Vector3(-0.03, 0.03, 0.36), Vector3(0.04, 0.03, 0.47)], [0.015, 0.012, 0.008, 0.003], 5, skin)
			for x: float in [-1.0, 1.0]:
				g.ball("grain", Vector3(0.032, 0.034, 0.01), Vector3(x * 0.045, 0.175, -0.13), skin, 7)
				g.ball("rubber", Vector3(0.01, 0.012, 0.01), Vector3(x * 0.034, 0.135, -0.2), Color(0.05, 0.04, 0.04), 6)
				g.box("grain", Vector3(0.05, 0.003, 0.003), Vector3(x * 0.04, 0.1, -0.24), Color(0.85, 0.82, 0.78), 1.0, Vector3(0, x * 0.4, x * 0.2))
				for z: float in [-0.09, 0.08]:
					g.ball("grain", Vector3(0.017, 0.016, 0.034), Vector3(x * 0.062, 0.015, z - 0.01), skin, 6)
			g.box("grain", Vector3(0.014, 0.018, 0.006), Vector3(0, 0.084, -0.25), Color(1.0, 0.98, 0.9))
		"bomb":  # sticks of dynamite and an alarm clock
			for i in 6:
				var at := Vector3(-0.075 + 0.075 * (i % 3), 0, -0.036 + 0.072 * (i / 3))
				g.loft("cloth", [[-0.15, 0.03, 0.03], [-0.145, 0.036, 0.036], [0.145, 0.036, 0.036], [0.15, 0.03, 0.03]], 8, at, Color(0.85, 0.16, 0.12), Vector2(1, 3))
				g.tube("cloth", [at + Vector3(0, 0.14, 0), at + Vector3(0, 0.19, 0), Vector3(at.x * 0.3, 0.22, 0), Vector3(0, 0.21, 0)], [0.006, 0.006, 0.006, 0.006], 4, Color(0.9, 0.8, 0.6))
			for y: float in [-0.085, 0.085]:
				g.box("rubber", Vector3(0.234, 0.035, 0.15), Vector3(0, y, 0), Color.WHITE)
			for z: float in [-0.078]:
				g.cylinder("metal", 0.066, 0.036, Vector3(0, 0, z), Color(1.15, 0.85, 0.3), 10, -1.0, Vector3(PI / 2, 0, 0))
				g.cylinder("grain", 0.054, 0.004, Vector3(0, 0, z - 0.019), Color(1.05, 1.03, 0.95), 10, -1.0, Vector3(PI / 2, 0, 0))
				g.box("rubber", Vector3(0.007, 0.042, 0.004), Vector3(0, 0.018, z - 0.022), Color(0.4, 0.4, 0.4))
				g.box("grain", Vector3(0.007, 0.03, 0.004), Vector3(0.012, 0.004, z - 0.022), Color(0.8, 0.1, 0.08), 1.0, Vector3(0, 0, -1.2))
			for x: float in [-0.04, 0.04]:
				g.tube("cloth", [Vector3(x, 0.05, -0.08), Vector3(x * 1.6, 0.13, -0.1), Vector3(x, 0.17, -0.04)], [0.005, 0.005, 0.005], 4, Color(1.0, 0.85, 0.2) if x > 0 else Color(0.3, 0.5, 1.0))
		"phone":
			g.box("rubber", Vector3(0.085, 0.17, 0.014), Vector3.ZERO, Color(0.5, 0.5, 0.55))
			g.box("grain", Vector3(0.074, 0.15, 0.003), Vector3(0, 0, 0.008), Color(0.75, 0.95, 1.2))
		"remote":  # one button, one light and an aerial
			g.box("rubber", Vector3(0.062, 0.15, 0.036), Vector3.ZERO, Color(0.75, 0.72, 0.68))
			g.box("metal", Vector3(0.05, 0.028, 0.004), Vector3(0, -0.045, 0.019), Color(0.9, 0.75, 0.2))
			g.box("metal", Vector3(0.046, 0.05, 0.008), Vector3(0, 0.03, 0.019), DARK)
			g.cylinder("grain", 0.019, 0.022, Vector3(0, 0.03, 0.028), Color(1.0, 0.12, 0.08), 10, 0.017, Vector3(PI / 2, 0, 0))
			g.box("grain", Vector3(0.01, 0.01, 0.006), Vector3(0.016, 0.066, 0.019), Color(0.3, 1.0, 0.3))
			g.tube("metal", [Vector3(-0.02, 0.07, 0), Vector3(-0.02, 0.13, 0), Vector3(-0.02, 0.21, 0)], [0.005, 0.004, 0.0025], 5, STEEL)
			g.ball("grain", Vector3(0.006, 0.006, 0.006), Vector3(-0.02, 0.213, 0), Color(1.0, 0.12, 0.08), 6)
		"heap":
			g.crease = 1.0
			for i in 9:
				var a := i * 2.4
				Food._chunk(g, Vector3(sin(a), 0, cos(a)) * (0.09 * (i % 4)) + Vector3(0, 0.04 + 0.02 * (i % 3), 0), 0.12 + 0.02 * (i % 3), i, [Color(0.62, 0.08, 0.07), Color(0.8, 0.28, 0.25), Color(0.45, 0.04, 0.05)][i % 3])
			for it: Array in [[1, 0.12, 0.13, -0.1, 0.2, 0.6, 0.2], [3, -0.2, 0.15, 0.05, -1.2, 0.2, 0.5], [2, 0.02, 0.13, 0.12, 0.0, 0.8, 0.0]]:
				var turn := g.place(Vector3(it[1], it[2], it[3]), Vector3(it[4], it[5], it[6]))
				_giblet(g, it[0])
				g.xf = turn
			Food.add(g, "ribs", Vector3(-0.03, 0.12, -0.09), Vector3(0.5, 0.9, 0.3), 1.2)
		"giblet":
			_giblet(g, n)
		"stump":  # where something came off, one metre across
			g.crease = 1.0
			g.loft("food", [[-0.35, 0.8, 0.8], [0.0, 1.0, 1.0], [0.18, 0.86, 0.9], [0.24, 0.3, 0.3]], 8, Vector3.ZERO, Color(0.6, 0.06, 0.05))
			for i in 7:  # torn strips round the edge
				var turn := g.place(Vector3.ZERO, Vector3(0, TAU * i / 7.0 + 0.2 * sin(i * 3.0), 0))
				var long := 0.3 + 0.3 * absf(sin(i * 2.2))
				g.tube("food", [Vector3(0, 0.0, 0.82), Vector3(0, 0.25, 0.86), Vector3(0, 0.25 + long, 0.7 + 0.3 * (i % 2))], [Vector2(0.12, 0.3), Vector2(0.1, 0.24), Vector2(0.02, 0.05)], 5, [Color(0.75, 0.14, 0.11), Color(0.9, 0.5, 0.42), Color(0.55, 0.05, 0.05)][i % 3], Vector3.BACK)
				g.xf = turn
			g.tube("grain", [Vector3(0.05, 0.1, 0), Vector3(0.08, 0.6, 0.02), Vector3(0.12, 0.95, 0.03)], [0.27, 0.22, 0.27], 7, Food.BONE, Vector3.BACK)
			g.cylinder("food", 0.14, 0.03, Vector3(0.122, 0.955, 0.03), Color(0.65, 0.1, 0.08), 6)
		"clipboard":
			g.box("wood", Vector3(0.2, 0.28, 0.015), Vector3(0, 0.02, -0.06), Color(0.8, 0.6, 0.42), 4.0, Vector3(-0.6, 0, 0))
			g.box("cloth", Vector3(0.17, 0.23, 0.018), Vector3(0, 0.015, -0.058), Color(1.05, 1.05, 1.0), 4.0, Vector3(-0.6, 0, 0))
			var tilt := g.place(Vector3(0, 0.015, -0.058), Vector3(-0.6, 0, 0))
			g.box("metal", Vector3(0.08, 0.03, 0.03), Vector3(0, 0.125, 0), STEEL)
			for i in 6:  # a long list of what is wrong with your cart
				for z: float in [-0.0095, 0.0095]:
					g.box("rubber", Vector3(0.1 + 0.03 * (i % 2), 0.007, 0.001), Vector3(-0.01, 0.075 - 0.03 * i, z), Color.WHITE)
			g.xf = tilt
		"truck":
			_truck(g)
		"truck_door":  # hinged where x is 0
			var x := -0.53 if n else 0.53
			g.box("metal", Vector3(1.075, 1.84, 0.06), Vector3(x, 2.02, 0), Color(0.94, 0.92, 0.86), 0.4)
			for y: float in [1.35, 2.7]:
				g.box("metal", Vector3(0.95, 0.05, 0.03), Vector3(x, y, 0.04), STEEL)
			g.box("metal", Vector3(0.05, 1.1, 0.05), Vector3(x * 1.8, 2.0, 0.05), STEEL)
			g.box("rubber", Vector3(0.42, 0.34, 0.02), Vector3(x, 2.42, 0.035), Color(2.2, 2.8, 3.2), 1.0)
		"car":
			if n == 6:
				_van(g)
			else:
				_car(g, [Color(0.75, 0.25, 0.2), Color(0.35, 0.5, 0.65), Color(0.85, 0.8, 0.65), Color(0.35, 0.45, 0.35), Color(0.3, 0.3, 0.34), Color(0.98, 0.72, 0.08)][n], n == 5)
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
		0:  # meat, with some fat on it
			g.crease = 1.0
			Food._chunk(g, Vector3.ZERO, 0.075, 2, Color(0.68, 0.1, 0.08))
			Food._chunk(g, Vector3(0.05, 0.018, 0.02), 0.045, 5, Color(0.92, 0.58, 0.5))
			Food._chunk(g, Vector3(-0.045, 0.02, -0.02), 0.035, 3, Color(0.5, 0.05, 0.05))
		1:  # bone
			Food._bone(g, Vector3(-0.12, 0, 0), Vector3(0.12, 0, 0), 0.017)
			g.tube("food", [Vector3(-0.095, 0, 0), Vector3(-0.06, 0.004, 0), Vector3(-0.02, 0, 0.004), Vector3(0.02, 0.012, 0.01)], [0.016, 0.034, 0.03, 0.005], 6, Color(0.68, 0.1, 0.08))
		2:  # guts
			var path: Array = []
			var radii: Array = []
			for i in 13:
				path.append(Vector3(-0.15 + 0.025 * i, 0.022 + 0.016 * sin(i * 1.3), 0.055 * sin(i * 1.05)))
				radii.append(0.008 if i in [0, 12] else 0.021 + 0.005 * sin(i * 2.6))
			g.tube("food", path, radii, 6, Color(0.92, 0.52, 0.5), Vector3.UP, Vector2(1, 6))
		3:  # hand
			var back := g.place(Vector3(0, 0.0, -0.03), Vector3(0, 0, PI / 2))
			Hands.add(g, Color(0.9, 0.7, 0.55), Hands.CAN, 1.0, 0.0)
			g.xf = back
			Food._chunk(g, Vector3(0, 0.045, 0.06), 0.028, 4, Color(0.6, 0.06, 0.06))
			g.tube("grain", [Vector3(0, 0.045, 0.06), Vector3(0.002, 0.045, 0.1)], [0.01, 0.012], 5, Food.BONE)
		4:  # eye, and what it hung on
			g.crease = 1.0
			g.loft("grain", [[-0.045, 0.016, 0.016], [-0.03, 0.034, 0.034], [0.0, 0.045, 0.045], [0.03, 0.034, 0.034], [0.04, 0.022, 0.022]], 9, Vector3.ZERO, Color(1.05, 1.03, 0.98), Vector2.ONE, Vector3(-PI / 2, 0, 0))
			g.cylinder("grain", 0.022, 0.004, Vector3(0, 0, -0.041), Color(0.25, 0.5, 0.75), 9, 0.018, Vector3(-PI / 2, 0, 0))
			g.cylinder("grain", 0.01, 0.004, Vector3(0, 0, -0.044), Color(0.04, 0.04, 0.05), 7, -1.0, Vector3(-PI / 2, 0, 0))
			g.tube("food", [Vector3(0, 0, 0.038), Vector3(0.012, -0.012, 0.07), Vector3(-0.012, -0.028, 0.1), Vector3(0.01, -0.034, 0.13)], [0.014, 0.009, 0.007, 0.003], 5, Color(0.75, 0.15, 0.13))
		5:  # boot, still occupied
			var leather := Color(0.42, 0.28, 0.18)
			var side := g.place(Vector3.ZERO, Vector3(0, PI / 2, 0))  # x runs towards the toes
			g.slab("grain", [-0.09, -0.035, 0.14, -0.035, 0.15, -0.012, 0.12, 0.012, 0.055, 0.028, 0.02, 0.055, 0.012, 0.11, -0.085, 0.11, -0.095, 0.03], 0.088, leather, 0.88)
			g.slab("rubber", [-0.1, -0.05, 0.15, -0.05, 0.16, -0.034, -0.1, -0.034], 0.094, Color(0.9, 0.9, 0.9))
			g.box("rubber", Vector3(0.05, 0.02, 0.092), Vector3(-0.074, -0.058, 0), Color(0.9, 0.9, 0.9))
			for i in 4:
				g.box("cloth", Vector3(0.006, 0.006, 0.05), Vector3(0.022 + 0.013 * i, 0.09 - 0.017 * i, 0) if i < 3 else Vector3(0.075, 0.03, 0), Color(0.95, 0.9, 0.8))
			g.tube("cloth", [Vector3(-0.036, 0.09, 0), Vector3(-0.036, 0.135, 0), Vector3(-0.036, 0.14, 0)], [Vector2(0.037, 0.04), Vector2(0.036, 0.038), Vector2(0.03, 0.032)], 8, Color(0.95, 0.95, 0.9), Vector3.RIGHT)
			g.tube("food", [Vector3(-0.036, 0.13, 0), Vector3(-0.036, 0.155, 0), Vector3(-0.036, 0.16, 0)], [0.029, 0.031, 0.016], 7, Color(0.68, 0.1, 0.08), Vector3.RIGHT)
			g.tube("grain", [Vector3(-0.036, 0.15, 0), Vector3(-0.034, 0.195, 0.003)], [0.011, 0.013], 5, Food.BONE, Vector3.RIGHT)
			g.xf = side


const NAAN := [-0.03, -0.13, 0.03, -0.132, 0.085, -0.1, 0.112, -0.045, 0.108, 0.02, 0.08, 0.085, 0.035, 0.14, 0.005, 0.158, -0.03, 0.142, -0.078, 0.085, -0.108, 0.02, -0.113, -0.045, -0.085, -0.1]


static func _lime(g: Geo, at: Vector3, r: float, rot: Vector3) -> void:
	var old := g.place(at, rot)
	g.cylinder("food", r, 0.01, Vector3.ZERO, Color(0.35, 0.68, 0.14), 9)
	g.cylinder("food", r * 0.86, 0.0112, Vector3.ZERO, Color(0.92, 1.05, 0.72), 9)
	for i in 6:
		var turn := g.place(Vector3.ZERO, Vector3(0, TAU * i / 6.0, 0))
		for s: float in [-1.0, 1.0]:
			var a := Vector3(0, 0.0062 * s, r * 0.12)
			var b := Vector3(r * 0.32, 0.0062 * s, r * 0.72)
			var c := Vector3(-r * 0.32, 0.0062 * s, r * 0.72)
			if s > 0.0:
				g.tri("food", a, c, b, Color(0.66, 0.9, 0.34))
			else:
				g.tri("food", a, b, c, Color(0.66, 0.9, 0.34))
		g.xf = turn
	g.xf = old


## A folded tortilla full of meat, lying along Z with the opening up.
static func _taco(g: Geo) -> void:
	var was := g.crease
	g.crease = 1.0
	for s: float in [-1.0, 1.0]:
		var half: Array = []
		for k in 9:
			var a := PI * k / 8.0
			half.append_array([cos(a) * 0.134, sin(a) * (0.122 + 0.004 * (k % 2))])
		var old := g.place(Vector3(s * 0.018, 0.012, 0), Vector3(-s * 0.26, PI / 2, 0))
		g.slab("food", half, 0.009, Color(1.0, 0.8, 0.4), 0.94, Color(0.9, 0.62, 0.28))
		for i in 4:  # scorch marks
			g.cylinder("food", 0.013 + 0.003 * (i % 2), 0.0105, Vector3(-0.075 + 0.05 * i, 0.034 + 0.022 * (i % 2), 0), Color(0.72, 0.46, 0.2), 6, -1.0, Vector3(PI / 2, 0, 0))
		g.xf = old
	g.tube("food", [Vector3(0, 0.03, -0.138), Vector3(0, 0.014, -0.125), Vector3(0, 0.012, 0), Vector3(0, 0.014, 0.125), Vector3(0, 0.03, 0.138)], [Vector2(0.004, 0.012), Vector2(0.011, 0.022), Vector2(0.012, 0.024), Vector2(0.011, 0.022), Vector2(0.004, 0.012)], 7, Color(1.0, 0.8, 0.4), Vector3.UP, Vector2(1, 3))
	g.tube("food", [Vector3(0, 0.04, -0.118), Vector3(0, 0.066, -0.08), Vector3(0, 0.078, 0), Vector3(0, 0.066, 0.08), Vector3(0, 0.04, 0.118)], [Vector2(0.02, 0.012), Vector2(0.026, 0.024), Vector2(0.03, 0.029), Vector2(0.026, 0.024), Vector2(0.02, 0.012)], 6, Color(0.5, 0.2, 0.1), Vector3.UP, Vector2(1, 3))
	for i in 11:  # shavings
		var z := -0.09 + 0.018 * i
		Food._chunk(g, Vector3(0.017 * sin(i * 2.3), 0.11 - 3.4 * z * z, z), 0.018, i, [Color(0.74, 0.3, 0.13), Color(0.56, 0.2, 0.09), Color(0.86, 0.42, 0.18)][i % 3])
	g.crease = was


## Finished food. Toppings are added separately so they can be switched on.
static func _dish(g: Geo, who: int) -> void:
	g.crease = 1.0
	match who:
		Rules.FRANK:
			# A paper boat, a bun that is open at the top, and a sausage too long for it.
			for s: float in [-1.0, 1.0]:
				g.box("cloth", Vector3(0.004, 0.045, 0.27), Vector3(s * 0.066, 0.024, 0), Color(1.0, 0.97, 0.9), 4.0, Vector3(0, 0, -s * 0.35))
				g.box("cloth", Vector3(0.0045, 0.012, 0.271), Vector3(s * 0.071, 0.038, 0), Color(0.88, 0.2, 0.16), 4.0, Vector3(0, 0, -s * 0.35))
				g.box("cloth", Vector3(0.12, 0.04, 0.004), Vector3(0, 0.022, s * 0.136), Color(1.0, 0.97, 0.9), 4.0, Vector3(s * 0.3, 0, 0))
				g.tube("food", [Vector3(s * 0.018, 0.034, -0.142), Vector3(s * 0.027, 0.036, -0.128), Vector3(s * 0.034, 0.039, -0.09), Vector3(s * 0.036, 0.04, 0), Vector3(s * 0.034, 0.039, 0.09), Vector3(s * 0.027, 0.036, 0.128), Vector3(s * 0.018, 0.034, 0.142)],
					[Vector2(0.01, 0.01), Vector2(0.027, 0.021), Vector2(0.034, 0.026), Vector2(0.035, 0.027), Vector2(0.034, 0.026), Vector2(0.027, 0.021), Vector2(0.01, 0.01)], 7, Color(1.0, 0.7, 0.36), Vector3.UP, Vector2(1, 3))
			g.box("cloth", Vector3(0.12, 0.004, 0.27), Vector3(0, 0.004, 0), Color(0.95, 0.9, 0.82), 4.0)
			g.box("food", Vector3(0.05, 0.03, 0.23), Vector3(0, 0.025, 0), Color(1.0, 0.86, 0.6))
			g.tube("food", [Vector3(0, 0.07, -0.18), Vector3(0, 0.068, -0.172), Vector3(0, 0.063, -0.15), Vector3(0, 0.058, 0), Vector3(0, 0.063, 0.15), Vector3(0, 0.068, 0.172), Vector3(0, 0.07, 0.18)], [0.007, 0.012, 0.024, 0.026, 0.024, 0.012, 0.007], 7, Color(0.78, 0.32, 0.17), Vector3.UP, Vector2(1, 3))
		Rules.LEE:
			g.loft("grain", [[0, 0.052, 0.052], [0.012, 0.05, 0.05], [0.03, 0.078, 0.078], [0.08, 0.108, 0.108], [0.087, 0.112, 0.112], [0.087, 0.104, 0.104], [0.072, 0.1, 0.1]], 10, Vector3.ZERO, Color(0.95, 0.96, 1.0), Vector2(3, 1), Vector3.ZERO, false)
			g.loft("cloth", [[0.056, 0.0945, 0.0945], [0.07, 0.103, 0.103]], 10, Vector3.ZERO, Color(0.25, 0.4, 0.8), Vector2.ONE, Vector3.ZERO, false)
			g.cylinder("broth", 0.102, 0.012, Vector3(0, 0.072, 0), Color(0.85, 0.55, 0.25), 10)
			var old := g.place(Vector3(0, 0.072, 0))
			Food.nest(g, 0.085, 0.0075, 6, Color(1.0, 0.86, 0.5))
			g.xf = old
			for s: float in [-1.0, 1.0]:  # chopsticks across the rim
				g.tube("wood", [Vector3(-0.13, 0.098, 0.045 + s * 0.006), Vector3(0.15, 0.094, 0.062 + s * 0.012)], [0.003, 0.0048], 4, Color(0.75, 0.3, 0.2))
		Rules.RAJ:
			g.loft("metal", [[0.0, 0.135, 0.135], [0.006, 0.145, 0.145], [0.02, 0.155, 0.155], [0.02, 0.149, 0.149], [0.007, 0.14, 0.14]], 12, Vector3.ZERO, STEEL, Vector2(4, 1))
			var old := g.place(Vector3(-0.015, 0.026, 0.0), Vector3(-PI / 2, 0.35, 0))
			g.slab("food", NAAN, 0.03, Color(0.98, 0.78, 0.48), 0.88, Color(0.92, 0.64, 0.36))
			for i in 8:  # blisters, some of them burnt
				g.loft("food", [[0.0, 0.021 - 0.001 * i, 0.018], [0.005, 0.012, 0.01], [0.0065, 0.003, 0.003]], 6, Vector3(0.072 * sin(i * 2.4), 0.01 + 0.085 * cos(i * 1.9), 0.0145), Color(0.6, 0.34, 0.16) if i % 2 else Color(1.0, 0.86, 0.6), Vector2.ONE, Vector3(PI / 2, 0, 0))
			g.xf = old
		Rules.TITO:
			# On a sheet of paper in a little steel tray.
			g.box("metal", Vector3(0.2, 0.006, 0.3), Vector3(0, 0.003, 0), STEEL, 2.0)
			for s: float in [-1.0, 1.0]:
				g.box("metal", Vector3(0.005, 0.016, 0.3), Vector3(s * 0.1, 0.01, 0), STEEL.lightened(0.1), 2.0)
				g.box("metal", Vector3(0.2, 0.016, 0.005), Vector3(0, 0.01, s * 0.15), STEEL.lightened(0.1), 2.0)
			g.box("cloth", Vector3(0.176, 0.003, 0.27), Vector3(0, 0.0085, 0), Color(1.0, 0.97, 0.9), 4.0, Vector3(0, 0.07, 0))
			for i in 4:
				g.box("cloth", Vector3(0.022, 0.0036, 0.27), Vector3(-0.066 + 0.044 * i, 0.0085, -0.004 * (i - 1.5)), Color(0.9, 0.24, 0.18), 4.0, Vector3(0, 0.07, 0))
			var old := g.place(Vector3(0, 0.008, 0))
			_taco(g)
			g.xf = old


static func topping(who: int, which: int) -> ArrayMesh:
	var key := "top/%d/%d" % [who, which]
	if _cache.has(key):
		return _cache[key]
	var g := Geo.new()
	g.asset = "dish_" + OWNERS[who]
	g.crease = 1.0
	var i := who * 2 + which
	match i:
		0, 1:  # one squirt from end to end
			var path: Array = []
			var radii: Array = []
			for k in 13:
				path.append(Vector3((0.013 if k % 2 else -0.013) + (0.008 if i else -0.008), 0.086 + 0.0004 * absf(k - 6.0) ** 1.3, -0.132 + 0.022 * k))
				radii.append(0.0025 if k in [0, 12] else 0.0062)
			g.tube("food", path, radii, 5, Color(0.95, 0.1, 0.05) if i == 0 else Color(1.0, 0.82, 0.05))
		2:
			for k in 10:
				var at := Vector3(sin(k * 2.4) * (0.02 + 0.006 * k), 0.112, cos(k * 2.4) * (0.02 + 0.005 * k))
				g.tube("food", [at - Vector3(0, 0.005, 0), at + Vector3(0.002, 0.006, 0.002)], [0.0095, 0.0095], 6, Color(0.35, 0.85, 0.25) if k % 3 else Color(0.8, 1.0, 0.6), Vector3.BACK)
		3:  # half an egg, cut side up
			for s: float in [-1.0, 1.0]:
				var old := g.place(Vector3(0.028 + 0.012 * s, 0.112, -0.022 + 0.032 * s), Vector3(0.15, 0.5 * s, -0.2))
				g.loft("food", [[-0.02, 0.01, 0.014], [-0.008, 0.022, 0.028], [0.004, 0.024, 0.031]], 8, Vector3.ZERO, Color(1.1, 1.1, 1.05))
				g.loft("food", [[0.003, 0.0125, 0.0125], [0.006, 0.0115, 0.0115]], 7, Vector3(0, 0, 0.004), Color(1.1, 0.6, 0.1))
				g.xf = old
		4, 5:  # a puddle with bits in it
			var red := i == 4
			var mid := Vector3(-0.03, 0.043, 0.03) if red else Vector3(0.0, 0.043, -0.05)
			var c := Color(1.0, 0.46, 0.05) if red else Color(0.35, 0.75, 0.15)
			g.boxy = 0.25
			g.loft("food", [[0.0, 0.062, 0.048], [0.007, 0.056, 0.043], [0.011, 0.036, 0.028, 0.004]], 8, mid, c, Vector2.ONE, Vector3(0, 0.6, 0))
			g.boxy = 0.0
			for k in 4:
				var at := mid + Vector3(sin(k * 1.9) * 0.03, 0.012, cos(k * 1.9) * 0.02)
				if red:
					Food._chunk(g, at, 0.013, k, Color(0.72, 0.3, 0.1))
				else:
					Food._leaf(g, [at - Vector3(0, 0, 0.012), at + Vector3(0, 0.005, 0), at + Vector3(0, 0, 0.014)], [0.003, 0.009, 0.002], Color(0.25, 0.55, 0.15), Color(0.5, 0.88, 0.3))
		6:  # salsa, all along the top
			var path: Array = []
			var radii: Array = []
			for k in 9:
				var z := -0.092 + 0.023 * k
				path.append(Vector3(0.011 if k % 2 else -0.011, 0.134 - 3.2 * z * z, z))
				radii.append(0.004 if k in [0, 8] else 0.0095)
			g.tube("food", path, radii, 5, Color(0.92, 0.1, 0.04))
			for k in 5:
				var z := -0.07 + 0.035 * k
				Food._chunk(g, Vector3(0.014 * sin(k * 2.0), 0.143 - 3.2 * z * z, z), 0.009, k, Color(1.0, 0.3, 0.14) if k % 2 else Color(1.0, 0.95, 0.86))
		7:  # stuck in between
			for s: float in [-1.0, 1.0]:
				_lime(g, Vector3(0.004 * s, 0.128, 0.052 * s), 0.036, Vector3(0.25 * s, 0.3, PI / 2 - 0.2 * s))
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
	var white := Color(0.98, 0.96, 0.9)
	g.box("metal", Vector3(2.2, 0.08, 3.7), Vector3(0, 2.96, 0.95), white, 0.4)  # hollow: the back opens
	g.box("metal", Vector3(2.2, 2.2, 0.08), Vector3(0, 1.85, -0.86), white, 0.4)
	for x: float in [-1.07, 1.07]:
		g.box("metal", Vector3(0.06, 2.2, 3.7), Vector3(x, 1.85, 0.95), white, 0.4)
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


static func _car(g: Geo, c: Color, taxi := false) -> void:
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
	g.box("rubber", Vector3(0.8, 0.16, 0.04), Vector3(0, 0.68, -2.0), Color(0.5, 0.5, 0.5))
	for x: float in [-1.0, 1.0]:
		g.box("metal", Vector3(0.12, 0.1, 0.16), Vector3(x * 0.88, 0.98, -0.75), c)
		for z: float in [-0.45, 0.55]:
			g.box("metal", Vector3(0.03, 0.03, 0.16), Vector3(x * 0.86, 0.78, z + 0.3), STEEL)
	if not taxi:
		return
	g.box("grain", Vector3(0.62, 0.2, 0.24), Vector3(0, 1.51, 0.2), Color(1.25, 1.15, 0.8))
	for z: float in [-0.125, 0.125]:
		for i in 4:  # T A X I would not be readable from anywhere, so: checks
			g.box("rubber", Vector3(0.07, 0.07, 0.01), Vector3(-0.21 + 0.14 * i, 1.48 + 0.07 * (i % 2), 0.2 + z), Color(0.4, 0.4, 0.4))
	for x: float in [-1.0, 1.0]:
		for i in 14:
			g.box("rubber", Vector3(0.012, 0.075, 0.13), Vector3(x * 0.842, 0.66 + 0.075 * (i % 2), -0.95 + 0.13 * i), Color(0.4, 0.4, 0.4))


## Somebody's delivery, parked for the day. The best thing on the street to hide behind.
static func _van(g: Geo) -> void:
	var c := Color(0.92, 0.9, 0.84)
	for z: float in [-1.55, 1.5]:
		for x: float in [-0.84, 0.84]:
			_wheel(g, Vector3(x, 0.36, z), 0.36)
	g.box("metal", Vector3(1.9, 0.75, 4.8), Vector3(0, 0.78, 0), c, 0.6)
	g.box("metal", Vector3(1.88, 1.2, 3.5), Vector3(0, 1.72, 0.62), c, 0.6, Vector3.ZERO, Vector2(0.93, 0.98))
	g.box("rubber", Vector3(1.74, 0.75, 1.3), Vector3(0, 1.5, -1.3), Color(1.4, 1.8, 2.1), 1.0, Vector3.ZERO, Vector2(0.9, 0.5))
	for x: float in [-1.0, 1.0]:
		g.box("rubber", Vector3(0.03, 0.5, 0.75), Vector3(x * 0.93, 1.6, -0.7), Color(1.4, 1.8, 2.1))
		g.box("sign_shop%d" % (4 if x > 0.0 else 0), Vector3(0.02, 0.62, 2.3), Vector3(x * 0.945, 1.55, 0.95), Color.WHITE, 0.0)
		g.box("grain", Vector3(0.28, 0.18, 0.05), Vector3(x * 0.7, 0.85, -2.4), Color(1.2, 1.15, 0.95))
		g.box("grain", Vector3(0.14, 0.34, 0.05), Vector3(x * 0.84, 0.95, 2.4), Color(0.8, 0.1, 0.08))
	for z: float in [-2.42, 2.42]:
		g.box("metal", Vector3(1.86, 0.18, 0.12), Vector3(0, 0.48, z), DARK)
	g.box("rubber", Vector3(1.1, 0.24, 0.04), Vector3(0, 0.82, -2.4), Color(0.5, 0.5, 0.5))
	g.box("metal", Vector3(0.03, 1.5, 0.03), Vector3(0, 1.35, 2.38), DARK)


## Cloth or tiles: the same sheet from both sides, darker underneath. Corners anticlockwise from above.
static func _sheet(g: Geo, tex: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, tiles := Vector2.ONE, under := "", under_color := Color(-1, 0, 0)) -> void:
	g.quad(tex, a, b, c, d, color, tiles)
	g.quad(under if under else tex, b, a, d, c, under_color if under_color.r >= 0.0 else color.darkened(0.25), tiles)


## Something that shines by itself, whatever the light.
static func _glowing(g: Geo, amount: float, draw: Callable) -> void:
	var lit := Geo.new()
	lit.asset = g.asset
	lit.crease = 1.0
	draw.call(lit)
	g.merge(lit, Transform3D.IDENTITY, 0.0, amount)


## The shelf customers eat off, at the same height on every cart.
static func _shelf(g: Geo, tex: String, color: Color, legs: Color) -> void:
	g.box(tex, Vector3(1.7, 0.035, 0.24), Vector3(0, 1.13, -0.46), color, 1.5)
	for x: float in [-0.75, 0.0, 0.75]:
		g.box(tex, Vector3(0.05, 0.14, 0.16), Vector3(x, 1.05, -0.46), legs, 2.0)


static func _wheel_with_spokes(g: Geo, hub: Vector3, r: float, spokes: int, rim: String, rim_color: Color, thick: float, spoke_color: Color, spoke: float) -> void:
	for i in 14:
		var a := TAU * i / 14.0
		g.box(rim, Vector3(thick, thick * 0.8, r * 0.47), hub + Vector3(0, cos(a), sin(a)) * (r - thick * 0.4), rim_color, 2.0, Vector3(a, 0, 0))
	for i in spokes:
		g.box("wood" if rim == "wood" else "metal", Vector3(spoke, r * 1.86, spoke), hub, spoke_color, 2.0, Vector3(PI * i / spokes, 0, 0))
	g.cylinder("metal", r * 0.17, thick + 0.06, hub, STEEL, 8, -1.0, Vector3(0, 0, PI / 2))


## Lee's: dark lacquer, drawers, a curved tiled roof, lanterns, and short curtains in his player colour.
static func _noodle_stall(g: Geo, team: Color) -> void:
	var lacquer := Color(0.85, 0.22, 0.15)
	var dark := Color(0.6, 0.4, 0.3)
	g.box("wood", Vector3(1.94, 0.56, 0.88), Vector3(0, 0.67, 0), lacquer, 1.0)
	for x: float in [-0.97, 0.97]:
		for z: float in [-0.44, 0.44]:
			g.box("wood", Vector3(0.09, 2.1, 0.09), Vector3(x, 1.4, z), dark, 2.0)
		g.box("wood", Vector3(0.06, 0.08, 0.9), Vector3(x, 2.36, 0), dark, 2.0)
	for z: float in [-0.45, 0.45]:
		g.box("wood", Vector3(1.96, 0.06, 0.05), Vector3(0, 0.4, z), dark, 2.0)
		g.box("wood", Vector3(2.3, 0.08, 0.06), Vector3(0, 2.4, z), dark, 2.0)
	for i in 8:  # drawers for whatever goes in the soup
		var at := Vector3(-0.66 + 0.44 * (i % 4), 0.55 + 0.23 * (i / 4), 0.445)
		g.box("wood", Vector3(0.4, 0.19, 0.025), at, lacquer.lightened(0.12), 1.5)
		g.cylinder("metal", 0.018, 0.03, at + Vector3(0, 0, 0.022), Color(1.0, 0.8, 0.35), 6, -1.0, Vector3(PI / 2, 0, 0))
	g.box("wood", Vector3(1.88, 0.46, 0.03), Vector3(0, 0.67, -0.45), dark, 1.0)
	g.box("sign_noodle", Vector3(1.8, 0.4, 0.03), Vector3(0, 0.67, -0.46), Color.WHITE, 0.0)
	g.box("wood", Vector3(2.2, 0.06, 1.08), Vector3(0, 0.96, 0), WOODY.darkened(0.25), 1.0)
	_shelf(g, "wood", WOODY.darkened(0.1), dark)
	for x: float in [-1.09, 1.09]:
		_wheel_with_spokes(g, Vector3(x, 0.38, -0.12), 0.38, 4, "wood", dark, 0.065, lacquer, 0.035)
		g.box("wood", Vector3(0.06, 0.4, 0.06), Vector3(x * 0.78, 0.2, 0.36), dark, 2.0)
		g.tube("wood", [Vector3(x * 0.78, 0.76, 0.42), Vector3(x * 0.78, 0.8, 0.86), Vector3(x * 0.78, 0.86, 1.0)], [0.026, 0.026, 0.022], 6, dark.lightened(0.1))
	g.cylinder("metal", 0.03, 2.1, Vector3(0, 0.38, -0.12), DARK, 6, -1.0, Vector3(0, 0, PI / 2))
	g.cylinder("wood", 0.025, 1.76, Vector3(0, 0.8, 0.86), dark.lightened(0.1), 7, -1.0, Vector3(0, 0, PI / 2))
	# The roof sags in the middle of each slope and turns up at the corners.
	var tiles := Color(0.62, 1.0, 1.0)
	var across := [Vector2(-1.32, 0.13), Vector2(-0.95, 0.03), Vector2(0.0, 0.0), Vector2(0.95, 0.03), Vector2(1.32, 0.13)]
	var down := [Vector2(0.0, 2.98), Vector2(0.3, 2.74), Vector2(0.64, 2.57), Vector2(0.98, 2.5)]
	for s: float in [-1.0, 1.0]:
		for i in 4:
			for k in 3:
				var at := func(n: int, m: int) -> Vector3:
					return Vector3(across[n].x, down[m].y + across[n].y * (0.35 + 0.22 * m), down[m].x * s)
				var l := i if s > 0.0 else i + 1
				var r := i + 1 if s > 0.0 else i
				_sheet(g, "roof", at.call(l, k + 1), at.call(r, k + 1), at.call(r, k), at.call(l, k), tiles, Vector2(absf(across[i].x - across[i + 1].x) * 1.5, 0.5), "wood", dark)
		g.tube("wood", [Vector3(-1.32, 2.62, 0.98 * s), Vector3(-0.95, 2.51, 0.98 * s), Vector3(0, 2.48, 0.98 * s), Vector3(0.95, 2.51, 0.98 * s), Vector3(1.32, 2.62, 0.98 * s)], [0.028, 0.026, 0.026, 0.026, 0.028], 5, lacquer)
		g.box("wood", Vector3(0.03, 0.46, 0.7), Vector3(s * 0.97, 2.62, 0), lacquer.darkened(0.15), 1.5, Vector3.ZERO, Vector2(1.0, 0.1))
	g.tube("wood", [Vector3(-1.42, 3.12, 0), Vector3(-1.32, 3.04, 0), Vector3(-0.95, 3.0, 0), Vector3(0.95, 3.0, 0), Vector3(1.32, 3.04, 0), Vector3(1.42, 3.12, 0)], [0.02, 0.048, 0.044, 0.044, 0.048, 0.02], 6, lacquer)
	# Curtains, short enough to see who is queueing.
	for i in 5:
		var x := -0.76 + 0.38 * i
		var kick := 0.05 * sin(i * 2.3)
		_sheet(g, "cloth", Vector3(x + 0.175, 2.06, -0.47 + kick), Vector3(x - 0.175, 2.06, -0.47 + kick), Vector3(x - 0.18, 2.37, -0.485), Vector3(x + 0.18, 2.37, -0.485), team, Vector2(0.6, 0.6))
		for side: float in [-1.0, 1.0]:
			g.cylinder("cloth", 0.058, 0.004, Vector3(x, 2.2, -0.478 + kick * 0.55 + 0.006 * side), Color(1.0, 0.97, 0.9), 9, -1.0, Vector3(PI / 2 - kick * 2.0, 0, 0))
	# Paper lanterns.
	_glowing(g, 0.55, func(lit: Geo) -> void:
		for x: float in [-1.16, 1.16]:
			lit.loft("cloth", [[-0.17, 0.05, 0.05], [-0.14, 0.09, 0.09], [-0.06, 0.125, 0.125], [0.06, 0.125, 0.125], [0.14, 0.09, 0.09], [0.17, 0.05, 0.05]], 10, Vector3(x, 2.13, -0.62), Color(0.95, 0.2, 0.12), Vector2(3, 1)))
	for x: float in [-1.16, 1.16]:
		var at := Vector3(x, 2.13, -0.62)
		for y: float in [-0.18, 0.18]:
			g.cylinder("rubber", 0.055, 0.035, at + Vector3(0, y, 0), Color.WHITE, 8)
		g.tube("rubber", [at + Vector3(0, 0.19, 0), Vector3(x, 2.5, -0.62)], [0.006, 0.006], 4, Color.WHITE)
		g.tube("cloth", [at + Vector3(0, -0.19, 0), at + Vector3(0, -0.22, 0), at + Vector3(0, -0.34, 0)], [0.008, 0.02, 0.012], 5, Color(1.0, 0.8, 0.25))
	# A jar of chopsticks.
	g.loft("grain", [[0.0, 0.04, 0.04], [0.1, 0.046, 0.046]], 8, Vector3(-0.93, 0.99, 0.3), Color(0.25, 0.4, 0.8))
	for i in 6:
		g.tube("wood", [Vector3(-0.93, 1.05, 0.3), Vector3(-0.93 + 0.04 * sin(i * 2.0), 1.24, 0.3 + 0.04 * cos(i * 2.0))], [0.004, 0.005], 4, Color(0.85, 0.5, 0.3))


## Raj's: a flat barrow on four bicycle wheels, painted like a lorry, with a clay oven on the end and a tent on top.
static func _tandoor_cart(g: Geo, team: Color) -> void:
	var teal := Color(0.2, 0.68, 0.7)
	var orange := Color(0.98, 0.55, 0.14)
	var pink := Color(0.9, 0.25, 0.5)
	g.box("grain", Vector3(1.98, 0.36, 0.9), Vector3(0, 0.76, 0), teal, 1.0)
	for z: float in [-0.455, 0.455]:
		for y: float in [0.6, 0.925]:
			g.box("cloth", Vector3(2.0, 0.04, 0.016), Vector3(0, y, z), orange, 1.0)
	for i in 9:  # painted diamonds on Raj's side
		g.box("cloth", Vector3(0.13, 0.13, 0.014), Vector3(-0.84 + 0.21 * i, 0.76, 0.452), [orange, pink, Color(1.0, 0.9, 0.35)][i % 3], 1.0, Vector3(0, 0, PI / 4))
		g.box("cloth", Vector3(0.06, 0.06, 0.018), Vector3(-0.84 + 0.21 * i, 0.76, 0.452), Color(1.0, 0.97, 0.9), 1.0, Vector3(0, 0, PI / 4))
	for x: float in [-0.985, 0.985]:
		for i in 3:
			g.box("cloth", Vector3(0.016, 0.15, 0.15), Vector3(x, 0.76, -0.27 + 0.27 * i), [pink, Color(1.0, 0.9, 0.35), pink][i], 1.0, Vector3(PI / 4, 0, 0))
	g.box("sign_naan", Vector3(1.8, 0.29, 0.03), Vector3(0, 0.76, -0.46), Color.WHITE, 0.0)
	g.box("wood", Vector3(2.2, 0.06, 1.08), Vector3(0, 0.96, 0), WOODY, 1.0)
	_shelf(g, "wood", WOODY.lightened(0.1), orange.darkened(0.2))
	# Four thin wheels, and a rack below with the flour.
	for x: float in [-1.07, 1.07]:
		for z: float in [-0.31, 0.31]:
			_wheel_with_spokes(g, Vector3(x, 0.3, z), 0.3, 6, "rubber", Color.WHITE, 0.035, STEEL.lightened(0.15), 0.008)
	for z: float in [-0.31, 0.31]:
		g.cylinder("metal", 0.02, 2.1, Vector3(0, 0.3, z), DARK, 6, -1.0, Vector3(0, 0, PI / 2))
		for x: float in [-0.8, 0.8]:
			g.box("metal", Vector3(0.04, 0.3, 0.04), Vector3(x, 0.45, z), DARK, 2.0)
	g.box("wood", Vector3(1.7, 0.03, 0.7), Vector3(0, 0.335, 0), WOODY.darkened(0.3), 1.0)
	g.crease = 1.0
	g.boxy = 0.6
	for it: Array in [[-0.5, 0.2, 0.0], [-0.02, -0.15, 0.06], [0.46, 0.1, 0.02]]:
		g.loft("cloth", [[0.0, 0.17, 0.12], [0.04, 0.21, 0.15], [0.13, 0.2, 0.14], [0.185, 0.13, 0.09]], 8, Vector3(it[0], 0.35, it[2]), Color(0.95, 0.86, 0.68), Vector2(2, 1), Vector3(0, it[1], 0))
	g.boxy = 0.0
	g.crease = 0.6
	for x: float in [-0.85, 0.85]:
		g.box("wood", Vector3(0.05, 0.05, 0.42), Vector3(x, 0.8, 0.66), WOODY.darkened(0.1), 2.0)
	g.cylinder("wood", 0.025, 1.8, Vector3(0, 0.8, 0.86), WOODY.darkened(0.1), 7, -1.0, Vector3(0, 0, PI / 2))
	# The tandoor: clay, sooty round the mouth, alight inside, skewers leaning in it.
	var oven := Vector3(-1.27, 0.62, 0.06)
	var clay := Color(0.82, 0.46, 0.28)
	g.box("metal", Vector3(0.44, 0.03, 0.44), oven + Vector3(0.02, -0.015, 0), DARK)
	g.tube("metal", [Vector3(-0.98, 0.42, 0.06), oven + Vector3(-0.08, -0.03, 0)], [0.018, 0.018], 5, DARK)
	g.crease = 1.0
	g.loft("grain", [[0.0, 0.17, 0.17], [0.05, 0.2, 0.2], [0.2, 0.22, 0.22], [0.38, 0.17, 0.17], [0.43, 0.15, 0.15]], 10, oven, clay, Vector2(3, 1), Vector3.ZERO, false)
	g.loft("grain", [[0.41, 0.165, 0.165], [0.47, 0.17, 0.17], [0.48, 0.15, 0.15], [0.46, 0.125, 0.125]], 10, oven, clay.darkened(0.45), Vector2(3, 0.4), Vector3.ZERO, false)
	g.inward = true
	g.loft("grain", [[0.3, 0.12, 0.12], [0.47, 0.128, 0.128]], 10, oven, clay.darkened(0.6), Vector2(3, 1), Vector3.ZERO, false)
	g.inward = false
	g.cylinder("coals", 0.13, 0.02, oven + Vector3(0, 0.36, 0), Color.WHITE, 10)
	for i in 3:
		g.tube("metal", [oven + Vector3(0.02 * i, 0.36, -0.04 + 0.04 * i), oven + Vector3(-0.13 + 0.05 * i, 0.74, -0.12 + 0.12 * i)], [0.005, 0.005], 4, STEEL)
		var at := oven + Vector3(-0.08 + 0.04 * i, 0.57, -0.08 + 0.08 * i)
		Food._chunk(g, at, 0.035, i, Color(0.85, 0.35, 0.15))
	# Bamboo and cloth: a tent with a peak, a rug for an edge, marigolds across the front.
	for x: float in [-0.98, 0.98]:
		for z: float in [-0.44, 0.44]:
			g.tube("wood", [Vector3(x, 0.98, z), Vector3(x, 1.4, z), Vector3(x, 1.41, z), Vector3(x, 1.9, z), Vector3(x, 1.91, z), Vector3(x, 2.36, z)], [0.024, 0.024, 0.03, 0.023, 0.029, 0.022], 6, Color(0.95, 0.85, 0.5))
	var peak := [Vector3(-0.42, 3.0, 0), Vector3(0.42, 3.0, 0)]
	for s: float in [-1.0, 1.0]:
		var e := [Vector3(-1.24 * s, 2.36, 0.76 * s), Vector3(1.24 * s, 2.36, 0.76 * s)]
		var m := [Vector3(-0.78 * s, 2.6, 0.38 * s), Vector3(0.78 * s, 2.6, 0.38 * s)]
		var l: Vector3 = peak[0] if s > 0.0 else peak[1]
		var r: Vector3 = peak[1] if s > 0.0 else peak[0]
		var other := [Vector3(1.24 * s, 2.36, -0.76 * s), Vector3(0.78 * s, 2.6, -0.38 * s)]
		_sheet(g, "cloth", e[0], e[1], m[1], m[0], team, Vector2(2.4, 0.5))
		_sheet(g, "cloth", m[0], m[1], r, l, team.lightened(0.15), Vector2(1.6, 0.5))
		_sheet(g, "cloth", e[1], other[0], other[1], m[1], team.darkened(0.08), Vector2(1.5, 0.5))
		_sheet(g, "cloth", m[1], other[1], r, r, team.lightened(0.08), Vector2(1.0, 0.5))
		# The edge, with tassels.
		for part: Array in [[e[0], e[1], 7], [e[1], other[0], 4]]:
			var hang := Vector3(0, -0.13, 0)
			_sheet(g, "rug", part[0] + hang, part[1] + hang, part[1], part[0], Color.WHITE, Vector2(part[2] / 2.0, 0.24))
			for i in part[2] + 1:
				var at: Vector3 = (part[0] as Vector3).lerp(part[1], float(i) / part[2]) + hang
				g.tube("cloth", [at, at + Vector3(0, -0.02, 0), at + Vector3(0, -0.09, 0)], [0.005, 0.017, 0.012], 5, Color(1.0, 0.78, 0.2) if i % 2 else pink)
	g.loft("metal", [[0.0, 0.03, 0.03], [0.05, 0.06, 0.06], [0.1, 0.03, 0.03], [0.13, 0.036, 0.036], [0.2, 0.004, 0.004]], 7, peak[0] - Vector3(0, 0.02, 0), Color(1.0, 0.8, 0.3))
	g.loft("metal", [[0.0, 0.03, 0.03], [0.05, 0.06, 0.06], [0.1, 0.03, 0.03], [0.13, 0.036, 0.036], [0.2, 0.004, 0.004]], 7, peak[1] - Vector3(0, 0.02, 0), Color(1.0, 0.8, 0.3))
	for i in 21:
		var t := i / 20.0
		var dip := 0.2 * absf(sin(t * TAU))
		g.loft("food", [[-0.022, 0.018, 0.018], [0.0, 0.036, 0.036], [0.02, 0.018, 0.018]], 6, Vector3(-0.96 + 1.92 * t, 2.26 - dip, -0.47), Color(1.0, 0.55, 0.06) if i % 3 else Color(1.0, 0.8, 0.12), Vector2.ONE, Vector3(0.4, i, 0))


## Tito's: a tiled trailer with an arched awning, cut-paper flags, meat turning on a spit, and the biggest taco in town.
static func _taqueria(g: Geo, team: Color) -> void:
	var green := Color(0.1, 0.45, 0.26)
	var cream := Color(1.0, 0.95, 0.84)
	var red := Color(0.86, 0.16, 0.12)
	var gold := Color(1.0, 0.76, 0.18)
	var paper: Array[Color] = [Color(0.95, 0.2, 0.55), Color(1.0, 0.8, 0.12), Color(0.15, 0.7, 0.35), Color(1.0, 0.45, 0.1), Color(0.2, 0.5, 0.95)]
	# The body: ribbed metal below, painted tiles above, the sign in front.
	g.box("corrugated", Vector3(1.96, 0.3, 0.88), Vector3(0, 0.55, 0), green.lightened(0.15), 1.0)
	g.box("grain", Vector3(1.98, 0.26, 0.9), Vector3(0, 0.81, 0), cream, 1.0)
	for y: float in [0.4, 0.69]:
		g.box("grain", Vector3(2.0, 0.035, 0.92), Vector3(0, y, 0), red, 1.0)
	for i in 14:
		for row in 2:
			var at := Vector3(-0.91 + 0.14 * i, 0.755 + 0.11 * row, 0.452)
			if (i + row) % 2:
				g.box("grain", Vector3(0.1, 0.09, 0.012), at, Color(0.14, 0.36, 0.72), 1.0)
				g.box("grain", Vector3(0.04, 0.04, 0.016), at, gold, 1.0, Vector3(0, 0, PI / 4))
			else:
				g.box("grain", Vector3(0.05, 0.05, 0.014), at, red, 1.0, Vector3(0, 0, PI / 4))
	g.box("sign_taco", Vector3(1.8, 0.36, 0.03), Vector3(0, 0.72, -0.462), Color.WHITE, 0.0)
	g.box("metal", Vector3(2.2, 0.06, 1.08), Vector3(0, 0.96, 0), STEEL, 1.0)
	g.box("grain", Vector3(2.215, 0.025, 1.095), Vector3(0, 0.945, 0), red, 1.0)
	_shelf(g, "wood", Color(1.0, 0.82, 0.5), green)
	# One axle with car wheels, a leg to stand on, a tow bar, and a bar to push it by.
	for x: float in [-1.0, 1.0]:
		var hub := Vector3(x, 0.24, 0.02)
		g.cylinder("rubber", 0.24, 0.13, hub, Color.WHITE, 12, -1.0, Vector3(0, 0, PI / 2))
		g.cylinder("metal", 0.15, 0.136, hub, STEEL, 10, -1.0, Vector3(0, 0, PI / 2))
		g.cylinder("grain", 0.06, 0.15, hub, red, 6, -1.0, Vector3(0, 0, PI / 2))
		g.box("grain", Vector3(0.17, 0.03, 0.62), Vector3(x, 0.52, 0.02), green, 1.0)
		for s: float in [-1.0, 1.0]:
			g.box("grain", Vector3(0.17, 0.03, 0.18), Vector3(x, 0.46, 0.02 + s * 0.36), green, 1.0, Vector3(s * 0.85, 0, 0))
	g.cylinder("metal", 0.03, 2.0, Vector3(0, 0.24, 0.02), DARK, 6, -1.0, Vector3(0, 0, PI / 2))
	for x: float in [-0.55, 0.55]:
		g.box("metal", Vector3(0.05, 0.22, 0.05), Vector3(x, 0.32, 0.02), DARK, 2.0)
		g.cylinder("metal", 0.022, 0.4, Vector3(x, 0.2, -0.36), DARK, 6)
		g.cylinder("metal", 0.055, 0.02, Vector3(x, 0.01, -0.36), DARK, 7)
	g.tube("metal", [Vector3(-0.85, 0.8, 0.44), Vector3(-0.85, 0.8, 0.8), Vector3(-0.79, 0.8, 0.86), Vector3(0.79, 0.8, 0.86), Vector3(0.85, 0.8, 0.8), Vector3(0.85, 0.8, 0.44)], [0.022, 0.022, 0.022, 0.022, 0.022, 0.022], 6, STEEL)
	# Four posts and an arched awning in stripes.
	for x: float in [-1.02, 1.02]:
		for z: float in [-0.46, 0.46]:
			g.tube("metal", [Vector3(x, 0.98, z), Vector3(x, 2.4, z)], [0.022, 0.022], 6, green, Vector3.BACK)
	var arch: Array[Vector2] = []
	for k in 7:
		var a := PI * k / 6.0
		arch.append(Vector2(cos(a) * 0.78, 2.34 + sin(a) * 0.36))
	for i in 10:
		var x := -1.2 + 0.24 * i
		var c := team if i % 2 == 0 else (team.lightened(0.18) if i % 4 == 1 else cream)
		for k in 6:
			var from := arch[k]
			var to := arch[k + 1]
			_sheet(g, "cloth", Vector3(x, from.y, from.x), Vector3(x + 0.24, from.y, from.x), Vector3(x + 0.24, to.y, to.x), Vector3(x, to.y, to.x), c, Vector2(0.4, 0.4))
		for s: float in [-1.0, 1.0]:  # scallops
			for part: Array in [[0.0, 0.24, 0.0, 0.07], [0.03, 0.21, 0.07, 0.12]]:
				var one := [Vector3(x + part[0], 2.34 - part[3], 0.78 * s), Vector3(x + part[1], 2.34 - part[3], 0.78 * s), Vector3(x + part[1], 2.34 - part[2], 0.78 * s), Vector3(x + part[0], 2.34 - part[2], 0.78 * s)]
				_sheet(g, "cloth", one[0], one[1], one[2], one[3], c, Vector2(0.4, 0.1))
	for x: float in [-1.2, 1.2]:
		for k in 6:
			var from := arch[k]
			var to := arch[k + 1]
			_sheet(g, "cloth", Vector3(x, 2.34, 0), Vector3(x, 2.34, 0), Vector3(x, to.y, to.x), Vector3(x, from.y, from.x), team.darkened(0.12), Vector2(0.5, 0.5))
	# Cut-paper flags across the front, and chilli lights over them.
	for i in 10:
		var x := -0.945 + 0.21 * i
		var y := 2.17 - 0.05 * absf(sin(PI * i / 4.5))
		var c := paper[i % paper.size()]
		_sheet(g, "cloth", Vector3(x - 0.09, y - 0.15, -0.5), Vector3(x + 0.09, y - 0.15, -0.5), Vector3(x + 0.09, y, -0.5), Vector3(x - 0.09, y, -0.5), c, Vector2(0.4, 0.3), "", c)
		for k in 3:  # the ragged edge
			var at := Vector3(x - 0.06 + 0.06 * k, y - 0.15, -0.5)
			g.tri("cloth", at + Vector3(-0.03, 0, 0), at + Vector3(0, -0.04, 0), at + Vector3(0.03, 0, 0), c)
			g.tri("cloth", at + Vector3(0.03, 0, 0), at + Vector3(0, -0.04, 0), at + Vector3(-0.03, 0, 0), c)
		g.box("cloth", Vector3(0.05, 0.05, 0.006), Vector3(x, y - 0.075, -0.5), cream, 1.0, Vector3(0, 0, PI / 4))
		for k: float in [-1.0, 1.0]:
			g.box("cloth", Vector3(0.022, 0.022, 0.006), Vector3(x + 0.055 * k, y - 0.04, -0.5), cream, 1.0, Vector3(0, 0, PI / 4))
	g.box("rubber", Vector3(2.04, 0.008, 0.008), Vector3(0, 2.18, -0.5), Color(0.5, 0.5, 0.5))
	_glowing(g, 0.9, func(lit: Geo) -> void:
		for i in 13:
			var at := Vector3(-1.14 + 0.19 * i, 2.27, -0.81)
			lit.tube("grain", [at, at + Vector3(0, -0.02, 0), at + Vector3(0.006, -0.07, 0), at + Vector3(0.026, -0.11, 0)], [0.01, 0.02, 0.016, 0.003], 5, Color(1.0, 0.2, 0.08) if i % 3 else Color(1.0, 0.7, 0.1)))
	# The spit, on its own shelf: meat on a rod, a pineapple on top, fire behind.
	var spit := Vector3(1.3, 0.96, 0.04)
	g.box("metal", Vector3(0.42, 0.03, 0.5), spit + Vector3(0.0, -0.015, 0), DARK)
	g.tube("metal", [Vector3(0.98, 0.6, 0.04), spit + Vector3(0.1, -0.03, 0)], [0.018, 0.018], 5, DARK)
	g.box("metal", Vector3(0.04, 0.72, 0.36), spit + Vector3(0.19, 0.38, 0), STEEL.darkened(0.2), 1.0)
	for z: float in [-0.19, 0.19]:
		g.box("metal", Vector3(0.13, 0.72, 0.012), spit + Vector3(0.14, 0.38, z), STEEL.darkened(0.1), 1.0)
	_glowing(g, 0.7, func(lit: Geo) -> void:
		for i in 4:
			lit.box("coals", Vector3(0.012, 0.13, 0.32), spit + Vector3(0.166, 0.12 + 0.165 * i, 0), Color(1.0, 0.75, 0.6), 2.0))
	g.crease = 1.0
	g.cylinder("metal", 0.14, 0.02, spit + Vector3(-0.03, 0.02, 0), STEEL, 10)
	g.cylinder("metal", 0.01, 0.86, spit + Vector3(-0.03, 0.43, 0), STEEL, 6)
	for i in 7:  # slices, wider towards the top
		var r := 0.068 + 0.0105 * i + 0.005 * sin(i * 2.7)
		g.loft("food", [[0.0, r * 0.86, r * 0.84], [0.03, r, r * 0.97], [0.062, r * 1.02, r], [0.084, r * 0.88, r * 0.9]], 9, spit + Vector3(-0.03 + 0.004 * sin(i * 1.9), 0.06 + 0.078 * i, 0.004 * cos(i * 2.2)), [Color(0.78, 0.3, 0.12), Color(0.62, 0.2, 0.09), Color(0.88, 0.4, 0.16)][i % 3], Vector2(3, 1), Vector3(0, i * 0.7, 0))
	g.loft("food", [[0.0, 0.05, 0.05], [0.03, 0.068, 0.068], [0.1, 0.066, 0.066], [0.14, 0.036, 0.036]], 8, spit + Vector3(-0.03, 0.61, 0), Color(1.0, 0.72, 0.14), Vector2(3, 2))
	for i in 6:
		var turn := g.place(spit + Vector3(-0.03, 0.74, 0), Vector3(0, TAU * i / 6.0, 0))
		Food._leaf(g, [Vector3(0, 0, 0.008), Vector3(0, 0.07, 0.025), Vector3(0, 0.12 + 0.02 * (i % 2), 0.075)], [0.016, 0.014, 0.003], Color(0.25, 0.58, 0.2))
		g.xf = turn
	# Hot sauces along the front, music on the end.
	for i in 4:
		var at := Vector3(0.52 + 0.13 * i, 0.985, -0.24)
		var c: Color = [red, Color(0.35, 0.65, 0.15), Color(1.0, 0.5, 0.08), Color(0.45, 0.12, 0.08)][i]
		g.loft("grain", [[0.0, 0.034, 0.034], [0.12, 0.034, 0.034], [0.15, 0.014, 0.014], [0.19, 0.013, 0.013]], 8, at, c)
		g.loft("cloth", [[0.03, 0.035, 0.035], [0.09, 0.035, 0.035]], 8, at, cream, Vector2(2, 1), Vector3.ZERO, false)
		g.cylinder("grain", 0.017, 0.035, at + Vector3(0, 0.2, 0), paper[i], 7)
	g.crease = 0.6
	var radio := Vector3(-0.9, 1.075, 0.32)
	g.box("rubber", Vector3(0.3, 0.17, 0.09), radio, Color.WHITE, 2.0)
	g.box("metal", Vector3(0.09, 0.05, 0.004), radio + Vector3(0, 0.03, 0.046), STEEL)
	for x: float in [-0.095, 0.095]:
		g.cylinder("metal", 0.05, 0.006, radio + Vector3(x, -0.01, 0.046), STEEL, 9, -1.0, Vector3(PI / 2, 0, 0))
		g.cylinder("rubber", 0.038, 0.008, radio + Vector3(x, -0.01, 0.046), Color(0.6, 0.6, 0.6), 9, -1.0, Vector3(PI / 2, 0, 0))
	g.tube("metal", [radio + Vector3(-0.12, 0.08, 0), radio + Vector3(-0.12, 0.13, 0), radio + Vector3(0.12, 0.13, 0), radio + Vector3(0.12, 0.08, 0)], [0.007, 0.007, 0.007, 0.007], 4, STEEL)
	# The taco.
	for x: float in [-0.3, 0.3]:
		g.cylinder("metal", 0.03, 0.2, Vector3(x, 2.72, 0), STEEL, 6)
	var old := g.place(Vector3(0, 2.72, 0), Vector3(0.12, PI / 2, 0), 5.2)
	_taco(g)
	g.crease = 1.0
	for i in 7:  # lettuce, so that nobody takes it for a purse
		var turn := g.place(Vector3(0.026 if i % 2 else -0.026, 0.088 - 2.2 * (0.03 * (i - 3)) ** 2, 0.03 * (i - 3)), Vector3(0, PI / 2 if i % 2 else -PI / 2, 0))
		Food._leaf(g, [Vector3(0, -0.01, -0.01), Vector3(0, 0.022, 0.012), Vector3(0, 0.012, 0.034)], [0.016, 0.022, 0.012], Color(0.42, 0.75, 0.22))
		g.xf = turn
	g.xf = old


## The kind that stands on every corner in New York: a dented steel box, steam lids, a gas bottle and a big umbrella.
static func _street_cart(g: Geo, team: Color) -> void:
	var steel := Color(0.86, 0.88, 0.92)
	var red := Color(0.86, 0.14, 0.1)
	var yellow := Color(1.0, 0.8, 0.16)
	# Box, in riveted panels.
	g.box("metal", Vector3(1.96, 0.62, 0.9), Vector3(0, 0.63, 0), steel.darkened(0.1), 1.0)
	for x: float in [-0.98, 0.98]:
		for z: float in [-0.45, 0.45]:
			g.box("metal", Vector3(0.06, 0.64, 0.06), Vector3(x, 0.63, z), STEEL, 2.0)
	for z: float in [-0.455, 0.455]:
		g.box("cloth", Vector3(1.94, 0.12, 0.012), Vector3(0, 0.39, z), red, 1.0)
		g.box("cloth", Vector3(1.94, 0.035, 0.014), Vector3(0, 0.47, z), yellow, 1.0)
		g.box("metal", Vector3(2.0, 0.05, 0.04), Vector3(0, 0.325, z), STEEL, 2.0)
	for x: float in [-0.985, 0.985]:
		g.box("cloth", Vector3(0.012, 0.12, 0.88), Vector3(x, 0.39, 0), red, 1.0)
		g.box("cloth", Vector3(0.014, 0.035, 0.88), Vector3(x, 0.47, 0), yellow, 1.0)
	# Two cupboard doors on Frank's side, the sign on the other.
	for x: float in [-0.48, 0.48]:
		g.box("metal", Vector3(0.84, 0.34, 0.016), Vector3(x, 0.68, 0.453), steel, 1.0)
		g.box("metal", Vector3(0.16, 0.022, 0.03), Vector3(x, 0.8, 0.468), DARK)
	g.box("metal", Vector3(1.86, 0.4, 0.02), Vector3(0, 0.7, -0.455), yellow, 1.0)
	g.box("sign_hotdog", Vector3(1.8, 0.36, 0.03), Vector3(0, 0.7, -0.46), Color.WHITE, 0.0)
	# Counter with a rolled edge, and the shelf customers eat off.
	g.box("metal", Vector3(2.16, 0.045, 1.06), Vector3(0, 0.965, 0), steel.darkened(0.06), 1.0)
	for z: float in [-0.53, 0.53]:
		g.cylinder("metal", 0.024, 2.16, Vector3(0, 0.965, z), STEEL.lightened(0.2), 6, -1.0, Vector3(0, 0, PI / 2))
	for x: float in [-1.08, 1.08]:
		g.cylinder("metal", 0.024, 1.06, Vector3(x, 0.965, 0), STEEL.lightened(0.2), 6, -1.0, Vector3(PI / 2, 0, 0))
	g.box("metal", Vector3(1.7, 0.02, 0.24), Vector3(0, 1.1375, -0.46), steel, 1.5)
	g.box("metal", Vector3(1.7, 0.035, 0.012), Vector3(0, 1.135, -0.58), STEEL.lightened(0.2), 1.5)
	for x: float in [-0.75, 0.0, 0.75]:
		g.box("metal", Vector3(0.025, 0.15, 0.16), Vector3(x, 1.05, -0.45), STEEL.darkened(0.2), 2.0)
	# Tyres under red mudguards, a leg at each corner of Frank's side, and a bar to push.
	for x: float in [-1.09, 1.09]:
		var hub := Vector3(x, 0.31, -0.12)
		g.cylinder("rubber", 0.31, 0.11, hub, Color.WHITE, 12, -1.0, Vector3(0, 0, PI / 2))
		g.cylinder("metal", 0.19, 0.12, hub, STEEL.lightened(0.15), 10, -1.0, Vector3(0, 0, PI / 2))
		g.cylinder("cloth", 0.075, 0.14, hub, red, 8, -1.0, Vector3(0, 0, PI / 2))
		for i in 5:
			var a := PI * (i - 2) / 6.0
			g.box("metal", Vector3(0.17, 0.018, 0.2), hub + Vector3(0, cos(a), sin(a)) * 0.36, red, 1.0, Vector3(a, 0, 0))
	g.cylinder("metal", 0.03, 2.1, Vector3(0, 0.31, -0.12), DARK, 6, -1.0, Vector3(0, 0, PI / 2))
	for x: float in [-0.85, 0.85]:
		g.box("metal", Vector3(0.045, 0.32, 0.045), Vector3(x, 0.16, 0.36), DARK, 2.0)
	var steel_bar := [0.022, 0.022, 0.022, 0.022, 0.022, 0.022]
	g.tube("metal", [Vector3(-0.85, 0.8, 0.44), Vector3(-0.85, 0.8, 0.8), Vector3(-0.79, 0.8, 0.86), Vector3(0.79, 0.8, 0.86), Vector3(0.85, 0.8, 0.8), Vector3(0.85, 0.8, 0.44)], steel_bar, 6, STEEL)
	for x: float in [-0.5, 0.5]:
		g.cylinder("rubber", 0.028, 0.34, Vector3(x, 0.8, 0.86), Color.WHITE, 6, -1.0, Vector3(0, 0, PI / 2))
	# Onions and sauerkraut, kept warm under lids.
	g.box("metal", Vector3(0.46, 0.1, 0.25), Vector3(0.79, 1.035, -0.2), steel.darkened(0.15), 1.0)
	for x: float in [0.68, 0.9]:
		g.crease = 1.0
		g.loft("metal", [[0.0, 0.102, 0.102], [0.012, 0.102, 0.102], [0.035, 0.075, 0.075], [0.046, 0.02, 0.02]], 10, Vector3(x, 1.085, -0.2), STEEL.lightened(0.25))
		g.loft("rubber", [[0.0, 0.01, 0.01], [0.014, 0.02, 0.02], [0.028, 0.014, 0.014]], 7, Vector3(x, 1.13, -0.2), Color.WHITE)
	# Gas on one end, cold cans on the other.
	g.box("metal", Vector3(0.3, 0.03, 0.3), Vector3(1.14, 0.42, 0.28), DARK)
	g.loft("grain", [[0.0, 0.1, 0.1], [0.03, 0.13, 0.13], [0.27, 0.13, 0.13], [0.33, 0.08, 0.08], [0.35, 0.03, 0.03]], 10, Vector3(1.15, 0.435, 0.28), Color(0.92, 0.92, 0.9))
	g.cylinder("metal", 0.075, 0.05, Vector3(1.15, 0.81, 0.28), DARK, 8)
	g.crease = 0.6
	g.tube("rubber", [Vector3(1.15, 0.82, 0.28), Vector3(1.17, 0.89, 0.18), Vector3(1.06, 0.86, 0.08), Vector3(0.97, 0.8, 0.08)], [0.012, 0.012, 0.012, 0.012], 5, Color.WHITE)
	var box := Vector3(-1.15, 0.6, 0.27)
	g.box("cloth", Vector3(0.28, 0.02, 0.38), box + Vector3(0, -0.12, 0), red)
	for x: float in [-0.13, 0.13]:
		g.box("cloth", Vector3(0.02, 0.26, 0.38), box + Vector3(x, 0, 0), red, 1.0)
	for z: float in [-0.18, 0.18]:
		g.box("cloth", Vector3(0.28, 0.26, 0.02), box + Vector3(0, 0, z), red, 1.0)
	g.box("grain", Vector3(0.24, 0.02, 0.34), box + Vector3(0, 0.05, 0), Color(0.85, 0.97, 1.05))
	for i in 6:
		var at := box + Vector3(-0.06 + 0.12 * (i % 2), 0.1, -0.11 + 0.11 * (i / 2))
		g.cylinder("metal", 0.036, 0.13, at, [Color(0.85, 0.15, 0.12), Color(0.25, 0.45, 0.95), Color(0.95, 0.6, 0.15)][i % 3], 8, -1.0, Vector3(0.15 * sin(i * 2.0), 0, 0.15 * cos(i * 3.0)))
	_umbrella(g, team, yellow if absf(team.h - yellow.h) > 0.06 else Color(1.0, 0.97, 0.88))


## Tilted, like they all are, so that the pole is out of the cook's way. With a hot dog on top, in case anybody wonders.
static func _umbrella(g: Geo, one: Color, two: Color) -> void:
	var top := Vector3(0.06, 2.74, -0.06)
	g.tube("metal", [Vector3(0.5, 0.98, -0.3), Vector3(0.5, 2.0, -0.3), Vector3(0.44, 2.14, -0.27), top], [0.022, 0.022, 0.022, 0.018], 7, STEEL.lightened(0.15), Vector3.BACK)
	g.cylinder("rubber", 0.036, 0.1, Vector3(0.5, 1.98, -0.3), Color.WHITE, 7)
	g.cylinder("metal", 0.05, 0.05, Vector3(0.5, 1.01, -0.3), DARK, 8)
	var old := g.place(top, Vector3(0.05, 0, -0.06))
	var rings := [Vector2(0.0, 0.07), Vector2(0.55, -0.05), Vector2(1.0, -0.2), Vector2(1.36, -0.39)]
	for i in 8:
		var c := one if i % 2 == 0 else two
		var a := Vector3(sin(TAU * i / 8.0), 0, cos(TAU * i / 8.0))
		var b := Vector3(sin(TAU * (i + 1) / 8.0), 0, cos(TAU * (i + 1) / 8.0))
		for r in 3:
			var low: Vector2 = rings[r + 1]
			var high: Vector2 = rings[r]
			var points: Array[Vector3] = [a * low.x + Vector3.UP * low.y, b * low.x + Vector3.UP * low.y, b * high.x + Vector3.UP * high.y, a * high.x + Vector3.UP * high.y]
			g.quad("cloth", points[0], points[1], points[2], points[3], c, Vector2(low.x, 0.5))
			g.quad("cloth", points[1], points[0], points[3], points[2], c.darkened(0.25), Vector2(low.x, 0.5))
		# The flap round the edge hangs in the other colour.
		var edge: Vector2 = rings[3]
		for half in 2:
			var from := a.lerp(b, half / 2.0) * edge.x + Vector3.UP * edge.y
			var to := a.lerp(b, (half + 1) / 2.0) * edge.x + Vector3.UP * edge.y
			var hang := Vector3(0, -0.17, 0)
			var flap := two if i % 2 == 0 else one
			var p := from.lerp(to, 0.12) + hang
			var q := from.lerp(to, 0.88) + hang
			g.quad("cloth", p, q, to, from, flap, Vector2(0.5, 0.2))
			g.quad("cloth", q, p, from, to, flap.darkened(0.2), Vector2(0.5, 0.2))
		g.tube("metal", [Vector3(0, -0.05, 0), a * 0.55 + Vector3(0, -0.065, 0), a * 1.0 + Vector3(0, -0.215, 0), a * 1.35 + Vector3(0, -0.4, 0)], [0.006, 0.006, 0.006, 0.006], 3, STEEL)
	var dog := g.place(Vector3(0, 0.03, 0), Vector3(0, PI / 2, 0), 3.8)
	_hot_dog(g)
	g.xf = dog
	g.xf = old


## Bun, sausage and a squirt of mustard, without the tray.
static func _hot_dog(g: Geo) -> void:
	var was := g.crease
	g.crease = 1.0
	for s: float in [-1.0, 1.0]:
		g.tube("food", [Vector3(s * 0.018, 0.034, -0.142), Vector3(s * 0.027, 0.036, -0.128), Vector3(s * 0.034, 0.039, -0.09), Vector3(s * 0.036, 0.04, 0), Vector3(s * 0.034, 0.039, 0.09), Vector3(s * 0.027, 0.036, 0.128), Vector3(s * 0.018, 0.034, 0.142)],
			[Vector2(0.01, 0.01), Vector2(0.027, 0.021), Vector2(0.034, 0.026), Vector2(0.035, 0.027), Vector2(0.034, 0.026), Vector2(0.027, 0.021), Vector2(0.01, 0.01)], 7, Color(1.0, 0.7, 0.36), Vector3.UP, Vector2(1, 3))
	g.tube("food", [Vector3(0, 0.07, -0.18), Vector3(0, 0.063, -0.15), Vector3(0, 0.058, 0), Vector3(0, 0.063, 0.15), Vector3(0, 0.07, 0.18)], [0.007, 0.024, 0.026, 0.024, 0.007], 7, Color(0.78, 0.32, 0.17), Vector3.UP, Vector2(1, 3))
	var squirt: Array = []
	var radii: Array = []
	for k in 9:
		squirt.append(Vector3(0.013 if k % 2 else -0.013, 0.087, -0.128 + 0.032 * k))
		radii.append(0.0065)
	g.tube("food", squirt, radii, 5, Color(1.0, 0.82, 0.05))
	g.crease = was


## The cart body. The owner stands at +Z, customers at -Z, the counter is at y = 1.
static func cart(who: int, team: Color) -> ArrayMesh:
	var key := "cart/%d/%s" % [who, team]
	if _cache.has(key):
		return _cache[key]
	var g := Geo.new()
	g.asset = "cart_" + OWNERS[who]
	match who:
		Rules.FRANK: _street_cart(g, team)
		Rules.LEE: _noodle_stall(g, team)
		Rules.RAJ: _tandoor_cart(g, team)
		Rules.TITO: _taqueria(g, team)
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
				_sight_glass(g, sight_glass(i))
				_pot(g, at, [[-0.13, 0.15, 0.15], [0.09, 0.17, 0.17]], -0.075)
				for side: float in [-1.0, 1.0]:
					g.box("metal", Vector3(0.36, 0.02, 0.02), at + Vector3(0, 0.09, side * 0.175), STEEL)
					g.box("metal", Vector3(0.02, 0.02, 0.36), at + Vector3(side * 0.175, 0.09, 0), STEEL)
			for i in 3:
				g.loft("grain", [[0, 0.052, 0.052], [0.012, 0.05, 0.05], [0.03, 0.078, 0.078], [0.07, 0.108, 0.108], [0.075, 0.108, 0.108], [0.073, 0.1, 0.1], [0.03, 0.06, 0.06]], 10, Vector3(0.72, 0.99 + 0.03 * i, 0.34), Color(0.95, 0.96, 1.0))
		Rules.RAJ:
			g.cylinder("metal", 0.34, 0.07, Vector3(-0.2, 1.02, 0.1), Color(0.2, 0.19, 0.19), 12)
			g.box("metal", Vector3(1.36, 0.05, 0.6), Vector3(-0.2, 1.05, 0.1), Color(0.62, 0.6, 0.6), 1.0)
			g.box("coals", Vector3(1.2, 0.05, 0.5), Vector3(-0.2, 1.01, 0.12), Color.WHITE, 1.5)
			_tub(g)
		Rules.TITO:
			g.box("metal", Vector3(1.4, 0.1, 0.6), Vector3(-0.2, 1.015, 0.1), STEEL.darkened(0.25), 1.0)
			g.box("metal", Vector3(1.32, 0.02, 0.52), Vector3(-0.2, 1.066, 0.1), Color(0.2, 0.19, 0.19), 1.0)
			g.box("metal", Vector3(1.4, 0.05, 0.015), Vector3(-0.2, 1.09, -0.195), STEEL, 1.0)
			for i in 5:
				g.cylinder("rubber", 0.022, 0.02, Vector3(-0.72 + 0.26 * i, 1.015, 0.408), Color(0.8, 0.2, 0.15), 7, -1.0, Vector3(PI / 2, 0, 0))
			_tub(g)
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


## The level window on the outside of one of Lee's pots: its foot, width and height.
static func sight_glass(i: int) -> Array:
	return [slot_pos(i) + Vector3(0, -0.115, 0.166), 0.042, 0.175]


static func _sight_glass(g: Geo, s: Array) -> void:
	var tall: float = s[2]
	g.box("metal", Vector3(s[1] + 0.02, tall + 0.02, 0.012), s[0] + Vector3(0, tall / 2, -0.004), STEEL, 2.0)
	g.box("rubber", Vector3(s[1], tall, 0.012), s[0] + Vector3(0, tall / 2, 0), Color(0.5, 0.5, 0.55))
	g.box("grain", Vector3(s[1] + 0.024, 0.006, 0.016), s[0] + Vector3(0, tall * 0.2, 0.002), Color(1.0, 0.15, 0.1))


## Where a saboteur aims.
static func target(who: int) -> Vector3:
	return [Vector3(-0.2, 1.11, 0.1), slot_pos(1) + Vector3(0, 0.05, 0), Vector3(-0.2, 1.08, 0.1), Vector3(-0.2, 1.08, 0.1)][who]


## Where each of the 20 raw pieces lies in the tub, bottom layer first.
static func pile_at(who: int, i: int) -> Transform3D:
	var at := Vector3(0.76, 1.01, 0.33)
	var jitter := sin(i * 12.9) * 0.5
	if who == Rules.FRANK:
		var layer: int = i / 7
		return Transform3D(Basis.from_euler(Vector3(0, jitter * 0.12, 0)).scaled(Vector3.ONE * 0.7), at + Vector3(-0.21 + 0.07 * (i % 7) + 0.02 * (layer % 2), 0.034 + 0.062 * layer, jitter * 0.02))
	if who == Rules.TITO:  # three stacks
		return Transform3D(Basis.from_euler(Vector3(0, i * 1.3, 0.03 * sin(i * 2.0))).scaled(Vector3.ONE * 0.62), at + Vector3(-0.172 + 0.172 * (i % 3) + 0.006 * jitter, 0.008 + 0.0125 * (i / 3), 0.012 * sin(i * 5.0)))
	var spots: Array = [Vector2i(4, 3), Vector2i(3, 2), Vector2i(2, 1)]
	var left := i
	for layer in 3:
		var n: Vector2i = spots[layer]
		if left < n.x * n.y:
			return Transform3D(Basis.from_euler(Vector3(0, i, 0)), at + Vector3((left % n.x - (n.x - 1) / 2.0) * 0.122, 0.045 + 0.075 * layer, (left / n.x - (n.y - 1) / 2.0) * 0.103))
		left -= n.x * n.y
	return Transform3D(Basis.IDENTITY, at)


## The surface of what is left in one of Lee's pots: centre when empty, centre when full, and its size at each.
static func liquid(i: int) -> Array:
	return [slot_pos(i) + Vector3(0, -0.068, 0), slot_pos(i) + Vector3(0, 0.078, 0), Vector2(0.144, 0.144), Vector2(0.161, 0.161)]


static func slot_pos(i: int) -> Vector3:
	return Vector3(-0.62 + 0.42 * i, 1.12, 0.1)


static func top_pos(i: int) -> Vector3:
	return Vector3(0.62 + 0.24 * i, 0.99, 0.02)


static func tray_pos(i: int) -> Vector3:
	return Vector3(-0.6 + 0.38 * i, 1.15, -0.46)


## What the food on the heat is painted with, which changes colour as it cooks.
static func slot_picture(who: int) -> String:
	var name: String = ["sausage", "noodles", "dough", "tortilla"][who]
	return "model_" + name if Geo.made(name) else "food"


static func slot_mesh(who: int) -> ArrayMesh:
	return mesh(["sausage", "noodles", "dough", "tortilla"][who])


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
	return mesh(["tongs", "ladle", "peel", "knife"][who])


static func weapon(kind: int) -> ArrayMesh:
	return mesh(["", "pistol", "rocket", "mine"][kind])
