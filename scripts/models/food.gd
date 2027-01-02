class_name Food
## Low-poly food, fresh, rotten or half eaten, for crates, bins and market stalls. All of it is drawn around the origin, in metres.

const BONE := Color(0.95, 0.9, 0.78)
const MEAT := Color(0.72, 0.16, 0.13)
const FAT := Color(1.0, 0.82, 0.74)


static func add(g: Geo, name: String, pos := Vector3.ZERO, rot := Vector3.ZERO, size := 1.0) -> void:
	var old := g.place(pos, rot, size)
	var was := g.crease
	g.crease = 1.0
	match name:
		"tomato":
			_round(g, 0.06, 0.05, Color(1.0, 0.26, 0.16), 8)
			_star(g, Vector3(0, 0.036, 0), 0.04, Color(0.35, 0.6, 0.22))
		"orange":
			_round(g, 0.058, 0.054, Color(1.0, 0.6, 0.18), 8)
			g.cylinder("food", 0.007, 0.006, Vector3(0, 0.043, 0), Color(0.4, 0.5, 0.2), 5)
		"apple":
			g.loft("food", [[-0.05, 0.022, 0.022], [-0.03, 0.046, 0.046], [0.012, 0.06, 0.06], [0.044, 0.044, 0.044], [0.036, 0.012, 0.012]], 8, Vector3.ZERO, Color(0.9, 0.2, 0.16))
			g.tube("wood", [Vector3(0, 0.034, 0), Vector3(0.008, 0.066, 0)], [0.004, 0.005], 4, Color(0.6, 0.45, 0.3))
			g.quad("food", Vector3(0.006, 0.055, 0), Vector3(0.024, 0.06, 0.012), Vector3(0.044, 0.074, 0), Vector3(0.024, 0.066, -0.012), Color(0.4, 0.7, 0.25))
			g.quad("food", Vector3(0.024, 0.066, -0.012), Vector3(0.044, 0.074, 0), Vector3(0.024, 0.06, 0.012), Vector3(0.006, 0.055, 0), Color(0.4, 0.7, 0.25))
		"corn":
			g.tube("food", [Vector3(0, 0, 0.09), Vector3(0, 0, 0.05), Vector3(0, 0, -0.06), Vector3(0, 0, -0.115), Vector3(0, 0, -0.135)], [0.022, 0.034, 0.031, 0.018, 0.004], 7, Color(1.0, 0.84, 0.26), Vector3.UP, Vector2(3, 5))
			for i in 3:
				var a := TAU * i / 3.0
				var out := Vector3(cos(a), sin(a), 0)
				g.tube("food", [Vector3(0, 0, 0.125), out * 0.034 + Vector3(0, 0, 0.07), out * 0.045 + Vector3(0, 0, 0.0), out * 0.066 + Vector3(0, 0, -0.06)], [Vector2(0.01, 0.01), Vector2(0.007, 0.034), Vector2(0.005, 0.028), Vector2(0.002, 0.004)], 4, Color(0.62, 0.8, 0.36).darkened(0.1 * i), out)
		"aubergine":
			g.tube("food", [Vector3(0, 0, 0.1), Vector3(0, -0.006, 0.075), Vector3(0, -0.01, 0.025), Vector3(0, 0.002, -0.045), Vector3(0, 0.018, -0.085)], [0.008, 0.04, 0.05, 0.032, 0.018], 7, Color(0.36, 0.17, 0.42))
			g.tube("food", [Vector3(0, 0.012, -0.066), Vector3(0, 0.022, -0.093), Vector3(0, 0.045, -0.125)], [0.033, 0.019, 0.008], 6, Color(0.42, 0.62, 0.28))
		"carrot":
			g.tube("food", [Vector3(0, 0, 0.12), Vector3(0, 0.002, 0.05), Vector3(0, 0, -0.05), Vector3(0, 0, -0.066)], [0.003, 0.017, 0.026, 0.014], 6, Color(1.0, 0.52, 0.16), Vector3.UP, Vector2(1, 4))
			for i in 4:
				g.tube("food", [Vector3(0, 0, -0.06), Vector3(0.018 * (i - 1.5), 0.012 * (i % 2), -0.1), Vector3(0.036 * (i - 1.5), 0.02 * (i % 2) - 0.01, -0.145)], [Vector2(0.004, 0.004), Vector2(0.004, 0.013), Vector2(0.002, 0.003)], 4, Color(0.42, 0.7, 0.26))
		"lettuce":
			_round(g, 0.066, 0.058, Color(0.72, 0.88, 0.46), 7)
			for i in 7:
				var turn := g.place(Vector3.ZERO, Vector3(0, TAU * i / 7.0, 0))
				var c := Color(0.5, 0.78, 0.3).darkened(0.09 * (i % 3))
				var up := 0.012 * (i % 3)
				_leaf(g, [Vector3(0, -0.055, 0.015), Vector3(0, -0.026, 0.07), Vector3(0, 0.026 + up, 0.09), Vector3(0, 0.06 + up, 0.082)], [0.02, 0.05, 0.056, 0.024], c)
				g.xf = turn
		"fish", "bones":
			var dead := name == "bones"
			var silver := Color(0.72, 0.8, 0.86)
			g.tube("food" if dead else "metal", [Vector3(0, 0, -0.155), Vector3(0, 0.002, -0.125), Vector3(0, 0.004, -0.085), Vector3(0, 0.003, -0.07)] if dead else [Vector3(0, 0, -0.155), Vector3(0, 0.002, -0.12), Vector3(0, 0.004, -0.04), Vector3(0, 0, 0.06), Vector3(0, 0, 0.125)],
				[Vector2(0.008, 0.007), Vector2(0.034, 0.019), Vector2(0.044, 0.023), Vector2(0.026, 0.012)] if dead else [Vector2(0.008, 0.007), Vector2(0.034, 0.019), Vector2(0.052, 0.027), Vector2(0.036, 0.018), Vector2(0.012, 0.006)], 8, Color(0.78, 0.76, 0.66) if dead else silver)
			for s: float in [-1.0, 1.0]:
				g.cylinder("grain", 0.0085, 0.004, Vector3(0.0195 * s, 0.013, -0.122), Color(1.05, 1.0, 0.85), 6, 0.006, Vector3(0, 0, -PI / 2 * s))
				g.cylinder("grain", 0.004, 0.0055, Vector3(0.0196 * s, 0.013, -0.122), Color(0.05, 0.05, 0.05), 5, 0.004, Vector3(0, 0, -PI / 2 * s))
			var side := g.place(Vector3(0, 0, 0.115), Vector3(0, -PI / 2, 0))
			g.slab("food", [0.0, -0.01, 0.055, -0.055, 0.042, 0.0, 0.055, 0.055, 0.0, 0.01], 0.006, Color(0.7, 0.68, 0.58) if dead else silver.darkened(0.25))
			g.xf = side
			if dead:
				g.tube("grain", [Vector3(0, 0.004, -0.08), Vector3(0, 0.008, 0.02), Vector3(0, 0, 0.12)], [0.006, 0.005, 0.004], 4, BONE)
				for i in 6:
					g.box("grain", Vector3(0.005, 0.082 - 0.009 * i, 0.006), Vector3(0, 0.006, -0.05 + 0.026 * i), BONE, 1.0, Vector3(0.35, 0, 0))
			else:
				var fin := g.place(Vector3(0, 0.045, -0.05), Vector3(0, -PI / 2, 0))
				g.slab("food", [0.0, 0.0, 0.08, -0.008, 0.06, 0.03, 0.01, 0.026], 0.005, silver.darkened(0.3))
				g.xf = fin
		"banana":
			g.tube("food", [Vector3(0, 0.05, -0.095), Vector3(0, 0.032, -0.075), Vector3(0, 0.006, -0.045), Vector3(0, -0.006, 0.0), Vector3(0, 0.006, 0.045), Vector3(0, 0.03, 0.078), Vector3(0, 0.038, 0.086)], [0.006, 0.008, 0.017, 0.02, 0.017, 0.007, 0.004], 5, Color(1.0, 0.84, 0.22))
			g.tube("food", [Vector3(0, 0.054, -0.1), Vector3(0, 0.044, -0.088)], [0.007, 0.0075], 5, Color(0.42, 0.34, 0.16))
		"bananas":
			for i in 4:
				add(g, "banana", Vector3(0.028 * (i - 1.5), 0.0, 0.004 * (i % 2)), Vector3(0, 0.16 * (i - 1.5), 0.12 * (1.5 - i)), 1.15)
		"melon":
			g.tube("food", [Vector3(0, 0, -0.115), Vector3(0, 0, -0.095), Vector3(0, 0, -0.04), Vector3(0, 0, 0.04), Vector3(0, 0, 0.095), Vector3(0, 0, 0.115)], [0.015, 0.055, 0.084, 0.084, 0.055, 0.015], 8, Color(0.32, 0.55, 0.26))
			for i in 4:
				var a := TAU * i / 4.0
				var way := Vector3(cos(a), sin(a), 0)
				g.tube("food", [way * 0.05 + Vector3(0, 0, -0.098), way * 0.081 + Vector3(0, 0, -0.04), way * 0.081 + Vector3(0, 0, 0.04), way * 0.05 + Vector3(0, 0, 0.098)], [Vector2(0.004, 0.006), Vector2(0.005, 0.014), Vector2(0.005, 0.014), Vector2(0.004, 0.006)], 4, Color(0.62, 0.8, 0.4), way)
		"peel":  # what is left of a banana
			for i in 4:
				var turn := g.place(Vector3.ZERO, Vector3(0, TAU * i / 4.0 + 0.3 * sin(i * 5.0), 0))
				_leaf(g, [Vector3(0, 0.05, 0.004), Vector3(0, 0.046, 0.03), Vector3(0, 0.018, 0.062), Vector3(0, 0.006, 0.1), Vector3(0, 0.014 * (i % 2), 0.128)], [0.012, 0.017, 0.02, 0.016, 0.004], Color(0.95, 0.76, 0.2), Color(1.0, 0.94, 0.72))
				g.xf = turn
			g.tube("food", [Vector3(0, 0.044, 0), Vector3(0.004, 0.07, 0), Vector3(0.016, 0.09, 0)], [0.013, 0.009, 0.007], 5, Color(0.6, 0.44, 0.16))
		"pizza":  # one slice, somebody had a bite
			var lie := g.place(Vector3.ZERO, Vector3(-PI / 2, 0, 0))
			g.slab("food", [-0.075, 0.08, -0.022, -0.055, -0.006, -0.05, 0.004, -0.062, 0.018, -0.052, 0.075, 0.08], 0.013, Color(1.0, 0.72, 0.32), 1.0, Color(0.85, 0.6, 0.36))
			for spot: Vector2 in [Vector2(-0.03, 0.045), Vector2(0.03, 0.03), Vector2(-0.004, -0.012)]:
				g.cylinder("food", 0.017, 0.006, Vector3(spot.x, spot.y, 0.0085), Color(0.75, 0.18, 0.12), 7, 0.015, Vector3(PI / 2, 0, 0))
			g.xf = lie
			g.tube("food", [Vector3(-0.088, 0.003, -0.08), Vector3(-0.07, 0.005, -0.087), Vector3(0, 0.007, -0.094), Vector3(0.07, 0.005, -0.087), Vector3(0.088, 0.003, -0.08)], [0.006, 0.015, 0.017, 0.015, 0.006], 6, Color(0.82, 0.52, 0.27))
		"tin":  # opened, lid still hanging on
			g.loft("metal", [[-0.055, 0.037, 0.037], [-0.05, 0.039, 0.039], [0.05, 0.039, 0.039], [0.055, 0.037, 0.037]], 9, Vector3.ZERO, Color(0.82, 0.82, 0.84), Vector2(2, 1), Vector3.ZERO, false)
			g.loft("cloth", [[-0.036, 0.0396, 0.0396], [0.036, 0.0396, 0.0396]], 9, Vector3.ZERO, Color(0.86, 0.3, 0.2), Vector2(2, 1), Vector3.ZERO, false)
			g.inward = true
			g.loft("metal", [[-0.045, 0.034, 0.034], [0.055, 0.036, 0.036]], 9, Vector3.ZERO, Color(0.5, 0.42, 0.36), Vector2(2, 1))
			g.inward = false
			g.cylinder("metal", 0.036, 0.003, Vector3(0, 0.086, -0.057), Color(0.88, 0.88, 0.9), 9, -1.0, Vector3(1.05, 0, 0))
		"core":
			g.loft("food", [[-0.045, 0.016, 0.016], [-0.036, 0.032, 0.032], [-0.022, 0.019, 0.019]], 7, Vector3.ZERO, Color(0.8, 0.22, 0.15))
			g.loft("food", [[-0.024, 0.021, 0.021], [0.0, 0.012, 0.014], [0.022, 0.021, 0.021]], 7, Vector3.ZERO, Color(0.95, 0.85, 0.6), Vector2.ONE, Vector3.ZERO, false)
			g.loft("food", [[0.02, 0.019, 0.019], [0.034, 0.032, 0.032], [0.042, 0.012, 0.012]], 7, Vector3.ZERO, Color(0.8, 0.22, 0.15))
			g.tube("wood", [Vector3(0, 0.036, 0), Vector3(0.008, 0.066, 0)], [0.003, 0.004], 4, Color(0.6, 0.45, 0.3))
		"drumstick":
			g.tube("food", [Vector3(0, 0, 0.085), Vector3(0, 0, 0.07), Vector3(0, 0.004, 0.032), Vector3(0, 0, -0.012), Vector3(0, 0, -0.035)], [0.01, 0.034, 0.042, 0.026, 0.012], 7, Color(0.78, 0.45, 0.2))
			_bone(g, Vector3(0, 0, -0.03), Vector3(0, 0, -0.105), 0.0085, 1)
			_chunk(g, Vector3(0.026, 0.024, 0.036), 0.028, 3, Color(0.95, 0.74, 0.58))
		"bottle":
			g.loft("grain", [[-0.11, 0.026, 0.026], [-0.104, 0.031, 0.031], [0.02, 0.031, 0.031], [0.055, 0.013, 0.013], [0.105, 0.0115, 0.0115], [0.11, 0.014, 0.014], [0.12, 0.013, 0.013]], 8, Vector3.ZERO, Color(0.3, 0.52, 0.24))
			g.loft("cloth", [[-0.07, 0.0318, 0.0318], [0.0, 0.0318, 0.0318]], 8, Vector3.ZERO, Color(0.95, 0.86, 0.6), Vector2(2, 1), Vector3.ZERO, false)
		"egg":  # half a shell, with what ran out of it
			g.loft("food", [[-0.02, 0.05, 0.036], [-0.016, 0.055, 0.04], [-0.012, 0.03, 0.022]], 8, Vector3(0.022, 0, 0.012), Color(1.0, 0.98, 0.9))
			g.loft("food", [[-0.016, 0.018, 0.018], [-0.002, 0.014, 0.014], [0.002, 0.004, 0.004]], 7, Vector3(0.03, 0, 0.014), Color(1.0, 0.72, 0.12))
			g.boxy = 0.3
			g.loft("grain", [[-0.02, 0.01, 0.01], [-0.012, 0.024, 0.024], [0.01, 0.03, 0.03]], 7, Vector3(-0.038, 0, -0.01), Color(0.95, 0.82, 0.68), Vector2.ONE, Vector3(0, 0, 0.5), false)
			g.inward = true
			g.loft("grain", [[-0.012, 0.018, 0.018], [0.01, 0.0295, 0.0295]], 7, Vector3(-0.038, 0, -0.01), Color(1.0, 0.98, 0.92), Vector2.ONE, Vector3(0, 0, 0.5))
			g.inward = false
			g.boxy = 0.0
		"bread":  # gone green in one corner
			g.slab("food", [-0.05, -0.05, 0.05, -0.05, 0.052, 0.012, 0.06, 0.03, 0.045, 0.052, 0.0, 0.058, -0.045, 0.052, -0.06, 0.03, -0.052, 0.012], 0.024, Color(0.98, 0.86, 0.64), 1.0, Color(0.66, 0.4, 0.2))
			for s: float in [-1.0, 1.0]:
				g.cylinder("food", 0.026, 0.003, Vector3(0.024, 0.02, 0.0125 * s), Color(0.42, 0.6, 0.42), 6, 0.02, Vector3(PI / 2 * s, 0, 0))
				g.cylinder("food", 0.013, 0.003, Vector3(-0.022, -0.026, 0.0125 * s), Color(0.5, 0.65, 0.5), 5, 0.009, Vector3(PI / 2 * s, 0, 0))
		"burger":
			g.loft("food", [[-0.036, 0.04, 0.04], [-0.03, 0.05, 0.05], [-0.012, 0.05, 0.05]], 9, Vector3.ZERO, Color(0.92, 0.62, 0.32))
			g.loft("food", [[-0.012, 0.05, 0.05], [-0.008, 0.055, 0.055], [0.006, 0.054, 0.054]], 9, Vector3.ZERO, Color(0.42, 0.24, 0.14))
			for i in 5:
				var turn := g.place(Vector3(0, 0.009, 0), Vector3(0, TAU * i / 5.0, 0))
				_leaf(g, [Vector3(0, 0, 0.01), Vector3(0, 0.004, 0.05), Vector3(0, -0.01, 0.066)], [0.024, 0.034, 0.02], Color(0.52, 0.78, 0.3))
				g.xf = turn
			g.box("food", Vector3(0.085, 0.004, 0.085), Vector3(0, 0.009, 0), Color(1.0, 0.76, 0.2), 3.0, Vector3(0, 0.4, 0))
			g.loft("food", [[0.013, 0.052, 0.052], [0.022, 0.054, 0.054], [0.042, 0.04, 0.04], [0.052, 0.012, 0.012]], 9, Vector3(0.006, 0, 0), Color(0.92, 0.6, 0.3), Vector2.ONE, Vector3(0, 0, -0.1))
		"carton":  # milk, squashed
			g.box("cloth", Vector3(0.07, 0.11, 0.07), Vector3(0, -0.02, 0), Color(1.0, 1.0, 1.05), 0.0, Vector3(0, 0, 0), Vector2(0.92, 1.0))
			g.box("cloth", Vector3(0.072, 0.035, 0.072), Vector3(0, -0.03, 0), Color(0.3, 0.5, 0.9), 0.0, Vector3.ZERO, Vector2(0.98, 1.0))
			g.box("cloth", Vector3(0.065, 0.034, 0.07), Vector3(0, 0.052, 0), Color(0.95, 0.95, 1.0), 0.0, Vector3(0, 0, 0.06), Vector2(0.94, 0.12))
			g.box("cloth", Vector3(0.062, 0.018, 0.005), Vector3(-0.001, 0.076, 0), Color(0.3, 0.5, 0.9), 0.0, Vector3(0, 0, 0.06))
		"rat":  # alive once
			var fur := Color(0.5, 0.45, 0.42)
			g.tube("food", [Vector3(0, 0.0, -0.125), Vector3(0, 0.002, -0.105), Vector3(0, 0.01, -0.07), Vector3(0, 0.004, -0.045), Vector3(0, 0.01, 0.01), Vector3(0, 0.006, 0.05), Vector3(0, 0, 0.07)], [0.006, 0.013, 0.024, 0.022, 0.037, 0.03, 0.01], 7, fur)
			g.tube("food", [Vector3(0, 0, 0.06), Vector3(0.012, -0.01, 0.1), Vector3(-0.012, -0.014, 0.15), Vector3(0.016, -0.014, 0.2)], [0.008, 0.006, 0.005, 0.002], 4, Color(0.92, 0.62, 0.58))
			g.cylinder("food", 0.006, 0.006, Vector3(0, 0.0, -0.127), Color(0.9, 0.5, 0.5), 5, 0.004, Vector3(-PI / 2, 0, 0))
			for s: float in [-1.0, 1.0]:
				g.cylinder("food", 0.014, 0.005, Vector3(0.018 * s, 0.032, -0.062), Color(0.9, 0.62, 0.58), 6, -1.0, Vector3(PI / 2, 0.4 * s, 0))
				g.box("grain", Vector3(0.005, 0.005, 0.006), Vector3(0.0135 * s, 0.014, -0.096), Color(0.05, 0.05, 0.05))
				for z: float in [-0.035, 0.03]:
					g.tube("food", [Vector3(0.022 * s, -0.004, z), Vector3(0.036 * s, -0.026, z - 0.01), Vector3(0.038 * s, -0.03, z - 0.026)], [0.01, 0.005, 0.003], 4, Color(0.85, 0.58, 0.54))
		"steak":
			var lie := g.place(Vector3.ZERO, Vector3(-PI / 2, 0, 0))
			g.slab("food", [-0.09, -0.03, -0.05, -0.062, 0.02, -0.058, 0.08, -0.03, 0.098, 0.02, 0.06, 0.06, -0.01, 0.052, -0.07, 0.04], 0.03, FAT, 0.95)
			g.slab("food", [-0.075, -0.024, -0.044, -0.05, 0.02, -0.045, 0.066, -0.022, 0.08, 0.018, 0.05, 0.046, -0.01, 0.038, -0.058, 0.028], 0.036, MEAT, 0.95)
			g.cylinder("grain", 0.018, 0.042, Vector3(-0.036, -0.008, 0), BONE, 7, -1.0, Vector3(PI / 2, 0, 0))
			g.cylinder("food", 0.009, 0.044, Vector3(-0.036, -0.008, 0), Color(0.6, 0.12, 0.1), 5, -1.0, Vector3(PI / 2, 0, 0))
			g.xf = lie
		"ribs":
			for i in 5:
				var z := -0.075 + 0.037 * i
				g.tube("grain", [Vector3(-0.1, -0.012, z), Vector3(-0.05, 0.02, z), Vector3(0.03, 0.03, z), Vector3(0.1, 0.006, z), Vector3(0.125, -0.012, z)], [0.009, 0.0085, 0.0085, 0.009, 0.011], 5, BONE)
			g.tube("food", [Vector3(-0.07, -0.004, 0), Vector3(-0.03, 0.022, 0), Vector3(0.03, 0.026, 0), Vector3(0.085, 0.002, 0)], [Vector2(0.006, 0.07), Vector2(0.015, 0.088), Vector2(0.015, 0.088), Vector2(0.006, 0.07)], 8, MEAT)
		"links":  # a string of sausages
			for i in 3:
				var bend := g.place(Vector3(0.05 * (i - 1), 0.018 * sin(i * 2.0), 0.01 * (i % 2)), Vector3(0.1 * i, 0.3 * (i - 1), 0))
				_link(g, 0.085, 0.024, Color(0.78, 0.3, 0.24))
				g.xf = bend
		"ham":
			g.tube("food", [Vector3(0, 0, 0.11), Vector3(0, 0, 0.1), Vector3(0, 0.004, 0.04), Vector3(0, 0, -0.03), Vector3(0, 0, -0.08)], [0.062, 0.074, 0.08, 0.052, 0.026], 8, Color(0.85, 0.45, 0.36))
			g.cylinder("food", 0.06, 0.01, Vector3(0, 0, 0.108), Color(0.8, 0.22, 0.2), 8, 0.054, Vector3(PI / 2, 0, 0))
			_bone(g, Vector3(0, 0, 0.09), Vector3(0, 0, -0.14), 0.014, 1)
		_:
			push_error("No food called " + name)
	g.crease = was
	g.xf = old


