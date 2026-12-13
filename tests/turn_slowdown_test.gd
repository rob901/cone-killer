extends SceneTree
## Steering slows the car (finger down the whole time):
##   godot --headless --fixed-fps 60 --script res://tests/turn_slowdown_test.gd
## For each steering amount: reset, drive straight to top speed, then hold
## that steering. Measures how fast it slows over the first half second and
## the speed it settles at, against car.turn_slowdown(). Then lifts the
## finger at top speed and measures coasting (~1 m/s^2, steering centred).
## The cones are removed so the car has the open lot to itself.

const AMOUNTS := [0.0, 0.03, 0.2, 0.4, 0.6, 0.8, 1.0]

var _car: VehicleBody3D
var _t := 0.0
var _case := -1
var _case_t := 0.0
var _v0 := 0.0
var _v_half := 0.0
var _fails := 0


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Course").course_seed = 1
	root.add_child(main)
	_car = main.get_node("Car")


func _physics_process(delta: float) -> bool:
	_t += delta
	if _case == -1:
		if _t < 0.2:
			return false
		for c in root.get_node("Main/Course").get_children():
			if c.is_in_group("cone"):
				c.queue_free()
		_next()
		return false
	_case_t += delta
	var coasting := _case == AMOUNTS.size()
	_car.input_override = true
	_car.override_throttle = not (coasting and _case_t > 4.0)
	_car.override_steer = AMOUNTS[_case] if _case_t > 4.0 and not coasting else 0.0
	var v: float = _car.forward_speed()
	if is_equal_approx(_case_t, 4.0) or (_case_t > 4.0 and _v0 == 0.0):
		_v0 = v
	if _case_t >= 4.5 and _v_half == 0.0:
		_v_half = v
	if _case_t >= 10.0:
		var rate := (_v0 - _v_half) / 0.5
		if coasting:
			var ok := rate > 0.7 and rate < 1.3 and absf(_car.steering) < 0.01
			_fails += 0 if ok else 1
			print("COAST from %.1f m/s: slows %.2f m/s^2, steering %.3f (expect ~1, 0) %s" % [_v0, rate, _car.steering, "ok" if ok else "FAIL"])
			print("TURN SLOWDOWN TEST: %s" % ("PASS" if _fails == 0 else "FAIL"))
			return true
		var want: Dictionary = _car.turn_slowdown(AMOUNTS[_case])
		var ok: bool = absf(v - want.speed) < 1.0 and (want.decel == 0.0 and rate < 0.5 or absf(rate - want.decel) < maxf(1.0, want.decel * 0.25))
		_fails += 0 if ok else 1
		print("steer %3d%%: from %.1f m/s slows %5.2f m/s^2 (want %5.2f), settles %.1f m/s = %2.0f mph (want %.1f) %s" % [
			roundi(AMOUNTS[_case] * 100), _v0, rate, want.decel, v, v * 2.23694, want.speed, "ok" if ok else "FAIL"])
		_next()
	return false


func _next() -> void:
	_case += 1
	_case_t = 0.0
	_v0 = 0.0
	_v_half = 0.0
	_car.reset_to_start()
	_car.start_driving()
