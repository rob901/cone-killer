extends SceneTree
## Random course generator:
##   godot --headless --fixed-fps 60 --script res://tests/generator_test.gd
## A) Builds courses for seeds 1..LAYOUTS and checks each one (validate(),
##    sharpest corner, length), and that the same seed gives the same course.
##    No dead gaps on legs (longer than 1.2 s at top speed and 25% more
##    than the swing there needs); gap stats include sweeper wall cones.
## B) Drives DRIVES of them with the autopilot: each should finish, 0 hits.

const LAYOUTS := 300
const DRIVES := 12

var _course: Node3D
var _race: Node
var _car: VehicleBody3D
var _pilot := Autopilot.new()
var _drive_seeds: Array[int] = []
var _drive_i := -1
var _result := ""
var _t0 := 0.0
var _t := 0.0
var _drive_fails := 0
var _times: Array[float] = []
var _long_gaps := 0  # dead gaps on legs (course.dead_gaps, summed)


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Course").course_seed = 1
	root.add_child(main)
	_course = main.get_node("Course")
	_race = main.get_node("Race")
	_race.save = SaveData.new("user://test_save.cfg")
	_car = main.get_node("Car")
	_race.finished.connect(func(time, hits, _total):
		_result = "finished %.1f s, %d hits" % [time, hits]
		if hits > 0:
			_drive_fails += 1
		_times.append(time))
	_race.did_not_finish.connect(func(_time, _hits, reason):
		_result = "DNF " + reason
		_drive_fails += 1)
	_check_layouts()


func _check_layouts() -> void:
	var used := {}
	var retries := 0
	var lengths: Array[float] = []
	var cones: Array[int] = []
	var sharpest := 0.0
	var gaps: Array[float] = []  # seconds at top speed between consecutive markers
	var worst_gap := {"gap": 0.0, "seed": 0}
	var runs := 0
	var tightest := {"radius": INF, "seed": 0}
	var kinds := {}
	for seed in range(1, LAYOUTS + 1):
		_course.build(seed)
		if _course.course_seed != seed:
			retries += 1
		used[_course.course_seed] = true
		var problems: Array[String] = _course.validate()
		if not problems.is_empty():
			print("LAYOUT FAIL seed %d: %s" % [seed, problems])
		var line: PackedVector2Array = _course.racing_line
		var length := 0.0
		for i in line.size() - 1:
			length += line[i].distance_to(line[i + 1])
		lengths.append(length)
		for k in _course.element_counts:
			kinds[k] = kinds.get(k, 0) + _course.element_counts[k]
		cones.append(_course._cones.size())
		var g := _gate_gaps(_course)
		runs += _course.open_runs.size()
		_long_gaps += _course.dead_gaps
		for x in g:
			gaps.append(x / _car.max_speed)
		if g.max() / _car.max_speed > worst_gap.gap:
			worst_gap = {"gap": g.max() / _car.max_speed, "seed": _course.course_seed}
		var tt: Dictionary = _course.tightest_turn()
		if tt.radius < tightest.radius:
			tightest = {"radius": tt.radius, "seed": _course.course_seed}
		var r: Array[Vector2] = _course.route
		for i in range(1, r.size() - 1):
			sharpest = maxf(sharpest, absf(rad_to_deg((r[i] - r[i - 1]).angle_to(r[i + 1] - r[i]))))
		if seed <= DRIVES:
			_drive_seeds.append(_course.course_seed)
	# Same seed, same course.
	_course.build(42)
	var a: PackedVector2Array = _course.racing_line.duplicate()
	_course.build(42)
	var same: bool = a == _course.racing_line
	print("ELEMENTS over %d courses: %s" % [LAYOUTS, kinds])
	gaps.sort()
	var over := gaps.filter(func(x): return x > 1.3).size()
	print("GAPS between cones at top speed (not counting the start straight or %d acceleration runs): median %.2f s, 90%% under %.2f s, 99%% under %.2f s, longest %.2f s (course #%d); %d over 1.3 s (a slalom weave alone needs %.2f s; wider swings need more); dead gaps (longer than 1.2 s and 25%% more than the swing needs): %d (expect 0)" % [
		runs, gaps[gaps.size() / 2], gaps[int(gaps.size() * 0.9)], gaps[int(gaps.size() * 0.99)], worst_gap.gap, worst_gap.seed, over, _course.min_slalom_gap / _car.max_speed, _long_gaps])
	var full_lock: float = _car.max_speed * _car.max_speed / _car.max_lateral_accel
	print("STEERING: tightest turn on any driving line %.1f m (course #%d); design limit %.1f m; car's full lock at top speed %.1f m -> needs at most %.0f%% lock flat out (slalom gap >= %.1f m, swing-in %.1f m)" % [
		tightest.radius, tightest.seed, _course.design_radius, full_lock, 100.0 * full_lock / tightest.radius, _course.min_slalom_gap, _course.weave_in])
	print("LAYOUTS: %d seeds built, %d needed a retry; length %.0f-%.0f m; %d-%d cones; sharpest corner %.0f°; same seed -> same course: %s" % [
		LAYOUTS, retries, lengths.min(), lengths.max(), cones.min(), cones.max(), sharpest, same])