static func _round(g: Geo, wide: float, tall: float, color: Color, segs: int) -> void:
	g.loft("food", [[-tall, wide * 0.3, wide * 0.3], [-tall * 0.72, wide * 0.72, wide * 0.72], [-tall * 0.05, wide, wide], [tall * 0.62, wide * 0.78, wide * 0.78], [tall * 0.82, wide * 0.3, wide * 0.3], [tall * 0.7, 0.002, 0.002]], segs, Vector3.ZERO, color)


## Pointed green leaves round a stalk.
static func _star(g: Geo, at: Vector3, size: float, color: Color) -> void:
	for i in 5:
		var old := g.place(at, Vector3(0, TAU * i / 5.0, 0))
		g.tri("food", Vector3(-size * 0.18, 0.003, 0), Vector3(size * 0.18, 0.003, 0), Vector3(0, 0.006, -size), color.darkened(0.08 * (i % 2)))
		g.xf = old
	g.tube("food", [at, at + Vector3(0.003, size * 0.5, 0)], [0.005, 0.006], 4, color.darkened(0.2))


## A strip that bends along a path in the YZ plane, seen from both sides.
static func _leaf(g: Geo, path: Array, widths: Array, color: Color, inside := Color(-1, 0, 0)) -> void:
	if inside.r < 0.0:
		inside = color.lightened(0.15)
	for i in path.size() - 1:
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		var wa := Vector3(widths[i], 0, 0)
		var wb := Vector3(widths[i + 1], 0, 0)
		var lift := Vector3(0, 0.0016, 0)
		g.quad("food", a + wa, a - wa, b - wb, b + wb, color, Vector2(0.3, 0.3))
		g.quad("food", a - wa + lift, a + wa + lift, b + wb + lift, b - wb + lift, inside, Vector2(0.3, 0.3))


