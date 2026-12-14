extends SceneTree
## Headless check for the course and run logic:
##   godot --headless --fixed-fps 60 --script res://tests/drive_test.gd
## Layout: racing line never crosses itself, cones clear of it, line and
##   cones on the lot, and each gate lies ahead of the previous one.
## Rules (direct checks): off the lot, wrong side of a cone, outside a
##   two-cone gate, finishing with a gate skipped -> "Missed a cone".
## 0) Finger down 1 s, lift 1 s (coast ~1 m/s^2), then straight on: the route
##    turns away, so this must end in a DNF.
## 1) (skipped: off course is checked directly above)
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
var _pilot := Autopilot.new()


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.get_node("Course").course_seed = 1  # a fixed course, so results repeat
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
			# Press after GO (a normal launch), lift 1-2 s after GO.
			_car.override_throttle = since_go >= 0.0 and not (since_go >= 1.0 and since_go < 2.0)
			if since_go >= 1.0 and _v1 == 0.0:
				_v1 = _car.forward_speed()
			if since_go >= 2.0 and not _checked_coast:
				_checked_coast = true
				var v2: float = _car.forward_speed()
				print("THROTTLE: %.2f m/s^2   COAST: %.2f m/s^2   ratio=%.2f" % [_v1, _v1 - v2, (_v1 - v2) / _v1])
			if _result or _t > 45.0:
				print("STRAIGHT ON: %s (expect a DNF)" % _result)
				_check_results_panel()
				_next_phase()
		1:
			_check_rules()
			_next_phase()
		2:
			if _t - _phase_start > 0.5 and _race.state == _race.State.READY:
				_race.start()
			_autopilot()
			if _result:
				print("AUTOPILOT: %s (expect FINISHED, hits 0); max distance from racing line %.1f m" % [_result, _pilot.max_off])
				print("BEST: new best=%s, saved best=%.2f (expect true, same as total)" % [_race.last_was_best, _race.best_time()])
				var hud := root.get_node("Main/HUD")
				var old_seed: int = _course.course_seed
				hud.get_node("GearButton").pressed.emit()
				hud.get_node("Menu/VBox/NewCourseButton").pressed.emit()
				print("GEAR MENU: New course #%d -> #%d, state=%d, menu closed=%s (expect a different number, 0, true)" % [
					old_seed, _course.course_seed, _race.state, not hud.get_node("Menu").visible])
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


func _autopilot() -> void:
	_pilot.drive(_car, _course.racing_line)


func _max_cone_moved() -> float:
	var most := 0.0
	for i in _cones.size():
		most = maxf(most, _cones[i].global_position.distance_to(_cone_starts[i]))
	return most


