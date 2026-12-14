class_name Autopilot
extends RefCounted
## Test-only driver: pure pursuit along the course's racing line. Aims at a
## point a short distance further along the line from the car's closest
## point, and eases off the throttle in sharp turns.

var max_off := 0.0  # furthest the car got from the racing line (m)
var _wp := 1


func reset() -> void:
	max_off = 0.0
	_wp = 1


func drive(car: VehicleBody3D, line: PackedVector2Array) -> void:
	var pos := Vector2(car.global_position.x, car.global_position.z)
	var best := INF
	for k in range(_wp, mini(_wp + 4, line.size())):
		var d := pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, line[k - 1], line[k]))
		if d < best:
			best = d
			_wp = k
	max_off = maxf(max_off, best)
	var speed: float = car.forward_speed()
	var target := _point_along(line, pos, 3.0 + speed * 0.3)
	var fwd := car.global_basis.z
	var to := Vector3(target.x - pos.x, 0, target.y - pos.y)
	var angle := Vector3(fwd.x, 0, fwd.z).signed_angle_to(to, Vector3.UP)
	car.input_override = true
	# Positive angle = target toward +X of heading = screen-left = negative input.
	car.override_steer = clampf(-angle * 3.0, -1.0, 1.0)
	# Holds back a little below top speed, more in sharp turns.
	car.override_throttle = speed < car.max_speed * (0.82 if absf(angle) < 0.15 else 0.5)


func _point_along(line: PackedVector2Array, pos: Vector2, dist: float) -> Vector2:
	var p := Geometry2D.get_closest_point_to_segment(pos, line[_wp - 1], line[_wp])
	var k := _wp
	while k < line.size():
		var leg := p.distance_to(line[k])
		if leg >= dist:
			return p + (line[k] - p) / leg * dist
		dist -= leg
		p = line[k]
		k += 1
	return line[line.size() - 1]
