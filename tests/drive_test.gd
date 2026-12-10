extends SceneTree
## Headless sanity check for Phase 2 driving:
##   godot --headless --fixed-fps 60 --script res://tests/drive_test.gd
## Drives straight, then steers right (screen-right), and prints a report.

var _car: VehicleBody3D
var _cam: Camera3D
var _t := 0.0
var _next_report := 0.0
var _turn_start := Vector3.ZERO


func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	_car = main.get_node("Car")
	_cam = main.get_node("ChaseCamera")


func _process(delta: float) -> bool:
	_t += delta
	if _t > 1.0 and not _car.driving:
		_car.start_driving()
	if _t > 5.0 and _car._touch_index == -1:
		_car._touch_index = 0
		_car.steer_input = 1.0  # full drag to the right
		_turn_start = _car.global_position
	if _t >= _next_report:
		_next_report += 0.5
		var up := _car.global_basis.y.dot(Vector3.UP)
		print("t=%.1f pos=(%.1f, %.2f, %.1f) speed=%.1f m/s steer=%.2f up=%.2f fwd_vs_cam=%.2f" % [
			_t, _car.global_position.x, _car.global_position.y, _car.global_position.z,
			_car.forward_speed(), _car.steering, up,
			_car.global_basis.z.dot(-_cam.global_basis.z)])
	if _t > 8.0:
		var moved := _car.global_position - _turn_start
		print("RIGHT-TURN CHECK: lateral vs camera right = %.2f (should be > 0)" % moved.dot(_cam.global_basis.x))
		return true
	return false