func _check_layout() -> void:
	var line: PackedVector2Array = _course.racing_line
	var lot: Rect2 = _course.lot
	var length := 0.0
	var closest_other := INF
	var line_margin := INF
	var along := [0.0]  # distance along the line at each point
	for i in line.size() - 1:
		along.append(along[i] + line[i].distance_to(line[i + 1]))
	for i in line.size() - 1:
		length += line[i].distance_to(line[i + 1])
		line_margin = minf(line_margin, _edge_margin(lot, line[i]))
		for j in range(i + 2, line.size() - 1):
			if Geometry2D.segment_intersects_segment(line[i], line[i + 1], line[j], line[j + 1]) != null:
				print("LAYOUT FAIL: segment %d crosses segment %d" % [i, j])
			if along[j] - along[i + 1] < 60.0:
				continue  # nearby along the route: not a separate part of the course
			for p in [line[j], line[j + 1]]:
				closest_other = minf(closest_other, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	var min_clear := INF
	var cone_margin := INF
	for c in _cone_starts:
		var p := Vector2(c.x, c.z)
		cone_margin = minf(cone_margin, _edge_margin(lot, p))
		for i in line.size() - 1:
			min_clear = minf(min_clear, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	# Walk the racing line: every gate must be crossed, in order, on its open side.
	var next := 0
	var wrong := 0
	for i in line.size() - 1:
		for k in 20:
			var a := line[i].lerp(line[i + 1], k / 20.0)
			var b := line[i].lerp(line[i + 1], (k + 1) / 20.0)
			if next < _course.gates.size():
				var r: int = _course.gate_result(next, a, b)
				if r == 1:
					next += 1
				elif r == -1:
					wrong += 1
	var xs := []
	for p in line:
		xs.append(p.x)
	# Sharpest corner and widest leg angle off straight ahead (+Z).
	var route: Array = _course.route
	var max_turn := 0.0
	var max_off_axis := 0.0
	for i in route.size() - 1:
		var d: Vector2 = (route[i + 1] - route[i]).normalized()
		max_off_axis = maxf(max_off_axis, rad_to_deg(absf(Vector2(0, 1).angle_to(d))))
		if i > 0:
			max_turn = maxf(max_turn, rad_to_deg(absf((route[i] - route[i - 1]).angle_to(d))))
	print("LAYOUT: sharpest corner %.0f°, legs at most %.0f° off straight ahead" % [max_turn, max_off_axis])
	print("LAYOUT: %d cones, %d gates; line %.0f m, swings x %.0f..%.0f; parts 60+ m apart along the route are >= %.1f m apart; cone nearest line %.2f m (need > 0.9)" % [
		_cones.size(), _course.gates.size(), length, xs.min(), xs.max(), closest_other, min_clear])
	print("LAYOUT: course #%d, validate() problems: %s" % [_course.course_seed, _course.validate()])
	print("LAYOUT: line >= %.1f m from lot edge, cones >= %.1f m; racing line passes %d/%d gates in order, %d wrong side (expect all, 0)" % [
		line_margin, cone_margin, next, _course.gates.size(), wrong])


func _edge_margin(r: Rect2, p: Vector2) -> float:
	return minf(minf(p.x - r.position.x, r.end.x - p.x), minf(p.y - r.position.y, r.end.y - p.y))


## The three DNF rules, checked directly.
func _check_rules() -> void:
	var lot: Rect2 = _course.lot
	var off_ok: bool = _course.is_off_course(Vector2(lot.end.x + 1, 100)) and not _course.is_off_course(lot.get_center())
	var single := -1
	var pair := -1
	for i in _course.gates.size():
		if _course.gates[i].get("pair", false):
			pair = i if pair < 0 else pair
		elif single < 0:
			single = i
	var g: Dictionary = _course.gates[single]
	var before: Vector2 = g.cone - g.travel * 2.0
	var after: Vector2 = g.cone + g.travel * 2.0
	var open_ok: bool = _course.gate_result(single, before + g.open * 3, after + g.open * 3) == 1
	var wrong_ok: bool = _course.gate_result(single, before - g.open * 3, after - g.open * 3) == -1
	# Two-cone gate: between passes; outside either cone is a DNF.
	var p: Dictionary = _course.gates[pair]
	var pb: Vector2 = p.cone - p.travel * 2.0
	var pa: Vector2 = p.cone + p.travel * 2.0
	var outside: float = p.half + 0.5
	var gate_ok: bool = _course.gate_result(pair, pb, pa) == 1 \
		and _course.gate_result(pair, pb + p.open * outside, pa + p.open * outside) == -1 \
		and _course.gate_result(pair, pb - p.open * outside, pa - p.open * outside) == -1
	print("RULES: two-cone gate: between passes, outside either cone = DNF: %s (expect true)" % gate_ok)
	# Sweeper wall: crossing it is off course; staying inside isn't.
	if _course.walls.is_empty():
		print("RULES: sweeper wall: course has none")
	else:
		var wall: PackedVector2Array = _course.walls[0]
		var w: Vector2 = wall[wall.size() / 2]
		var line: PackedVector2Array = _course.racing_line
		var on_line := w
		for i in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(w, line[i], line[i + 1])
			if q.distance_to(w) < on_line.distance_to(w) or on_line == w:
				on_line = q
		var out := (w - on_line).normalized()
		var crossed: bool = _course.crosses_wall(on_line, w + out * 2.0)
		var inside: bool = _course.crosses_wall(on_line, w - out * 1.0)
		print("RULES: sweeper wall %.1f m outside the line: crossing it=%s, staying inside=%s (expect true, false)" % [
			on_line.distance_to(w), crossed, inside])
	_race.next_gate = pair
	_race._prev_pos = pb + p.open * outside
	_race.state = _race.State.RUNNING
	_car.global_position = Vector3(pa.x + p.open.x * outside, 0.3, pa.y + p.open.y * outside)
	_race._physics_process(0.0)
	print("RULES: car driven outside a gate -> '%s' (expect 'Outside a gate')" % _race.dnf_reason)
	_race.restart()
	# Slalom cone: the wrong side is off course.
	var sl := -1
	for i in _course.gates.size():
		if _course.gates[i].get("slalom", false):
			sl = i
			break
	if sl < 0:
		print("RULES: slalom: course has no slalom")
	else:
		var sg: Dictionary = _course.gates[sl]
		var sb: Vector2 = sg.cone - sg.travel * 2.0 - sg.open * 2.0
		var sa: Vector2 = sg.cone + sg.travel * 2.0 - sg.open * 2.0
		_race.start()
		_race._run_id += 1
		_race.next_gate = sl
		_race._prev_pos = sb
		_race.state = _race.State.RUNNING
		_car.global_position = Vector3(sa.x, 0.3, sa.y)
		_race._physics_process(0.0)
		print("RULES: car driven the wrong side of a slalom cone -> '%s' (expect 'Off course')" % _race.dnf_reason)
		_race.restart()
	# Reach the finish with no gates passed -> "Missed a cone".
	_race.start()
	_race._run_id += 1  # cancel the countdown; drive state by hand
	_race.state = _race.State.RUNNING
	_race._on_finish_crossed(_car)
	print("RULES: off lot=%s, open side passes=%s, closed side=wrong=%s, finish with gates skipped -> '%s' (expect true, true, true, 'Missed a cone')" % [
		off_ok, open_ok, wrong_ok, _race.dnf_reason])


## Results panel after a DNF: title, pizza tips button, and the tips popup.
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
	# Gear menu: opens; Reset restarts the same course and closes the menu.
	var gear: Button = hud.get_node("GearButton")
	var menu: Control = hud.get_node("Menu")
	var menu_before := menu.visible
	gear.pressed.emit()
	var menu_open := menu.visible
	var seed_before: int = _course.course_seed
	hud.get_node("Menu/VBox/ResetButton").pressed.emit()
	print("GEAR MENU: hidden->open=%s, Reset: state=%d same course=%s menu closed=%s (expect true, 0, true, true)" % [
		not menu_before and menu_open, _race.state, _course.course_seed == seed_before, not menu.visible])
