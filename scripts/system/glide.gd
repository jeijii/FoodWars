class_name Glide
extends RefCounted
## The rules move things 60 times a second, but the screen may be drawn more often than that. Drawn where they are,
## people stand still for a picture or two and then jump. This gives the place in between.

const JUMP := 1.5  # further than this in one step is not walking

var _from := Vector3.ZERO
var _to := Vector3.INF
var _from_yaw := 0.0
var _to_yaw := 0.0
var _tick := -1


func between(at: Vector3, yaw: float) -> Transform3D:
	var tick := Engine.get_physics_frames()
	if tick != _tick:
		_tick = tick
		_from = _to
		_from_yaw = _to_yaw
	_to = at
	_to_yaw = yaw
	if not _from.is_finite() or _from.distance_to(_to) > JUMP:
		_from = _to
		_from_yaw = _to_yaw
	var part := Engine.get_physics_interpolation_fraction()
	return Transform3D(Basis(Vector3.UP, lerp_angle(_from_yaw, _to_yaw, part)), _from.lerp(_to, part))
