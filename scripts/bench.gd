class_name Bench
extends Node
## Hidden frame-rate benchmark for checking performance on a phone without
## touching it. If the file user://bench exists when the game starts, it is
## deleted and one run is driven by the autopilot (tests/autopilot.gd);
## frame-time stats are printed to the log at the end:
##   adb shell run-as com.conekiller.game touch files/bench
##   (launch the app)   adb logcat -s godot | grep BENCH

const FLAG := "user://bench"

var _race: Node
var _pilot := Autopilot.new()
var _frames: Array[float] = []
var _gpu: Array[float] = []
var _cpu: Array[float] = []
var _t := 0.0


static func requested() -> bool:
	return FileAccess.file_exists(FLAG)


func _init(race: Node) -> void:
	_race = race
	# Never touch the player's best times.
	_race.save = SaveData.new("user://bench_save.cfg")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FLAG))


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_race.car.input_override = true
	_race.finished.connect(func(_a, _b, _c) -> void: _report())
	_race.did_not_finish.connect(func(_a, _b, _c) -> void: _report())


func _physics_process(_delta: float) -> void:
	if _race.state == _race.State.RUNNING:
		_pilot.drive(_race.car, _race.course.racing_line)


func _process(delta: float) -> void:
	_t += delta
	if _t > 1.5 and _race.state == _race.State.READY:
		_race.start()
	if _race.state == _race.State.RUNNING:
		_frames.append(delta)
		var vp := get_viewport().get_viewport_rid()
		_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu())


func _report() -> void:
	var sorted := _frames.duplicate()
	sorted.sort()
	var total := 0.0
	for f in _frames:
		total += f
	var n := sorted.size()
	print("BENCH: course #%d" % _race.course.course_seed)
	print("BENCH: %d frames, average %.1f fps, slowest 1%% %.1f fps, slowest 5%% %.1f fps, worst frame %.1f ms, 3D at %dx%d" % [
		n, n / total, 1.0 / sorted[int(n * 0.99)], 1.0 / sorted[int(n * 0.95)], sorted[n - 1] * 1000.0,
		roundi(get_window().size.x * get_viewport().scaling_3d_scale),
		roundi(get_window().size.y * get_viewport().scaling_3d_scale)])
	_gpu.sort()
	_cpu.sort()
	print("BENCH: render time per frame (60 fps budget 16.7 ms): GPU median %.1f ms, slowest 5%% %.1f ms; CPU median %.1f ms, slowest 5%% %.1f ms" % [
		_gpu[n / 2], _gpu[int(n * 0.95)], _cpu[n / 2], _cpu[int(n * 0.95)]])
	_race.car.input_override = false
	queue_free()
