extends SceneTree
## Renders the car from four angles for checking the model on the laptop:
##   godot --resolution 800x600 --script res://tests/car_preview.gd -- OUT_PREFIX

const VIEWS := [Vector3(2.2, 1.0, 2.6), Vector3(-3.2, 0.7, 0.0), Vector3(1.6, 1.6, -2.6), Vector3(0.0, 4.5, -6.0)]
var _cam: Camera3D
var _frame := 0
var _prefix := "car"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_prefix = args[0]
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Course").course_seed = 1
	root.add_child(main)
	main.get_node("HUD").hide()
	main.get_node("ChaseCamera").queue_free()
	_cam = Camera3D.new()
	_cam.fov = 40
	root.add_child(_cam)
	_cam.make_current()


func _process(_delta: float) -> bool:
	_frame += 1
	var i := _frame / 20
	if i >= VIEWS.size():
		return true
	_cam.position = VIEWS[i]
	_cam.look_at(Vector3(0, 0.35, 0))
	if _frame % 20 == 19:
		root.get_viewport().get_texture().get_image().save_png("%s_%d.png" % [_prefix, i])
	return false
