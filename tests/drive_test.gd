extends SceneTree
## Headless check for the course and run logic:
##   godot --headless --fixed-fps 60 --script res://tests/drive_test.gd
## Layout: racing line never crosses itself, cones clear of it, and the line
##   and all cones lie on the paved strip.
## 0) Throttle 1 s, lift 1 s (coast ~half accel), then straight on into the
##    first slalom: cone hit + DNF "Wrong side of a cone".
## 1) Restart, steer hard left off the paving: DNF "Off course".
## 2) Restart, autopilot along the racing line: finish, 0 hits, no DNF.

var _race: Node
var _car: VehicleBody3D
var _course: Node3D
var _t := 0.0
var _phase := 0
var _phase_start := 0.0
var _result := ""
var _go_time := -1.0
var _v1 := 0.0
var _checked_coast := false
var _cones: Array[RigidBody3D] = []
var _cone_starts: Array[Vector3] = []
var _wp := 1
var _max_off := 0.0


func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	_race = main.get_node("Race")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.cfg"))
	_race.save = SaveData.new("user://test_save.cfg")  # keep real best times untouched
	_car = main.get_node("Car")
	_course = main.get_node("Course")
	_race.penalty_added.connect(func(_hits):
		if _phase == 2:
			var p := _car.global_position
			print("AUTOPILOT HIT at (%.1f, %.1f), speed %.1f m/s" % [p.x, p.z, _car.forward_speed()]))
	_race.finished.connect(func(time, hits, total):
		_result = "FINISHED time=%.2f hits=%d total=%.2f" % [time, hits, total])
	_race.did_not_finish.connect(func(time, hits, reason):
		var p := _car.global_position
		_result = "DNF '%s' at (%.1f, %.1f) time=%.2f hits=%d" % [reason, p.x, p.z, time, hits])


func _process(delta: float) -> bool:
	_t += delta
	if _cones.is_empty():
		for b in _course.get_children():
			if b is RigidBody3D:
				_cones.append(b)
				_cone_starts.append(b.global_position)
		_check_layout()
	_car.input_override = true
	match _phase:
		0:
			if _t > 0.5 and _race.state == _race.State.READY:
				_race.start()
			if _race.state == _race.State.RUNNING and _go_time < 0:
				_go_time = _t
			var since_go := _t - _go_time if _go_time >= 0 else -1.0
			_car.override_steer = 0.0
			_car.override_throttle = not (since_go >= 1.0 and since_go < 2.0)
			if since_go >= 1.0 and _v1 == 0.0:
				_v1 = _car.forward_speed()
			if since_go >= 2.0 and not _checked_coast:
				_checked_coast = true
				var v2: float = _car.forward_speed()
				print("THROTTLE: %.2f m/s^2   COAST: %.2f m/s^2   ratio=%.2f" % [_v1, _v1 - v2, (_v1 - v2) / _v1])
			if _result or _t > 20.0:
				print("STRAIGHT ON: %s (expect DNF 'Wrong side of a cone', hits >= 1)" % _result)
				_check_results_panel()
				_next_phase()
		1:
			if _t - _phase_start > 0.5 and _race.state == _race.State.READY:
				_race.start()
			_car.override_throttle = true
			_car.override_steer = -1.0 if _t - _phase_start > 1.8 else 0.0  # hard screen-left
			if _result or _t - _phase_start > 15.0:
				print("HARD LEFT: %s (expect DNF 'Off course', hits 0)" % _result)
				_next_phase()
		2:
			if _t - _phase_start > 0.5 and _race.state == _race.State.READY:
				_race.start()
			_autopilot()
			if _result:
				print("AUTOPILOT: %s (expect FINISHED, hits 0); max distance from racing line %.1f m" % [_result, _max_off])
				print("BEST: new best=%s, saved best=%.2f (expect true, same as total)" % [_race.last_was_best, _race.best_time()])
				DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.cfg"))
				return true
			elif _t - _phase_start > 120.0:
				print("AUTOPILOT TIMEOUT")
				return true
	return false


