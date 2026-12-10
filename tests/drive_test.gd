extends SceneTree
## Headless check for the Phase 3 timed course:
##   godot --headless --fixed-fps 60 --script res://tests/drive_test.gd
## 1) Drives straight into the first block: expect a penalty.
## 2) Restarts and autopilots through the gaps: expect a finish with a time.

const PATH := [  # (z, target x) waypoints threading the obstacle gaps
	Vector2(25, 0), Vector2(40, -4), Vector2(55, 0), Vector2(70, 4), Vector2(85, 0),
	Vector2(100, -4), Vector2(115, 0), Vector2(130, 4), Vector2(145, 3), Vector2(160, 2.5),
	Vector2(175, 0), Vector2(190, 3.5), Vector2(205, 0), Vector2(220, -4), Vector2(235, 0),
	Vector2(250, 4), Vector2(265, 0), Vector2(280, -4), Vector2(300, -4.5), Vector2(345, 0),
]

var _race: Node
var _car: VehicleBody3D
var _t := 0.0
var _phase := 0
var _phase_start := 0.0
var _result := ""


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
		0:  # straight run into the first block
			if _t > 0.5 and _race.state == _race.State.READY:
				_race.start()
			if _race.hits > 0 or _t > 8.0:
				print("STRAIGHT RUN: hits=%d at z=%.1f, timer=%.2f (expect hits >= 1)" % [_race.hits, _car.global_position.z, _race.elapsed])
				_race.restart()
				print("RESTART: state=%d elapsed=%.2f hits=%d z=%.1f (expect 0, 0.00, 0, 0.0)" % [_race.state, _race.elapsed, _race.hits, _car.global_position.z])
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
