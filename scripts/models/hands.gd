class_name Hands
## Low-poly hands with real fingers. A right hand is modelled around whatever it holds, which stands upright at the
## origin: the forearm comes in along +Z, the palm faces left (-X) and the thumb is on top. Flip x for a left hand.

enum { FIST, TOOL, CAN, PISTOL, OPEN }  # CAN is for bottles. TOOL is a fist with the wrist bent down, so that what it holds points forwards

const SAUCE := 4
const BOMB := 5
const REMOTE := 6
const BEND := 0.5
const LENGTHS: Array[float] = [0.044, 0.029, 0.021]
const ROWS: Array[float] = [0.031, 0.0105, -0.01, -0.029]  # index finger to little finger
const SIZES: Array[float] = [0.94, 1.0, 0.95, 0.78]
## Per pose: where the knuckles are, and which way the three bones of a finger point (0 = forwards, 90 = left).
const CURLS := {FIST: [Vector2(0.027, 0.002), 60.0, 150.0, 228.0], CAN: [Vector2(0.048, -0.006), 38.0, 88.0, 128.0], OPEN: [Vector2(0.018, -0.02), 2.0, 9.0, 16.0]}
const THUMBS := {
	FIST: [Vector3(0.007, 0.046, 0.022), Vector3(-0.012, 0.049, -0.012), Vector3(-0.022, 0.04, -0.034)],
	CAN: [Vector3(0.012, 0.052, 0.036), Vector3(-0.022, 0.05, 0.044), Vector3(-0.045, 0.042, 0.022)],
	PISTOL: [Vector3(0.004, 0.047, 0.026), Vector3(-0.016, 0.052, -0.004), Vector3(-0.021, 0.05, -0.034)],
	OPEN: [Vector3(0.01, 0.056, 0.012), Vector3(0.004, 0.077, -0.012), Vector3(0.0, 0.089, -0.03)],
}


## Adds a hand, and the forearm behind it up to `reach` from the wrist. Returns where the thing it holds goes.
static func add(g: Geo, skin: Color, pose: int, fat := 1.0, reach := 0.06, nails := true) -> Transform3D:
	var shape: int = FIST if pose in [TOOL, PISTOL] else pose
	var curl: Array = CURLS[shape]
	var k: Vector2 = curl[0]
	var wrist := Vector3(k.x - 0.004, 0, k.y + 0.088)
	var hand := Transform3D.IDENTITY
	if pose == TOOL:
		hand = Transform3D(Basis.IDENTITY, wrist) * Transform3D(Basis(Vector3.RIGHT, -BEND), -wrist)
	# Back of the hand, wrist and forearm are one piece of skin.
	var path: Array = [hand * Vector3(k.x - 0.001, 0, k.y - 0.012), hand * Vector3(k.x, 0, k.y - 0.004), hand * Vector3(k.x + 0.002, 0, k.y + 0.028), hand * Vector3(k.x, -0.001, k.y + 0.062), wrist]
	var radii: Array = [Vector2(0.03, 0.006), Vector2(0.039, 0.0135), Vector2(0.043, 0.0165), Vector2(0.036, 0.019), Vector2(0.027, 0.021) * lerpf(1.0, fat, 0.5)]
	for step: Array in [[0.06, 0.03, 0.024], [0.2, 0.042, 0.038], [0.36, 0.05, 0.046], [0.9, 0.056, 0.054]]:
		if step[0] <= reach + 0.001:
			path.append(wrist + Vector3(0, 0, step[0]))
			radii.append(Vector2(step[1], step[2]) * fat)
	path.reverse()
	radii.reverse()
	g.tube("skin", path, radii, 8, skin, Vector3.UP, Vector2(1, 0.4 + reach * 2.0))
	var old := g.xf
	g.xf = old * hand
	for i in 4:
		var size := SIZES[i]
		var turns: Array = [8.0, 48.0, 96.0] if pose == PISTOL and i == 0 else curl.slice(1)
		# The knuckles slope back towards the little finger, and an open hand spreads.
		var at := Vector3(k.x, ROWS[i], k.y - 0.36 * ROWS[i] + 0.004)
		var points: Array = [at + Vector3(0.001, 0, 0.012), at]
		for b in 3:
			var a := deg_to_rad(turns[b])
			at += Vector3(-sin(a), (0.09 * (1.5 - i) / 1.5) if pose == OPEN else 0.0, -cos(a)) * LENGTHS[b] * size
			points.append(at)
		var way: Vector3 = (points[4] - points[3]).normalized()
		points.append(at + way * 0.006)
		g.tube("skin", points, [0.008, 0.0118 * size, 0.0108 * size, 0.0099 * size, 0.0082 * size, 0.003], 6, skin.darkened(0.05 * (i % 2)), Vector3.UP, Vector2(0.4, 0.5))
		if nails:
			var out := way.cross(Vector3.DOWN).normalized()
			_nail(g, points[4] + out * 0.0066 * size, way, out, 0.0105 * size, skin)
	var thumb: Array = THUMBS.get(pose, THUMBS[shape])
	var tip: Vector3 = (thumb[2] - thumb[1]).normalized()
	g.tube("skin", [Vector3(k.x - 0.002, 0.012, k.y + 0.076), Vector3(k.x - 0.006, 0.026, k.y + 0.052), thumb[0], thumb[1], thumb[2], thumb[2] + tip * 0.007], [0.012, 0.019, 0.0145, 0.0125, 0.0102, 0.004], 6, skin.lightened(0.02), Vector3.UP, Vector2(0.4, 0.6))
	if nails:
		_nail(g, thumb[2] + Vector3(0, 0.0092, 0), tip, Vector3.UP, 0.013, skin)
	g.xf = old
	return hand


static func _nail(g: Geo, at: Vector3, way: Vector3, out: Vector3, size: float, skin: Color) -> void:
	var side := way.cross(out).normalized() * size * 0.5
	var from := at - way * size * 0.6
	var to := at + way * size * 0.65
	g.quad("skin", from - side, from + side, to + side * 0.8, to - side * 0.8, skin.lerp(Color(1.0, 0.86, 0.8), 0.6), Vector2(0.1, 0.1), [out, out, out, out])
	g.quad("skin", from + side, from - side, to - side * 0.8, to + side * 0.8, skin.lerp(Color(1.0, 0.86, 0.8), 0.6), Vector2(0.1, 0.1), [out, out, out, out])


## Which grip a thing needs, and how it lies in it. Weapon 0 is the tool of the trade, SAUCE the bottle Tito shakes, then the bomb and what sets it off.
static func grip(weapon: int) -> int:
	return [TOOL, PISTOL, PISTOL, OPEN, CAN, CAN, CAN][weapon]


static func hold(weapon: int) -> Transform3D:
	match weapon:
		0:
			return Transform3D(Basis(Vector3.RIGHT, 1.22), Vector3.ZERO)
		BOMB:
			return Transform3D(Basis(Vector3.UP, PI) * Basis.from_scale(Vector3.ONE * 0.62), Vector3(-0.02, 0.02, -0.02))
		REMOTE:
			return Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, 0.03, -0.01))
		SAUCE:
			return Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3.ZERO)
		3:
			return Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(-0.0, 0, -0.06))
	return Transform3D.IDENTITY


## The same, hanging from a Person's hand, whose forearm points down.
static func hung() -> Basis:
	return Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
