extends SceneTree
## Renders screenshots of the game for checking the look on the laptop
## (needs a window, so no --headless):
##   godot --fixed-fps 60 --resolution 720x1544 --script res://tests/preview.gd -- OUT_PREFIX
## Saves OUT_PREFIX_<seconds>.png at each time in SHOTS: the ready screen
## (GO button), then the autopilot driving course #1, then the results panel
## (the run is ended early at END, which counts as missing cones).

const SHOTS := [0.3, 2.0, 6.0, 14.0, 15.0]
const START := 0.5
const END := 14.5

var _car: VehicleBody3D
var _course: Node3D
var _race: Node
var _pilot := Autopilot.new()
var _t := 0.0
var _next := 0
var _prefix := "preview"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_prefix = args[0]
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Course").course_seed = 1
	root.add_child(main)
	_course = main.get_node("Course")
	_race = main.get_node("Race")
	_race.save = SaveData.new("user://test_save.cfg")
	_car = main.get_node("Car")
	_car.input_override = true


func _physics_process(delta: float) -> bool:
	_t += delta
	if _t >= START and _race.state == _race.State.READY:
		_race.start()
	if _t >= END and _race.state == _race.State.RUNNING:
		_race._on_finish_crossed(_car)
	if _race.state == _race.State.RUNNING:
		_pilot.drive(_car, _course.racing_line)
	return false


func _process(_delta: float) -> bool:
	if _next < SHOTS.size() and _t >= SHOTS[_next]:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s_%d.png" % [_prefix, roundi(SHOTS[_next])])
		_next += 1
	return _next >= SHOTS.size()
