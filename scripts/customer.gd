class_name Customer
extends Node3D
## A pooled AI customer, driven by the host.

var active := false
var stall := -1  # stall being visited, -1 when walking away
var patience := 0.0
var home := Vector3.ZERO

var _bar: MeshInstance3D


func setup() -> void:
	var shirts: Array[Color] = [Color(0.8, 0.75, 0.65), Color(0.45, 0.55, 0.7), Color(0.6, 0.45, 0.6), Color(0.55, 0.6, 0.4), Color(0.75, 0.5, 0.35)]
	var skins: Array[Color] = [Color(0.93, 0.74, 0.58), Color(0.78, 0.57, 0.4), Color(0.5, 0.35, 0.25)]
	Box.person(self, shirts.pick_random(), Color(0.3, 0.27, 0.25).lightened(randf() * 0.25), skins.pick_random())
	_bar = Box.mesh(self, Vector3(0.6, 0.08, 0.08), Vector3(0, 2.2, 0), Color.GREEN)
	visible = false


func arrive(from: Vector3, target_stall: int) -> void:
	active = true
	position = from
	home = from
	stall = target_stall
	patience = Rules.CUSTOMER_PATIENCE
	refresh(false)


func leave() -> void:
	stall = -1


func walk(target: Vector3, delta: float) -> bool:
	var step := target - position
	if Vector2(step.x, step.z).length() > 0.05:
		rotation.y = atan2(-step.x, -step.z)
	position = position.move_toward(target, Rules.CUSTOMER_SPEED * delta)
	return position.distance_to(target) < 0.1


func pack() -> Array:
	return [active, position, stall, patience, position.distance_to(home), rotation.y]


func unpack(data: Array) -> void:
	active = data[0]
	position = data[1]
	stall = data[2]
	patience = data[3]
	rotation.y = data[5]
	refresh(stall >= 0)


func refresh(waiting: bool) -> void:
	visible = active
	# A shrinking bar shows how long they will still wait.
	_bar.visible = waiting
	var left := clampf(patience / Rules.CUSTOMER_PATIENCE, 0.05, 1.0)
	_bar.scale.x = left
	(_bar.mesh.material as ShaderMaterial).set_shader_parameter("tint", Color.RED.lerp(Color.GREEN, left))
