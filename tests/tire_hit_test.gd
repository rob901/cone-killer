extends SceneTree
## A cone that only the tyre overlaps (not the body) must still count as a hit.
##   godot --headless --fixed-fps 60 --script res://tests/tire_hit_test.gd
## The car drives straight from the start; a lone cone sits 0.75 m to its side
## at z = 20: clear of the 1.0 m-wide body, inside the 1.3 m tyre track.

var _race: Node
var _car: VehicleBody3D
var _t := 0.0
var _placed := false


func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	_race = main.get_node("Race")
	_car = main.get_node("Car")


func _process(delta: float) -> bool:
	_t += delta
	if not _placed:
		_placed = true
		main_course()._add_cone(Transform3D(Basis.IDENTITY, Vector3(0.75, 0, 20)), true)
		_race.start()
	if _race.state == _race.State.RUNNING:
		_car.input_override = true
		_car.override_throttle = true
		_car.override_steer = 0.0
	if _car.global_position.z > 25.0 or _t > 10.0:
		print("TYRE HIT TEST: hits=%d at car x=%.2f -> %s" % [
			_race.hits, _car.global_position.x, "PASS" if _race.hits == 1 else "FAIL (tyre went through the cone)"])
		return true
	return false


func main_course() -> Node3D:
	return root.get_node("Main/Course")