func _physics_process(delta: float) -> bool:
	_t += delta
	if _drive_i == -1 or _result:
		if _drive_i >= 0:
			print("  course #%d: %s (max %.1f m off line)" % [_course.course_seed, _result, _pilot.max_off])
		_drive_i += 1
		if _drive_i >= _drive_seeds.size():
			print("DRIVES: %d courses, %d failed (DNF or hits); times %.1f-%.1f s" % [
				_drive_seeds.size(), _drive_fails, _times.min() if _times else 0.0, _times.max() if _times else 0.0])
			print("GENERATOR TEST: %s" % ("PASS" if _drive_fails == 0 and _times.size() == DRIVES and _long_gaps == 0 else "FAIL"))
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.cfg"))
			return true
		_race.new_course(_drive_seeds[_drive_i])
		_pilot.reset()
		_result = ""
		_t0 = _t
	if _race.state == _race.State.READY and _t - _t0 > 0.2:
		_race.start()
	_pilot.drive(_car, _course.racing_line)
	if _t - _t0 > 150.0:
		_result = "TIMEOUT"
		_drive_fails += 1
	return false


## Distance along the racing line between each pair of consecutive gates
## (and from the start to the first, and the last to the finish).
func _gate_gaps(c: Node3D) -> Array[float]:
	var line: PackedVector2Array = c.racing_line
	var along := [0.0]
	for i in line.size() - 1:
		along.append(along[i] + line[i].distance_to(line[i + 1]))
	var marks: Array[float] = [0.0]
	for g in c.gates:
		var best := INF
		var at := 0.0
		for i in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(g.cone, line[i], line[i + 1])
			var d: float = g.cone.distance_to(q)
			if d < best:
				best = d
				at = along[i] + line[i].distance_to(q)
		marks.append(at)
	for wall in c.walls:
		for p in wall:
			marks.append(_along(line, along, p))
	marks.append(along[along.size() - 1] - 15.0)  # the finish line
	marks.sort()
	# Acceleration runs, as distances along the line.
	var zones := []
	for r in c.open_runs:
		zones.append([_along(line, along, r[0]), _along(line, along, r[1])])
	var out: Array[float] = []
	for i in range(1, marks.size() - 1):  # skip the start straight
		var mid: float = (marks[i] + marks[i + 1]) / 2.0
		var in_run := false
		for z in zones:
			if mid > z[0] - 1.0 and mid < z[1] + 1.0:
				in_run = true
		if not in_run:
			out.append(marks[i + 1] - marks[i])
	return out


func _along(line: PackedVector2Array, along: Array, p: Vector2) -> float:
	var best := INF
	var at := 0.0
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		if p.distance_to(q) < best:
			best = p.distance_to(q)
			at = along[i] + line[i].distance_to(q)
	return at