## A lump of something, a little different for every seed.
static func _chunk(g: Geo, at: Vector3, size: float, seed_: int, color: Color, tex := "food") -> void:
	var rings: Array = []
	for i in 5:
		var a := -PI / 2 + PI * i / 4.0
		var r := size * maxf(cos(a), 0.12) * (0.82 + 0.3 * absf(sin(seed_ * 3.1 + i * 2.3)))
		rings.append([sin(a) * size * (0.7 + 0.12 * sin(seed_ * 1.7)), r, r * (0.75 + 0.3 * absf(cos(seed_ * 2.1 + i))), size * 0.22 * sin(seed_ + i * 1.9)])
	g.loft(tex, rings, 6, at, color, Vector2.ONE, Vector3(seed_ * 1.3, seed_ * 2.1, 0))


static func _bone(g: Geo, from: Vector3, to: Vector3, r: float, knobs := 2) -> void:
	var way := (to - from).normalized()
	g.tube("grain", [from, from.lerp(to, 0.2), from.lerp(to, 0.8), to], [r * 1.35 if knobs > 1 else r, r, r, r * 1.35], 6, BONE)
	var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized() * r * 0.95
	for end: Vector3 in ([from, to] if knobs > 1 else [to]):
		var out := way if end == to else -way
		for s: float in [-1.0, 1.0]:
			g.tube("grain", [end + side * s - out * r * 1.1, end + side * s, end + side * s + out * r * 1.3], [r * 0.7, r * 1.35, r * 0.6], 5, BONE)