func _next_phase() -> void:
	_race.restart()
	print("RESTART: state=%d elapsed=%.2f hits=%d cones back=%s" % [
		_race.state, _race.elapsed, _race.hits, _max_cone_moved() < 0.05])
	_result = ""
	_phase += 1
	_phase_start = _t


## Pure pursuit: aim at the point a short distance further along the racing
## line from the car's closest point; ease off the throttle in sharp turns.
func _autopilot() -> void:
	var line: PackedVector2Array = _course.racing_line
	var pos := Vector2(_car.global_position.x, _car.global_position.z)
	var best := INF
	for k in range(_wp, mini(_wp + 4, line.size())):
		var d := pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, line[k - 1], line[k]))
		if d < best:
			best = d
			_wp = k
	_max_off = maxf(_max_off, best)
	var speed: float = _car.forward_speed()
	var target := _point_along(line, pos, 3.0 + speed * 0.3)
	var fwd := _car.global_basis.z
	var to := Vector3(target.x - pos.x, 0, target.y - pos.y)
	var angle := Vector3(fwd.x, 0, fwd.z).signed_angle_to(to, Vector3.UP)
	# Positive angle = target toward +X of heading = screen-left = negative input.
	_car.override_steer = clampf(-angle * 3.0, -1.0, 1.0)
	_car.override_throttle = speed < (13.0 if absf(angle) < 0.15 else 9.0)


func _point_along(line: PackedVector2Array, pos: Vector2, dist: float) -> Vector2:
	var p := Geometry2D.get_closest_point_to_segment(pos, line[_wp - 1], line[_wp])
	var k := _wp
	while k < line.size():
		var leg := p.distance_to(line[k])
		if leg >= dist:
			return p + (line[k] - p) / leg * dist
		dist -= leg
		p = line[k]
		k += 1
	return line[line.size() - 1]


func _max_cone_moved() -> float:
	var most := 0.0
	for i in _cones.size():
		most = maxf(most, _cones[i].global_position.distance_to(_cone_starts[i]))
	return most


func _check_layout() -> void:
	var line: PackedVector2Array = _course.racing_line
	var length := 0.0
	var closest_other := INF
	for i in line.size() - 1:
		length += line[i].distance_to(line[i + 1])
		for j in range(i + 3, line.size() - 1):
			if Geometry2D.segment_intersects_segment(line[i], line[i + 1], line[j], line[j + 1]) != null:
				print("LAYOUT FAIL: segment %d crosses segment %d" % [i, j])
			for p in [line[j], line[j + 1]]:
				closest_other = minf(closest_other, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	var min_clear := INF
	var cone_off := 0.0
	for c in _cone_starts:
		var p := Vector2(c.x, c.z)
		cone_off = maxf(cone_off, _course.distance_from_centre(p))
		for i in line.size() - 1:
			min_clear = minf(min_clear, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	var line_off := 0.0
	for i in line.size() - 1:
		for k in 11:
			line_off = maxf(line_off, _course.distance_from_centre(line[i].lerp(line[i + 1], k / 10.0)))
	var hw: float = _course.surface_half_width
	print("LAYOUT: %d cones, %d gates; line %.0f m; non-adjacent parts >= %.1f m apart; cone nearest line %.2f m (need > 0.9)" % [
		_cones.size(), _course.gates.size(), length, closest_other, min_clear])
	print("LAYOUT: racing line up to %.1f m from centre, cones up to %.1f m (paving half-width %.1f; need line < %.1f)" % [
		line_off, cone_off, hw, hw - 1.5])


## Results panel after a DNF: title, "?" button, and the tips popup.
func _check_results_panel() -> void:
	var hud := root.get_node("Main/HUD")
	var help: Button = hud.get_node("HelpButton")
	var tips: Control = hud.get_node("Tips")
	var before := tips.visible
	help.pressed.emit()
	var opened := tips.visible
	hud.get_node("Tips/VBox/OkButton").pressed.emit()
	print("RESULTS PANEL: title='%s' hits='%s' total='%s' ? visible=%s tips hidden->open->closed=%s" % [
		hud.get_node("Results/VBox/Title").text, hud.get_node("Results/VBox/Hits").text,
		hud.get_node("Results/VBox/Total").text, help.visible, not before and opened and not tips.visible])
