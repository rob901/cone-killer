extends SceneTree
## A cone that only the tyre overlaps (not the body) must still count as a hit.
##   godot --headless --fixed-fps 60 --script res://tests/tire_hit_test.gd
## The car drives straight from the start. When it reaches z = 15, a lone cone
## is placed 5 m ahead, 0.72 m to the side of the car's actual line. The cone's
## collider body has a 0.14 m radius (its flat base is too low for the tyre
## collider, which sits 8 cm up), so the tyre-only zone is a cone centre 0.64
## to 0.79 m out: clear of the 1.0 m-wide body, inside the 1.3 m tyre track.
## Placing it relative to the car keeps the test immune to the car's tiny
## straight-line drift.

var _race: Node
var _car: VehicleBody3D
var _t := 0.0
var _placed := false


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_race = main.get_node("Race")
	_car = main.get_node("Car")


func _process(delta: float) -> bool:
	_t += delta
	if _race.state == _race.State.READY:
		_race.start()
	if not _placed and _car.global_position.z > 15.0:
		_placed = true
		var x := _car.global_position.x + 0.72
		main_course()._add_cone(Transform3D(Basis.IDENTITY, Vector3(x, 0, _car.global_position.z + 5.0)), true)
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
