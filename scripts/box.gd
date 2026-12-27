class_name Box
## Low-poly building blocks.


static func mesh(parent: Node3D, size: Vector3, pos: Vector3, color: Color, kind := "grain", scale := 0.5) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _instance(parent, shape, pos, color, kind, scale)


static func cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color, kind := "grain") -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 8
	shape.rings = 1
	return _instance(parent, shape, pos, color, kind, 1.0)


static func solid(parent: Node3D, size: Vector3, pos: Vector3, color: Color, kind := "grain", scale := 0.5) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	mesh(body, size, Vector3.ZERO, color, kind, scale)
	parent.add_child(body)
	return body


static func label(parent: Node3D, pos: Vector3, text: String, size := 48) -> Label3D:
	var tag := Label3D.new()
	tag.position = pos
	tag.text = text
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	tag.font_size = size
	tag.pixel_size = 0.008
	tag.outline_size = 12
	parent.add_child(tag)
	return tag


## A blocky person, facing -Z, feet at the origin.
static func person(parent: Node3D, shirt: Color, trousers: Color, skin: Color, hat := Color.TRANSPARENT) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	for side: float in [-1.0, 1.0]:
		mesh(root, Vector3(0.22, 0.8, 0.26), Vector3(0.14 * side, 0.45, 0), trousers)
		mesh(root, Vector3(0.24, 0.12, 0.36), Vector3(0.14 * side, 0.06, -0.04), Color(0.15, 0.12, 0.1))
		mesh(root, Vector3(0.16, 0.68, 0.2), Vector3(0.42 * side, 1.16, 0), shirt.darkened(0.15))
		mesh(root, Vector3(0.14, 0.14, 0.16), Vector3(0.42 * side, 0.76, 0), skin)
		mesh(root, Vector3(0.06, 0.05, 0.02), Vector3(0.09 * side, 1.73, -0.18), Color(0.08, 0.06, 0.05))
	mesh(root, Vector3(0.66, 0.68, 0.34), Vector3(0, 1.18, 0), shirt)
	mesh(root, Vector3(0.36, 0.36, 0.34), Vector3(0, 1.7, 0), skin)
	if hat.a > 0.0:
		mesh(root, Vector3(0.4, 0.12, 0.38), Vector3(0, 1.92, 0), hat)
		mesh(root, Vector3(0.36, 0.04, 0.2), Vector3(0, 1.87, -0.27), hat)
	else:
		mesh(root, Vector3(0.39, 0.12, 0.37), Vector3(0, 1.91, 0.01), Color(0.2, 0.13, 0.08))
	return root


static func _instance(parent: Node3D, shape: PrimitiveMesh, pos: Vector3, color: Color, kind: String, scale: float) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	shape.material = Art.material(color, kind, scale)
	instance.mesh = shape
	instance.position = pos
	parent.add_child(instance)
	return instance
