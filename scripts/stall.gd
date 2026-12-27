class_name Stall
extends Node3D
## A hot dog cart. The host owns every value here; clients copy it from snapshots.

var in_use := false
var carried := false
var money := 0
var supply := 0
var grill: Array[float] = []  # seconds on the grill, -1 means the spot is empty
var tray: Array[String] = []  # quality of each cooked sausage waiting for a bun

var _collider: CollisionShape3D
var _sausages: Array[MeshInstance3D] = []
var _tag: Label3D
var _slot := 0


func setup(slot: int) -> void:
	_slot = slot
	var color := Rules.COLORS[slot]
	var wood := Color(0.62, 0.43, 0.24)
	var body := Box.solid(self, Vector3(2.0, 0.65, 1.0), Vector3(0, 0.62, 0), color, "metal", 1.0)
	_collider = body.get_child(0)
	(_collider.shape as BoxShape3D).size = Vector3(2.0, 1.0, 1.0)
	_collider.position.y = -0.12
	Box.mesh(self, Vector3(2.15, 0.08, 1.15), Vector3(0, 0.98, 0), wood, "wood", 1.0)
	Box.mesh(self, Vector3(1.6, 0.05, 0.75), Vector3(0, 1.03, 0), Color(0.3, 0.3, 0.32), "metal", 2.0)
	for x: float in [-0.7, 0.7]:
		for z: float in [-0.56, 0.56]:
			var wheel := Box.cylinder(self, 0.3, 0.12, Vector3(x, 0.3, z), Color(0.14, 0.13, 0.12))
			wheel.rotation.x = PI / 2
			Box.mesh(self, Vector3(0.12, 0.12, 0.16), Vector3(x, 0.3, z), Color(0.75, 0.75, 0.75))
	for x: float in [-1.02, 1.02]:
		Box.cylinder(self, 0.04, 1.45, Vector3(x, 1.7, 0), Color(0.55, 0.55, 0.58))
	var awning := Box.mesh(self, Vector3(2.4, 0.08, 1.4), Vector3(0, 2.45, 0), color.lightened(0.35), "stripes", 1.0)
	awning.rotation.x = -0.08
	Box.mesh(self, Vector3(2.4, 0.2, 0.05), Vector3(0, 2.3, -0.7), color)
	Box.cylinder(self, 0.07, 0.3, Vector3(0.88, 1.16, -0.2), Color(0.85, 0.12, 0.08))
	Box.cylinder(self, 0.07, 0.3, Vector3(0.88, 1.16, 0.05), Color(0.95, 0.75, 0.1))
	Box.mesh(self, Vector3(0.3, 0.14, 0.4), Vector3(-0.88, 1.09, 0.1), Color(0.9, 0.72, 0.45))
	var sign_text := Box.label(self, Vector3(0, 0.62, -0.52), "HOT DOGS", 56)
	sign_text.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sign_text.rotation.y = PI
	for i in Rules.GRILL_SLOTS:
		var sausage := Box.cylinder(self, 0.07, 0.55, Vector3(-0.45 + 0.45 * i, 1.12, 0), Color.PINK)
		sausage.rotation.x = PI / 2
		_sausages.append(sausage)
	_tag = Box.label(self, Vector3(0, 2.95, 0), "")
	reset()


func reset() -> void:
	in_use = false
	carried = false
	money = 0
	supply = 0
	tray.clear()
	grill.clear()
	for i in Rules.GRILL_SLOTS:
		grill.append(-1.0)
	refresh()


func cook(delta: float) -> void:
	for i in grill.size():
		if grill[i] >= 0.0:
			grill[i] = minf(grill[i] + delta, Rules.COOK_BURNT_AT)


## Empty spot: put a sausage on. Occupied spot: take it off (burnt ones are thrown away).
func use_grill(index: int) -> void:
	if index < 0 or index >= grill.size() or carried:
		return
	if grill[index] < 0.0:
		if supply > 0:
			supply -= 1
			grill[index] = 0.0
		return
	var result := Rules.quality(grill[index])
	if result != "burnt":
		tray.append(result)
	grill[index] = -1.0


## Puts the oldest cooked sausage in a bun and charges for it.
func sell() -> bool:
	if carried or tray.is_empty():
		return false
	money += Rules.PRICE_PERFECT if tray.pop_front() == "perfect" else Rules.PRICE_BAD
	return true


func pack() -> Array:
	return [in_use, carried, position, rotation.y, money, supply, grill.duplicate(), tray.duplicate()]


func unpack(data: Array) -> void:
	in_use = data[0]
	carried = data[1]
	position = data[2]
	rotation.y = data[3]
	money = data[4]
	supply = data[5]
	grill.assign(data[6])
	tray.assign(data[7])
	refresh()


func refresh() -> void:
	visible = in_use
	_collider.disabled = not in_use or carried
	for i in _sausages.size():
		var time: float = grill[i]
		_sausages[i].visible = time >= 0.0
		if time >= 0.0:
			var colors := {"under": Color.PINK, "perfect": Color(0.7, 0.3, 0.1), "over": Color(0.35, 0.15, 0.05), "burnt": Color.BLACK}
			(_sausages[i].mesh.material as ShaderMaterial).set_shader_parameter("tint", colors[Rules.quality(time)])
	_tag.text = "P%d  $%d" % [_slot + 1, money]
