extends SceneTree
## Headless check for the course and run logic:
##   godot --headless --fixed-fps 60 --script res://tests/drive_test.gd
## 0) Holds throttle 1 s, then lifts 1 s: deceleration should be ~half acceleration.
## 1) Drives straight into the first slalom: expect a penalty, cones knocked
##    away, and the car still moving. Restart puts cones back.
## 2) Autopilot follows the course's racing line: expect a finish with 0 hits.

var _race: Node
var _car: VehicleBody3D
var _course: Node3D
var _t := 0.0
var _phase := 0
var _phase_start := 0.0
var _result := ""
var _hit_time := -1.0
var _go_time := -1.0
var _v1 := 0.0
var _checked_coast := false
var _cones: Array[RigidBody3D] = []
var _cone_starts: Array[Vector3] = []
var _wp := 1
var _max_off := 0.0


func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	_race = main.get_node("Race")
	_car = main.get_node("Car")
	_course = main.get_node("Course")
	_race.penalty_added.connect(func(_hits):
		if _phase == 1:
			var p := _car.global_position
			print("AUTOPILOT HIT at (%.1f, %.1f), speed %.1f m/s, waypoint %d" % [p.x, p.z, _car.forward_speed(), _wp]))
	_race.finished.connect(func(time, hits, total):
		_result = "FINISHED time=%.2f hits=%d total=%.2f" % [time, hits, total])


func _process(delta: float) -> bool:
	_t += delta
	if _cones.is_empty():
		for b in _course.get_children():
			if b is RigidBody3D:
				_cones.append(b)
				_cone_starts.append(b.global_position)
		print("COURSE: %d cones, racing line %d points" % [_cones.size(), _course.racing_line.size()])
		_check_layout()
	match _phase:
		0:
			if _t > 0.5 and _race.state == _race.State.READY:
				_race.start()
			if _race.state == _race.State.RUNNING and _go_time < 0:
				_go_time = _t
			var since_go := _t - _go_time if _go_time >= 0 else -1.0
			var hold := not (since_go >= 1.0 and since_go < 2.0)
			_car._touch_index = 0 if hold else -1
			_car.steer_input = 0.0
			if since_go >= 1.0 and _v1 == 0.0:
				_v1 = _car.forward_speed()
			if since_go >= 2.0 and not _checked_coast:
				_checked_coast = true
				var v2: float = _car.forward_speed()
				print("THROTTLE: %.2f m/s^2   COAST: %.2f m/s^2   ratio=%.2f" % [_v1, _v1 - v2, (_v1 - v2) / _v1])
			if _race.hits > 0 and _hit_time < 0:
				_hit_time = _t
				print("HIT: hits=%d at z=%.1f, speed=%.1f m/s" % [_race.hits, _car.global_position.z, _car.forward_speed()])
			if (_hit_time > 0 and _t - _hit_time > 1.0) or _t > 20.0:
				print("1 s AFTER HIT: speed=%.1f m/s (expect > 10), cone knocked %.1f m" % [_car.forward_speed(), _max_cone_moved()])
				_race.restart()
				print("RESTART: state=%d elapsed=%.2f hits=%d car z=%.1f cones back=%s" % [
					_race.state, _race.elapsed, _race.hits, _car.global_position.z, _max_cone_moved() < 0.05])
				_phase = 1
				_phase_start = _t
		1:
			if _t - _phase_start > 0.5 and _race.state == _race.State.READY:
				_race.start()
			_autopilot()
			if _result:
				print(_result)
				print("AUTOPILOT: max distance from racing line %.1f m" % _max_off)
				return true
			elif _t - _phase_start > 120.0:
				var p := _car.global_position
				print("AUTOPILOT TIMEOUT at (%.1f, %.1f), waypoint %d, hits=%d" % [p.x, p.z, _wp, _race.hits])
				return true
	return false


## Pure pursuit: aim at the point a short distance further along the racing
## line from the car's closest point; ease off the throttle in sharp turns.
func _autopilot() -> void:
	var line: PackedVector2Array = _course.racing_line
	var pos := Vector2(_car.global_position.x, _car.global_position.z)
	# Closest segment, searching forward a few segments from the last one.
	var best := INF
	for k in range(_wp, mini(_wp + 4, line.size())):
		var d := pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, line[k - 1], line[k]))
		if d < best:
			best = d
			_wp = k
	_max_off = maxf(_max_off, best)
	var speed: float = _car.forward_speed()
	var target := _point_along(line, pos, 3.0 + speed * 0.3)
	var fwd := _car.global_basis.z
	var to := Vector3(target.x - pos.x, 0, target.y - pos.y)
	var angle := Vector3(fwd.x, 0, fwd.z).signed_angle_to(to, Vector3.UP)
	_car.input_override = true
	# Positive angle = target toward +X of heading = screen-left = negative input.
	_car.override_steer = clampf(-angle * 3.0, -1.0, 1.0)
	_car.override_throttle = speed < (13.0 if absf(angle) < 0.15 else 9.0)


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


func _max_cone_moved() -> float:
	var most := 0.0
	for i in _cones.size():
		most = maxf(most, _cones[i].global_position.distance_to(_cone_starts[i]))
	return most


## Static layout checks: the racing line never crosses or runs close to
## itself, and no cone sits too close to the racing line.
func _check_layout() -> void:
	var line: PackedVector2Array = _course.racing_line
	var length := 0.0
	var closest_other := INF
	for i in line.size() - 1:
		length += line[i].distance_to(line[i + 1])
		for j in range(i + 3, line.size() - 1):  # skip neighbouring segments
			if Geometry2D.segment_intersects_segment(line[i], line[i + 1], line[j], line[j + 1]) != null:
				print("LAYOUT FAIL: segment %d crosses segment %d" % [i, j])
			for p in [line[j], line[j + 1]]:
				closest_other = minf(closest_other, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	var min_clear := INF
	var worst := Vector2.ZERO
	for c in _cone_starts:
		var p := Vector2(c.x, c.z)
		for i in line.size() - 1:
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]))
			if d < min_clear:
				min_clear = d
				worst = p
	print("LAYOUT: line length %.0f m; closest approach of non-adjacent parts %.1f m; cone nearest the line %.2f m at (%.1f, %.1f) (need > 0.9: tyre half-width 0.65 + cone base 0.22)" % [
		length, closest_other, min_clear, worst.x, worst.y])
