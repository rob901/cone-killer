extends SceneTree
## Headless check for the Phase 3 timed course:
##   godot --headless --fixed-fps 60 --script res://tests/drive_test.gd
## 0) Holds throttle 1 s, then lifts 1 s: deceleration should be ~half acceleration.
## 1) Drives straight down the middle into the first cone row: expect a penalty,
##    cones knocked away, and the car still moving. Restart puts cones back.
## 2) Restarts and autopilots through the gaps: expect a finish with a time.

const PATH := [  # (z, target x) waypoints weaving round each standing cone
	Vector2(25, 0), Vector2(40, -3), Vector2(55, 0), Vector2(70, 3), Vector2(85, 0),
	Vector2(100, -3), Vector2(115, 0), Vector2(130, 3), Vector2(145, 0), Vector2(160, -3),
	Vector2(175, 0), Vector2(190, 3), Vector2(205, 0), Vector2(220, -3), Vector2(235, 0),
	Vector2(250, 3), Vector2(265, 0), Vector2(280, -3), Vector2(295, 0), Vector2(310, 3),
	Vector2(325, 0), Vector2(345, 0),
]

var _race: Node
var _car: VehicleBody3D
var _t := 0.0
var _phase := 0
var _phase_start := 0.0
var _result := ""
var _hit_time := -1.0
var _go_time := -1.0
var _v1 := 0.0
var _checked_coast := false
var _boxes: Array[RigidBody3D] = []
var _box_starts: Array[Vector3] = []


func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	_race = main.get_node("Race")
	_car = main.get_node("Car")
	_race.finished.connect(func(time, hits, total):
		_result = "FINISHED time=%.2f hits=%d total=%.2f" % [time, hits, total])


func _process(delta: float) -> bool:
	_t += delta
	match _phase:
		0:  # straight run into the first cone row
			if _boxes.is_empty():
				for b in root.get_node("Main/Course").get_children():
					if b is RigidBody3D:
						_boxes.append(b)
						_box_starts.append(b.global_position)
			if _t > 0.5 and _race.state == _race.State.READY:
				_race.start()
			if _race.state == _race.State.RUNNING and _go_time < 0:
				_go_time = _t
			var since_go := _t - _go_time if _go_time >= 0 else -1.0
			# Throttle held except during the 1-2 s window after GO.
			var hold := not (since_go >= 1.0 and since_go < 2.0)
			_car._touch_index = 0 if hold else -1
			_car.steer_input = 0.0
			if since_go >= 1.0 and _v1 == 0.0:
				_v1 = _car.forward_speed()
			if since_go >= 2.0 and not _checked_coast:
				_checked_coast = true
				var v2: float = _car.forward_speed()
				print("THROTTLE: %.2f m/s^2   COAST: %.2f m/s^2   ratio=%.2f (expect ~0.5)" % [_v1, _v1 - v2, (_v1 - v2) / _v1])
			if _race.hits > 0 and _hit_time < 0:
				_hit_time = _t
				print("HIT: hits=%d at z=%.1f, speed=%.1f m/s" % [_race.hits, _car.global_position.z, _car.forward_speed()])
			if (_hit_time > 0 and _t - _hit_time > 1.0) or _t > 20.0:
				print("1 s AFTER HIT: car speed=%.1f m/s (expect > 10), hits=%d (expect 1), cone knocked %.1f m" % [
					_car.forward_speed(), _race.hits, _max_box_moved()])
				_race.restart()
				print("RESTART: state=%d elapsed=%.2f hits=%d car z=%.1f cones back=%s" % [
					_race.state, _race.elapsed, _race.hits, _car.global_position.z, _max_box_moved() < 0.05])
				_phase = 1
				_phase_start = _t
		1:  # autopilot through the course
			if _t - _phase_start > 0.5 and _race.state == _race.State.READY:
				_race.start()
			_autopilot()
			if _result:
				print(_result)
				print("CAR STOPPED: speed=%.1f m/s after finish" % _car.forward_speed())
				_phase = 2
				_phase_start = _t
			elif _t - _phase_start > 45.0:
				print("AUTOPILOT TIMEOUT at z=%.1f x=%.1f hits=%d" % [_car.global_position.z, _car.global_position.x, _race.hits])
				return true
		2:
			if _t - _phase_start > 2.0:
				print("AFTER STOP: speed=%.1f m/s state=%d (3 = FINISHED) z=%.1f (end wall at 370)" % [_car.forward_speed(), _race.state, _car.global_position.z])
				return true
	return false


func _autopilot() -> void:
	var pos := _car.global_position
	var target_x := 0.0
	for p in PATH:
		if p.x > pos.z:
			target_x = p.y
			break
	# Screen-right input moves the car toward -X (camera looks down +Z).
	var steer := -((target_x - pos.x) * 0.5 - _car.linear_velocity.x * 0.35)
	_car._touch_index = 0
	_car.steer_input = clampf(steer, -1.0, 1.0)


func _max_box_moved() -> float:
	var most := 0.0
	for i in _boxes.size():
		most = maxf(most, _boxes[i].global_position.distance_to(_box_starts[i]))
	return most