## A sausage along Z with tied ends, bent a little.
static func _link(g: Geo, half: float, r: float, color: Color) -> void:
	g.tube("food", [Vector3(0, half * 0.2, -half * 1.12), Vector3(0, half * 0.14, -half), Vector3(0, half * 0.08, -half * 0.82), Vector3.ZERO, Vector3(0, half * 0.08, half * 0.82), Vector3(0, half * 0.14, half), Vector3(0, half * 0.2, half * 1.12)],
		[r * 0.34, r * 0.3, r * 0.88, r, r * 0.88, r * 0.3, r * 0.34], 7, color, Vector3.UP, Vector2(1, 3))


## Noodles, heaped in a bowl.
static func nest(g: Geo, wide: float, thick: float, count: int, color: Color) -> void:
	for i in count:
		var path: Array = []
		var radii: Array = []
		for k in 9:
			var a := TAU * k / 8.0 + i * 1.7
			var r := wide * (0.34 + 0.5 * absf(sin(i * 2.7))) * (1.0 + 0.16 * sin(k * 2.4 + i))
			path.append(Vector3(cos(a) * r + wide * 0.2 * sin(i * 4.1), thick * (1.0 + 1.5 * (i % 3)) + thick * 0.9 * sin(k * PI / 2.0 + i), sin(a) * r + wide * 0.2 * cos(i * 3.3)))
			radii.append(thick)
		g.tube("food", path, radii, 4, color.darkened(0.07 * (i % 3)), Vector3.UP, Vector2(1, 4))
