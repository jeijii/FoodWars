class_name Player
extends CharacterBody3D
## One of four fixed player slots. Only the local slot reads input and has a camera.

const SPEED := 5.5
const JUMP := 4.5
const GRAVITY := 12.0
const LOOK := 0.0025

var is_local := false
var active := false
var camera: Camera3D
var body_mesh: Node3D
var collider: CollisionShape3D


func setup(slot: int) -> void:
	collider = CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	collider.shape = shape
	collider.position.y = 0.9
	add_child(collider)
	body_mesh = Box.person(self, Rules.COLORS[slot], Color(0.25, 0.27, 0.32), Color(0.85, 0.66, 0.5), Rules.COLORS[slot])
	camera = Camera3D.new()
	camera.position.y = 1.6
	camera.fov = 80.0
	add_child(camera)
	set_active(false)


func set_active(value: bool) -> void:
	active = value
	visible = value
	collider.disabled = not value


func make_local(value: bool) -> void:
	is_local = value
	body_mesh.visible = not value
	camera.current = value


func _unhandled_input(event: InputEvent) -> void:
	if not is_local or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		rotate_y(-event.relative.x * LOOK)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * LOOK, -1.4, 1.4)


func _physics_process(delta: float) -> void:
	if not is_local or not active:
		return
	var input := Vector2.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		input.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		input.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		if is_on_floor() and Input.is_physical_key_pressed(KEY_SPACE):
			velocity.y = JUMP
	var direction := basis * Vector3(input.x, 0, input.y).normalized()
	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	velocity.y -= GRAVITY * delta
	move_and_slide()
