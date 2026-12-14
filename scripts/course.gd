extends Node3D
## Autocross course on a wide open paved lot, built from cone elements.
##
## An element is one standing cone (the turning point you drive around) plus a
## row of pointer cones lying down, tips aimed at the open side you drive
## through. All cones are light rigid bodies that get knocked away; hits are
## penalised by race.gd via the "obstacle" group.
##
## The layout is random: CourseGenerator makes a route from a seed (the same
## seed always gives the same course), and build() turns it into cones, gates
## and a driving line, then checks it with validate() (trying the next seed if
## anything is wrong). Each standing cone is a gate that must be passed, in
## order, on its open side. race.gd asks is_off_course() (car centre outside
## the lot), crosses_wall() (over a sweeper's outside wall) and gate_result()
## each physics step.
##
## Coordinates: Vector2(x, z) on the ground. The car starts at (0, 0) heading
## +Z. The layout is built in _build_layout(), in driving order.

signal finish_crossed(body: Node3D)

## Seeds for the element test courses: a blank lot with one element type
## and nothing else, for working out each element by feel.
const SLALOM_TEST := -1
const GATE_TEST := -2
const SWEEPER_TEST := -3
const LAYDOWN_TEST := -4
const CHICAGO_TEST := -5
const TEST_NAMES := {
	SLALOM_TEST: "Slalom test",
	GATE_TEST: "Gates test",
	SWEEPER_TEST: "Sweeper test",
	LAYDOWN_TEST: "Laydown wall test",
	CHICAGO_TEST: "Chicago box test",
}
## Open road before the first element (to reach top speed), between
## elements, and after the last (m).
const TEST_RUN_IN := 70.0
const TEST_GAP := 50.0
const TEST_RUN_OUT := 60.0

## Which random course to build; 0 = pick a random seed when the scene loads.
@export var course_seed := 0
@export var pointers_per_element := 4
@export var pointer_spacing := 2.7
## Pointer cones count as hits too (autocross rule: any cone hit costs time).
@export var penalize_pointers := true
@export var cone_mass := 1.5
## Cone size (1.0 = half a real cone); kept large so pointer direction reads at speed.
@export var cone_scale := 2.6
## Width of the paved lot; its length is sized to each course.
@export var lot_width := 130.0
## Radius of the driving line through each corner of the zigzag.
@export var corner_radius := 25.0
## A car whose centre crosses a gate line more than this far on the closed
## side of the standing cone has gone the wrong way round it...
@export var wrong_side_margin := 0.5
## ...unless it's further than this from the cone (then it's elsewhere on the
## lot, not at this gate).
@export var gate_reach := 15.0

## The car the course is built for. Its top speed and grip (max_lateral_accel)
## set how tight the driving line may turn, and from that the slalom spacing
## and how much room a leg needs before its first slalom cone.
@export var car_path: NodePath = ^"../Car"
## Speed every part of the course must be drivable at, as a fraction of the
## car's top speed (1 = flat out).
@export var design_speed_fraction := 1.0
## Share of the car's full lock the driving line may need at that speed; the
## rest is left for corrections.
@export var steer_margin := 0.85
## Slalom cones sit this far to the open side of the leg's centre line...
@export var slalom_cone_offset := 0.5
## ...and the driving line swings this far out on that side to pass them.
@export var slalom_line_offset := 3.25
## Gates (lane change, kink, Chicago box, sweepers) are two standing cones
## this far apart (centre to centre); the car must pass between them.
@export var gate_width := 5.6
## Pointer cones lying outside each gate cone, tips aimed into the gate.
@export var gate_pointers := 1
## Narrowest gate (pinch gate, end of a funnel), centre to centre. The car is
## about 1.7 m wide (tyre to tyre).
@export var pinch_width := 5.0
## Closest two consecutive cones on a leg may be, even with no swing between.
@export var min_knot_gap := 8.0
## Longest open stretch between cones, in seconds at top speed; longer gaps
## get gates added.
@export var max_gap_time := 1.2
## A leg flagged "launch" (after a tight turn) opens with a run of up to this
## many seconds at top speed with nothing in it, to accelerate.
@export var launch_run_time := 2.0
## Sweepers: the outside wall sits this far outside the driving line, with
## its cones about this far apart (3 to 9 of them).
@export var sweeper_wall_offset := 3.5
@export var sweeper_wall_spacing := 14.0
## Slaloms: the driving line swings this far either side of the cones...
@export var slalom_swing := 2.25
## ...and at its peaks needs this share of full lock at the speed the car
## has there (more = cones closer together). 0.11 is inside the steering
## dead zone, so the car can hold top speed through it (Dec 13: was 0.25,
## too tight; this spaces cones 1.5x further apart). Swinging in to the
## first cone and back out after the last uses the same gentle curve.
@export var slalom_steer := 0.11
## Most cones in one slalom (the leg filler stops there).
@export var max_slalom_cones := 5
## Single cones that fill leftover room on a leg are spaced for this share
## of full lock at the speed the car has there.
@export var fill_steer := 0.35
## Acceleration (m/s^2) assumed when working out how fast the car is going
## along a leg (a little under the car's real flat-out acceleration).
@export var plan_accel := 12.0
## How far inside the driving line a turn's cones sit.
@export var turn_cone_inset := 3.75

## Worked out from the car in _steering_limits() (metres):
## tightest turn the driving line may make,
var design_radius := 20.0
## closest slalom cones may be (one weave between them),
var min_slalom_gap := 20.0
## and the straight needed to swing out from the centre line to the first
## slalom cone (and back in after the last).
var weave_in := 14.0
var _top_speed := 38.0
## Longest open stretch between cones (m): max_gap_time at top speed.
var max_gap := 45.0
## Open runs at the start of legs (pairs of Vector2: from, to), where a long
## gap is on purpose.
var open_runs: Array = []
## Sweeper outside walls: each a PackedVector2Array of cone positions, in
## order. Crossing one is off course (crosses_wall()).
var walls: Array[PackedVector2Array] = []
## Gaps on legs longer than both max_gap and what their swing needs (should
## stay 0; generator_test checks).
var dead_gaps := 0
## Speed the car is expected to have at the start of the next leg (m/s).
var _leg_speed := 0.0
var _car: Node
var _wheelbase := 1.56

## Key for this course's saved best time (one per seed).
var course_id := ""
## The paved lot: x, z of its corner, then width (x) and length (z).
var lot := Rect2()
## Route corners and per-leg element choices from CourseGenerator.
var route: Array[Vector2] = []
var legs: Array[Dictionary] = []
var corners: Array[Dictionary] = []
## How many of each element and corner type this course ended up with.
var element_counts := {}

## Ideal driving line through the course, in driving order. Used by the
## headless test's autopilot (and later possibly a ghost car).
var racing_line := PackedVector2Array()
## The gates, in driving order. A single standing cone is {cone, open,
## travel} (Vector2s): pass it by crossing the line through the cone, moving
## along `travel`, on the `open` side. A two-cone gate is {cone (its centre),
## open (along the gate line), travel, half (half its width), pair = true}:
## pass between its two cones; going outside either one is a DNF.
var gates: Array[Dictionary] = []

var _cones: Array[RigidBody3D] = []
var _cone_starts: Array[Transform3D] = []
var _cone_mat := _mat(Color(1.0, 0.36, 0.04), 0.5)
var _base_mat := _mat(Color(0.12, 0.12, 0.12), 0.8)
var _band_mat := _mat(Color(0.95, 0.95, 0.95), 0.25)
var _physics_mat := PhysicsMaterial.new()


func _ready() -> void:
	_physics_mat.bounce = 0.2
	if course_seed == 0:
		course_seed = randi_range(1, 99999)
	build(course_seed)


## Builds the course for `seed`. If the layout fails validate(), tries the
## next seeds; course_seed ends up as the seed actually used.
func build(seed: int) -> void:
	_steering_limits()
	if TEST_NAMES.has(seed):
		_clear()
		_build_element_test(_test_elements(seed))
		course_seed = seed
		course_id = (TEST_NAMES[seed] as String).to_lower().replace(" ", "_")
		return
	for attempt in 20:
		var s := seed + attempt
		_clear()
		var gen := CourseGenerator.new()
		gen.length_scale = _top_speed / 22.0
		var layout := gen.generate(s)
		route = layout.route
		legs = layout.legs
		corners = layout.corners
		var finish_z: float = route[route.size() - 1].y
		lot = Rect2(-lot_width / 2.0, -20.0, lot_width, finish_z + 60.0)
		_add_ground_and_lot()
		_build_layout()
		var problems := validate()
		if problems.is_empty():
			course_seed = s
			course_id = "seed_%d" % s
			return
		push_warning("Course seed %d rejected: %s" % [s, ", ".join(problems)])
	push_error("No valid course found near seed %d" % seed)


## Works out design_radius, min_slalom_gap and weave_in from the car.
## At speed v the car's full lock is a turn of radius v^2 / max_lateral_accel
## (or min_turn_radius when slow); the line may use steer_margin of that.
## A slalom line swinging +-A between cones g apart is close to a sine wave,
## whose tightest radius is g^2 / (pi^2 A); swinging out from the centre line
## over a distance d (half a cosine, height A) has tightest radius
## 2 d^2 / (pi^2 A). Setting those equal to design_radius gives the minimums.
func _steering_limits() -> void:
	var speed := 38.0
	var grip := 25.0
	var slowest_radius := 4.0
	var car := get_node_or_null(car_path)
	_car = car
	if car:
		_wheelbase = car._wheelbase
		speed = car.max_speed
		grip = car.max_lateral_accel
		slowest_radius = car.min_turn_radius
	_top_speed = speed
	max_gap = max_gap_time * speed
	var v := speed * design_speed_fraction
	design_radius = maxf(v * v / (grip * steer_margin), slowest_radius / steer_margin)
	min_slalom_gap = PI * sqrt(slalom_line_offset * design_radius)
	weave_in = PI * sqrt(slalom_line_offset * design_radius / 2.0)


## Tightest turn on the driving line: {"radius": metres, "at": Vector2}.
## Measured as the circle through each three consecutive line points.
func tightest_turn() -> Dictionary:
	var best := {"radius": INF, "at": Vector2.ZERO}
	for i in range(1, racing_line.size() - 1):
		var a := racing_line[i - 1]
		var b := racing_line[i]
		var c := racing_line[i + 1]
		var cross := (b - a).cross(c - b)
		if absf(cross) < 1e-6:
			continue
		var r := a.distance_to(b) * b.distance_to(c) * c.distance_to(a) / (2.0 * absf(cross))
		if r < best.radius:
			best = {"radius": r, "at": b}
	return best


## Checks the built course; returns a list of problems (empty = good).
func validate() -> Array[String]:
	var problems: Array[String] = []
	for i in racing_line.size() - 1:
		if crosses_wall(racing_line[i], racing_line[i + 1]):
			problems.append("driving line crosses a sweeper wall")
			break
	var tight := tightest_turn()
	if tight.radius < design_radius * 0.98:
		problems.append("driving line turns tighter (%.1f m) than the car can at speed (%.1f m)" % [tight.radius, design_radius])
	var inner := lot.grow(-5.0)
	for c in _cone_starts:
		var p := Vector2(c.origin.x, c.origin.z)
		if not inner.has_point(p):
			problems.append("cone near lot edge")
			break
		for i in racing_line.size() - 1:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, racing_line[i], racing_line[i + 1])) < 0.9:
				problems.append("cone on the driving line")
				break
	for p in racing_line:
		if not lot.grow(-10.0).has_point(p):
			problems.append("driving line near lot edge")
			break
	# Walk the driving line: every gate crossed in order, none on the wrong side.
	var next := 0
	for i in racing_line.size() - 1:
		for k in 20:
			if next >= gates.size():
				break
			var a := racing_line[i].lerp(racing_line[i + 1], k / 20.0)
			var b := racing_line[i].lerp(racing_line[i + 1], (k + 1) / 20.0)
			var r := gate_result(next, a, b)
			if r == 1:
				next += 1
			elif r == -1:
				problems.append("driving line goes the wrong side of gate %d" % next)
	if next < gates.size():
		problems.append("driving line misses gate %d" % next)
	return problems


## Removes everything built for the previous course.
func _clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	racing_line.clear()
	open_runs.clear()
	walls.clear()
	dead_gaps = 0
	gates.clear()
	element_counts.clear()
	_cones.clear()
	_cone_starts.clear()


func is_off_course(p: Vector2) -> bool:
	return not lot.has_point(p)


## Result of moving from `from` to `to` for gate i: 1 = passed on the open
## side, -1 = went the wrong way round the cone, 0 = hasn't crossed it.
func gate_result(i: int, from: Vector2, to: Vector2) -> int:
	var g: Dictionary = gates[i]
	var before: float = (from - g.cone).dot(g.travel)
	var after: float = (to - g.cone).dot(g.travel)
	# Crossed the gate line going forward. The 1 mm tolerance stops a point
	# lying exactly on the line from slipping between two steps (Vector2 is
	# single precision, so "exactly on" can round either way).
	if before >= 0.001 or after < -0.001 or after <= before:
		return 0
	var side: float = (to - g.cone).dot(g.open)
	if g.get("pair", false):
		var out: float = absf(side) - g.half
		if out <= 0.0:
			return 1
		return -1 if out < gate_reach else 0
	if side >= -wrong_side_margin:
		return 1
	if side > -gate_reach:
		return -1
	return 0


func _build_layout() -> void:
	_add_line(Vector2(0, 1.5), 0, Color(0.68, 0.68, 0.66))
	_line_point(route[0])
	_leg_speed = 0.0
	var leg_start: Vector2 = route[0]
	for i in range(1, route.size() - 1):
		var d1 := (route[i] - route[i - 1]).normalized()
		var d2 := (route[i + 1] - route[i]).normalized()
		if absf(rad_to_deg(d1.angle_to(d2))) < 3.0:
			# Practically straight on: no turn, just a gate where the legs
			# meet so the run-out of one and run-in of the next aren't one
			# long empty stretch.
			_leg(leg_start, route[i], legs[i - 1])
			_add_gate(route[i], Vector2(-d1.y, d1.x), d1)
			leg_start = route[i]
			continue
		leg_start = _corner(i, leg_start)
	var last: Vector2 = route[route.size() - 1]
	_leg(leg_start, last, legs[legs.size() - 1])
	_finish(last, rad_to_deg(atan2(last.x - leg_start.x, last.y - leg_start.y)))


## True for the element test course seeds.
func is_test_course(seed := course_seed) -> bool:
	return TEST_NAMES.has(seed)


## The elements each test course is made of (only that element type).
func _test_elements(seed: int) -> Array[CourseElement]:
	match seed:
		GATE_TEST:
			return [GateElement.new()]
		SWEEPER_TEST:
			return [SweeperElement.new({"side": 1.0}), SweeperElement.new({"side": -1.0})]
		LAYDOWN_TEST:
			return [LaydownWallElement.new()]
		CHICAGO_TEST:
			return [ChicagoBoxElement.new()]
	return [SlalomElement.new()]


## An element test course: a blank lot, a straight run-up, the elements one
## after another (TEST_GAP of straight between), a run-out and the finish.
## Elements may turn, so the lot is sized round the driving line at the end.
func _build_element_test(elements: Array[CourseElement]) -> void:
	_add_line(Vector2(0, 1.5), 0, Color(0.68, 0.68, 0.66))
	_line_point(Vector2.ZERO)
	var pos := Vector2(0, TEST_RUN_IN)
	var dir := Vector2(0, 1)
	for i in elements.size():
		var element := elements[i]
		element.plan(self)
		if i > 0:
			pos += dir * TEST_GAP
		_line_point(pos)
		element.build(self, pos, dir)
		pos = element.end_point(pos, dir)
		dir = element.exit_dir(dir)
		_line_point(pos)
	_count("element test")
	var finish := pos + dir * TEST_RUN_OUT
	_line_point(finish)
	route = [Vector2.ZERO, finish]
	legs = [{}]
	corners = [{}, {}]
	var box := Rect2(Vector2.ZERO, Vector2.ZERO)
	for p in racing_line:
		box = box.expand(p)
	box = box.expand(finish + dir * 60.0)
	lot = box.grow(lot_width / 2.0)
	_add_ground_and_lot()
	_finish(finish, rad_to_deg(atan2(dir.x, dir.y)))


## Car facts for element scripts.

## The car's top speed (m/s).
func top_speed() -> float:
	return _top_speed


## The car's turning radius (m) steering `amount` of full lock at `speed`.
func radius_at(speed: float, amount: float) -> float:
	return _radius_at(speed, amount)


## Marker functions for element scripts (see course_element.gd).

## A standing cone with a row of pointers, passed on the `open` side.
func add_laydown_wall(at: Vector2, open: Vector2, travel: Vector2) -> void:
	_add_element(at, open, travel)


## A standing cone with no pointers, passed on the `open` side; the wrong
## side is off course.
func add_bare_cone(at: Vector2, open: Vector2, travel: Vector2) -> void:
	_add_cone(Transform3D(Basis.IDENTITY, Vector3(at.x, 0, at.y)), true)
	gates.append({"cone": at, "open": open.normalized(), "travel": travel.normalized(), "slalom": true})


## Two standing cones `width` apart across `across`, to pass between.
func add_gate(at: Vector2, across: Vector2, travel: Vector2, width := gate_width) -> void:
	_add_gate(at, across, travel, width)


## Standing cones at `points`, in order; crossing between them is off course.
func add_wall(points: PackedVector2Array) -> void:
	for p in points:
		_add_cone(Transform3D(Basis.IDENTITY, Vector3(p.x, 0, p.y)), true)
	walls.append(points)


## The next point of the driving line.
func add_line_point(p: Vector2) -> void:
	_line_point(p)


## Lays out the leg up to corner i and the corner itself (the type
## corners[i] asks for, if it fits); returns where the next leg starts.
func _corner(i: int, leg_start: Vector2) -> Vector2:
	var prev := route[i - 1]
	var apex := route[i]
	var next := route[i + 1]
	var base := maxf(corner_radius, design_radius)
	var spec: Dictionary = corners[i] if i < corners.size() else {}
	var d1 := (apex - prev).normalized()
	var d2 := (next - apex).normalized()
	var turn := d1.angle_to(d2)
	# Room for the corner: it may start no earlier than the leg does, and
	# use at most 45% of the next leg (the finish straight is kept clear).
	var room_in := leg_start.distance_to(apex) - 2.0
	var room_out := 0.0 if i == route.size() - 2 else apex.distance_to(next) * 0.45
	match spec.get("type", "turn"):
		"sweeper":
			var r: float = base * spec.scale
			var t := r * tan(absf(turn) / 2.0)
			if t <= room_in and t <= room_out:
				var f := _fillet(prev, apex, next, r)
				_leg(leg_start, f.t1, legs[i - 1])
				_sweeper([{"center": f.center, "radius": r, "from_deg": f.from_deg, "to_deg": f.to_deg}], 0)
				_leg_speed = minf(_leg_speed, corner_speed(r))
				_count("sweeper")
				return f.t2
		"decreasing", "increasing":
			# Two arcs, half the turn each: scale x base radius then the base
			# radius (decreasing), or the other way round (increasing).
			# Solve where it must start so it ends on the next leg.
			var r1: float = base * spec.scale
			var r2 := base
			if spec.type == "increasing":
				r2 = r1
				r1 = base
			var a1 := _arc_from(Vector2.ZERO, d1, r1, turn / 2.0)
			var a2 := _arc_from(a1.end, a1.end_dir, r2, turn / 2.0)
			var s: float = d2.cross(a2.end) / d2.cross(d1)
			var t1 := apex - d1 * s
			var t2: Vector2 = t1 + a2.end
			var out: float = (t2 - apex).dot(d2)
			if s > 0.0 and s <= room_in and out >= 0.0 and out <= room_out:
				_leg(leg_start, t1, legs[i - 1])
				var arc1 := _arc_from(t1, d1, r1, turn / 2.0)
				var arc2 := _arc_from(arc1.end, arc1.end_dir, r2, turn / 2.0)
				arc1.radius = r1
				arc2.radius = r2
				# The apex cone goes on the tighter half.
				_sweeper([arc1, arc2], 1 if spec.type == "decreasing" else 0)
				_leg_speed = minf(_leg_speed, corner_speed(base))
				_count(spec.type + " sweeper")
				return t2
	var f := _fillet(prev, apex, next, base)
	_leg(leg_start, f.t1, legs[i - 1])
	_turn(f.center, base, f.from_deg, f.to_deg)
	if absf(rad_to_deg(turn)) >= 15.0:
		_leg_speed = minf(_leg_speed, corner_speed(base))
	_count("turn")
	return f.t2


func _count(type: String) -> void:
	element_counts[type] = element_counts.get(type, 0) + 1


## An arc starting at `p` heading `dir`, of `radius`, turning `angle`
## radians (positive = toward +angle, the same sense as Vector2.angle_to):
## its centre, start/end angles (degrees, from the centre) and end point and
## heading.
func _arc_from(p: Vector2, dir: Vector2, radius: float, angle: float) -> Dictionary:
	var center := p + Vector2(-dir.y, dir.x) * signf(angle) * radius
	var from := rad_to_deg((p - center).angle())
	return {"center": center, "from_deg": from, "to_deg": from + rad_to_deg(angle),
		"end": center + (p - center).rotated(angle), "end_dir": dir.rotated(angle)}


## Rounds the corner at `apex` (between the legs from `prev` and to `next`)
## with an arc of `radius`: returns its centre, start/end angles (degrees,
## measured from centre, 0 = +X, 90 = +Z) and tangent points t1, t2.
func _fillet(prev: Vector2, apex: Vector2, next: Vector2, radius: float) -> Dictionary:
	var d1 := (apex - prev).normalized()
	var d2 := (next - apex).normalized()
	var turn := d1.angle_to(d2)
	var t := radius * tan(absf(turn) / 2.0)
	var t1 := apex - d1 * t
	var center := t1 + Vector2(-d1.y, d1.x) * signf(turn) * radius
	var from := rad_to_deg((t1 - center).angle())
	return {"center": center, "t1": t1, "t2": apex + d2 * t,
		"from_deg": from, "to_deg": from + rad_to_deg(turn)}


## A straight leg from a to b, filled with the elements `spec` asks for.
##
## The driving line is a chain of knots: points along the leg where it is a
## set distance to the side (driver's right = +) and where a cone or gate
## sits. Between knots it swings across along half a cosine, which over a
## distance d with a sideways change h has tightest radius 2 d^2 / (pi^2 h);
## so consecutive knots are at least pi * sqrt(design_radius * h / 2) apart
## (_knot_gap). Parts are laid out in order while they fit (each must leave
## room to swing back to the centre line by the leg's end; one that doesn't
## fit loses cones, down to two, or is skipped), any room left is
## filled with slalom cones, and then every gap is stretched evenly so the
## leg is used end to end.
func _leg(a: Vector2, b: Vector2, spec: Dictionary) -> void:
	var length := a.distance_to(b)
	var fwd := (b - a) / length
	var v0 := _leg_speed
	_leg_speed = _speed_after(v0, length)
	var knots: Array[Dictionary] = []
	var used := 0.0
	var y := 0.0
	for spec_part in spec.get("parts", []):
		# If it doesn't fit, try it with fewer cones (down to two).
		var part: Dictionary = spec_part.duplicate()
		var pk := _part_knots(part, y, used, v0, knots)
		while used + _knots_cost(pk) + _exit_gap(pk, v0, used + _knots_cost(pk)) > length and part.get("count", 0) > ElementLibrary.min_count(part.type):
			part.count -= 1
			pk = _part_knots(part, y, used, v0, knots)
		if used + _knots_cost(pk) + _exit_gap(pk, v0, used + _knots_cost(pk)) > length:
			continue
		knots.append_array(pk)
		_count(part.type)
		used += _knots_cost(pk)
		y = pk[pk.size() - 1].y
	# Fill the room left, one cone at a time while each fits: carry on a
	# slalom that's already going (up to max_slalom_cones), otherwise single
	# turning cones with pointers, spaced for fill_steer of full lock and
	# swinging as wide as fits (slalom_line_offset down to 1 m).
	if spec.has("parts"):
		var filled := false
		while true:
			var pk: Array[Dictionary] = []
			if true:
				var r := _radius_at(_speed_after(v0, used), fill_steer)
				var side := -signf(y) if y != 0.0 else 1.0
				for amp in [slalom_line_offset, 2.5, 1.75, 1.0]:
					var k := {"y": side * amp, "cone": "single", "gap": 1.0, "fill_r": r}
					k.d = _knot_gap(y, k.y, r)
					if used + k.d + _knot_gap(k.y, 0.0, r) <= length:
						pk = [k]
						break
			if pk.is_empty():
				break
			knots.append_array(pk)
			used += _knots_cost(pk)
			y = pk[0].y
			if not filled:
				_count("fill")
				filled = true
	if knots.is_empty() and not spec.has("parts"):
		_line_point(b)  # start and finish straights stay open
		return
	used += _exit_gap(knots, v0, used)
	# Room left over is spread over every gap (at most 20% longer each); the
	# rest, or all of it on a leg flagged "launch", becomes an open run at
	# the start of the leg to accelerate in.
	var spare := length - used
	var run := 0.0
	if spec.get("launch", false):
		run = minf(spare, launch_run_time * _top_speed)
	var stretch := (length - run) / used
	if stretch > 1.2:
		stretch = 1.2
		run = length - used * stretch
	var xs: Array[float] = [0.0]
	var ys: Array[float] = [0.0]
	var x := run
	for k in knots:
		x += k.d * stretch
		xs.append(x)
		ys.append(k.y)
	xs.append(length)
	ys.append(0.0)
	var right := Vector2(-fwd.y, fwd.x)  # driver's right (screen right)
	if run > 0.5:
		open_runs.append([a, a + fwd * xs[1]])
		_count("open run")
	# Cones, in driving order. A gap that's longer than max_gap and more than
	# 25% longer than its swing needs counts as dead space (checked by
	# generator_test).
	for i in xs.size() - 1:
		var d := xs[i + 1] - xs[i]
		var need: float = knots[i].d if i < knots.size() else _exit_gap(knots, v0, used)
		if not (i == 0 and run > 0.5) and d > max_gap and d > need * 1.25:
			dead_gaps += 1
		if i < knots.size():
			_knot_cones(a + fwd * xs[i + 1], fwd, knots[i])
	for i in xs.size() - 1:
		var d := xs[i + 1] - xs[i]
		var n := maxi(1, ceili(d / 2.0))
		for j in range(1, n + 1):
			var t := float(j) / n
			var yy := lerpf(ys[i], ys[i + 1], (1.0 - cos(PI * t)) / 2.0)
			_line_point(a + fwd * (xs[i] + d * t) + right * yy)


## Shortest distance between knots `y0` and `y1` metres off the centre line,
## for a swing that may turn as tight as `radius` (default design_radius).
func _knot_gap(y0: float, y1: float, radius := -1.0) -> float:
	var r := design_radius if radius < 0.0 else radius
	return maxf(PI * sqrt(r * absf(y1 - y0) / 2.0), min_knot_gap)


## Room to swing from the last knot back to the leg's centre line: gently
## (as in a slalom) after a slalom cone, otherwise at design_radius.
## `at` is roughly how far along the leg that knot is.
func _exit_gap(knots: Array[Dictionary], v0: float, at: float) -> float:
	if knots.is_empty():
		return 0.0
	var last: Dictionary = knots[knots.size() - 1]
	if last.has("r"):
		return _knot_gap(last.y, 0.0, last.r)
	return _knot_gap(last.y, 0.0, last.get("fill_r", -1.0))


## Total length a list of knots needs (each knot's "d").
func _knots_cost(knots: Array[Dictionary]) -> float:
	var cost := 0.0
	for k in knots:
		cost += k.d
	return cost


## Distance between slalom cones: the sine wave whose peaks need
## slalom_steer of full lock at top speed.
func slalom_spacing() -> float:
	return PI * sqrt(slalom_swing * _radius_at(_top_speed, slalom_steer))


## Speed (m/s) after accelerating flat out for `dist` metres from `v0`.
func _speed_after(v0: float, dist: float) -> float:
	return minf(_top_speed, sqrt(v0 * v0 + 2.0 * plan_accel * dist))


## Turning radius when steering `amount` of full lock at `speed`.
func _radius_at(speed: float, amount: float) -> float:
	var limit := atan(_wheelbase / maxf(4.0, speed * speed / 25.0))
	if _car:
		limit = _car.steer_limit(speed)
	return _wheelbase / tan(limit * amount)


## The fastest a car can hold a turn of `radius` with the steering slowdown
## (car.turn_slowdown()): the speed whose needed steering lets it keep that
## speed. This is the speed it leaves a corner at if driven well.
func corner_speed(radius: float) -> float:
	if not _car:
		return _top_speed
	var v := _top_speed
	while v > 5.0:
		var need: float = atan(_wheelbase / radius) / _car.steer_limit(v)
		if need <= 1.0 and _car.turn_slowdown(need).speed >= v - 0.01:
			return v
		v -= 0.25
	return v


## The knots for one element `part`, following on from a knot at `y`. Each is
## {y, cone: "single" (a standing cone on the inside of the line) or "pair"
## (a gate centred on the line), gap: spacing factor}.
func _part_knots(part: Dictionary, y: float, x0: float, v0: float, before: Array[Dictionary]) -> Array[Dictionary]:
	var side: float = -signf(y) if y != 0.0 else part.get("side", 1.0)
	var out: Array[Dictionary] = []
	var gap: float = part.get("gap", 1.0)
	match part.type:
		"slalom":
			# Cones in a line down the middle of the leg, all the same
			# distance apart: slalom_spacing() (or the part's own "spacing",
			# in metres). The driving line is a sine wave peaking
			# slalom_swing beside each cone; it swings in to the first and
			# out after the last along the same curve. The first cone has
			# pointers showing the side to enter on.
			var g: float = part.get("spacing", slalom_spacing())
			var r := g * g / (PI * PI * slalom_swing)  # the sine wave's tightest radius
			var prev := y
			for i in part.count:
				var k := {"y": side * slalom_swing, "cone": "slalom", "first": i == 0, "gap": 1.0, "r": r}
				k.d = _knot_gap(prev, k.y, r) if i == 0 else g
				prev = k.y
				out.append(k)
				side = -side
		"offset_slalom":
			# Cones staggered `offset` either side of the centre line.
			var amp: float = part.offset + slalom_line_offset - slalom_cone_offset
			for i in part.count:
				out.append({"y": side * amp, "cone": "single", "gap": gap})
				side = -side
		"lane_change":
			# Like a slalom with a bigger sideways jump each time.
			for i in part.count:
				out.append({"y": side * part.shift, "cone": "single", "gap": gap})
				side = -side
		"chicago_box":
			# Entry and exit gates to one side; between them the line ducks
			# out round a cone on the box's near side.
			var b := slalom_line_offset
			out.append({"y": side * b, "cone": "pair", "gap": gap})
			out.append({"y": -side * b, "cone": "single", "gap": gap})
			out.append({"y": side * b, "cone": "pair", "gap": gap})
		"kink":
			out.append({"y": side * part.shift, "cone": "pair", "gap": 1.0})
		"chicane":
			# A quick jog: swing wide round one cone, then straight back
			# round another just off centre.
			out.append({"y": side * part.shift, "cone": "single", "gap": 1.0})
			out.append({"y": -side * 1.9, "cone": "single", "gap": 1.0})
		"corridor":
			# A straight lined with gates: flat out.
			for i in part.count:
				out.append({"y": side * part.shift, "cone": "pair", "gap": 1.0 if i == 0 else 1.5})
		"pinch":
			out.append({"y": side * part.shift, "cone": "pair", "gap": 1.0, "width": pinch_width})
	var prev_y := y
	for k in out:
		if not k.has("d"):
			k.d = _knot_gap(prev_y, k.y) * k.gap
		prev_y = k.y
	return out


## The cones for knot `k` at `p` on a leg heading `fwd`.
func _knot_cones(p: Vector2, fwd: Vector2, k: Dictionary) -> void:
	var right := Vector2(-fwd.y, fwd.x)
	var on_line: Vector2 = p + right * k.y
	if k.cone == "pair":
		_add_gate(on_line, right, fwd, k.get("width", gate_width))
	elif k.cone == "slalom":
		# On the leg's centre line. Only the first has pointers (showing
		# which side to enter on); going the wrong side of any is off course.
		var open := right * signf(k.y)
		if k.first:
			_add_element(p, open, fwd)
		else:
			_add_cone(Transform3D(Basis.IDENTITY, Vector3(p.x, 0, p.y)), true)
			gates.append({"cone": p, "open": open, "travel": fwd})
		gates[gates.size() - 1].slalom = true
	else:
		var open := right * signf(k.y)
		_add_element(on_line - open * (slalom_line_offset - slalom_cone_offset), open, fwd)


## Adds a point to the racing line, skipping exact repeats (a leg ends where
## the next turn starts).
func _line_point(p: Vector2) -> void:
	if racing_line.is_empty() or racing_line[racing_line.size() - 1].distance_to(p) > 0.01:
		racing_line.append(p)


## A constant-radius turn of the driving line around `center`, from angle
## `from_deg` to `to_deg` (0 = +X, 90 = +Z). Elements sit turn_cone_inset
## inside the line, about every 20° (at least three per turn), opening
## outward. A bend under 15° is too gentle for that and gets one gate instead.
func _turn(center: Vector2, radius: float, from_deg: float, to_deg: float) -> void:
	if absf(to_deg - from_deg) < 15.0:
		var mid := deg_to_rad((from_deg + to_deg) / 2.0)
		var radial := Vector2(cos(mid), sin(mid))
		var sweep := 1.0 if to_deg > from_deg else -1.0
		_add_gate(center + radial * radius, radial, Vector2(-radial.y, radial.x) * sweep)
		_arc_line(center, radius, from_deg, to_deg)
		return
	var sweep := 1.0 if to_deg > from_deg else -1.0
	var steps := maxi(2, roundi(absf(to_deg - from_deg) / 20.0))
	for i in steps + 1:
		var a := deg_to_rad(lerpf(from_deg, to_deg, float(i) / steps))
		var radial := Vector2(cos(a), sin(a))
		var travel := Vector2(-radial.y, radial.x) * sweep
		_add_element(center + radial * (radius - turn_cone_inset), radial, travel)
	var fine := maxi(2, roundi(absf(to_deg - from_deg) / 10.0))
	for i in fine + 1:
		var a := deg_to_rad(lerpf(from_deg, to_deg, float(i) / fine))
		_line_point(center + Vector2(cos(a), sin(a)) * radius)


## A sweeper along one or more arcs of the driving line (each {center,
## radius, from_deg, to_deg}, in order): one standing cone with pointers on
## the inside at the middle of arcs[apex] (the apex; pass outside it), and an
## outside wall of standing cones with no pointers, sweeper_wall_offset
## outside the line. The wall has 3 to 9 cones, more for a longer corner, so
## its length shows how long the corner is. Crossing it is off course.
func _sweeper(arcs: Array, apex: int) -> void:
	var lens: Array[float] = []
	var total := 0.0
	for arc in arcs:
		lens.append(deg_to_rad(absf(arc.to_deg - arc.from_deg)) * arc.radius)
		total += lens[lens.size() - 1]
	var n := clampi(roundi(total / sweeper_wall_spacing) + 1, 3, 9)
	var wall := PackedVector2Array()
	for k in n:
		var s := total * k / (n - 1)
		for j in arcs.size():
			if s <= lens[j] + 0.001 or j == arcs.size() - 1:
				var arc: Dictionary = arcs[j]
				var a := deg_to_rad(lerpf(arc.from_deg, arc.to_deg, clampf(s / lens[j], 0.0, 1.0)))
				wall.append(arc.center + Vector2(cos(a), sin(a)) * (arc.radius + sweeper_wall_offset))
				break
			s -= lens[j]
	for j in arcs.size():
		var arc: Dictionary = arcs[j]
		if j == apex:
			var a := deg_to_rad((arc.from_deg + arc.to_deg) / 2.0)
			var radial := Vector2(cos(a), sin(a))
			var sweep := 1.0 if arc.to_deg > arc.from_deg else -1.0
			_add_element(arc.center + radial * (arc.radius - turn_cone_inset), radial, Vector2(-radial.y, radial.x) * sweep)
		_arc_line(arc.center, arc.radius, arc.from_deg, arc.to_deg)
	for p in wall:
		_add_cone(Transform3D(Basis.IDENTITY, Vector3(p.x, 0, p.y)), true)
	walls.append(wall)


## Racing line points along an arc, about every 10 degrees.
func _arc_line(center: Vector2, radius: float, from_deg: float, to_deg: float) -> void:
	var fine := maxi(2, roundi(absf(to_deg - from_deg) / 10.0))
	for i in fine + 1:
		var a := deg_to_rad(lerpf(from_deg, to_deg, float(i) / fine))
		_line_point(center + Vector2(cos(a), sin(a)) * radius)


## True if moving from `from` to `to` crosses a sweeper's outside wall.
func crosses_wall(from: Vector2, to: Vector2) -> bool:
	for wall in walls:
		for i in wall.size() - 1:
			if Geometry2D.segment_intersects_segment(from, to, wall[i], wall[i + 1]) != null:
				return true
	return false


func _finish(at: Vector2, heading: float) -> void:
	_line_point(at + _dir(heading) * 15.0)
	_add_line(at, heading, Color(0.68, 0.68, 0.66))

	var basis := Basis(Vector3.UP, deg_to_rad(heading))
	var origin := Vector3(at.x, 0, at.y)
	var arch_mat := _mat(Color(0.9, 0.2, 0.2))
	var half := 11.0
	for side in [-half, half]:
		_add_mesh(Vector3(0.6, 5, 0.6), Transform3D(basis, origin + basis * Vector3(side, 2.5, 0)), arch_mat)
	_add_mesh(Vector3(half * 2 + 0.6, 0.8, 0.6), Transform3D(basis, origin + Vector3(0, 5, 0)), arch_mat)

	var area := Area3D.new()
	area.transform = Transform3D(basis, origin + basis * Vector3(0, 2, 1))
	var box := BoxShape3D.new()
	box.size = Vector3(half * 2, 4, 2)
	_add_shape(area, box, Vector3.ZERO)
	area.body_entered.connect(func(body: Node3D) -> void: finish_crossed.emit(body))
	add_child(area)


## Puts every cone back where it started (called on restart).
func reset_cones() -> void:
	for i in _cones.size():
		var cone := _cones[i]
		cone.linear_velocity = Vector3.ZERO
		cone.angular_velocity = Vector3.ZERO
		cone.global_transform = _cone_starts[i]
		cone.reset_physics_interpolation()
		cone.sleeping = true


## One standing cone at `at`, plus pointers lying on the closed side with
## their tips aimed along `open` (a unit vector toward the open side).
## `travel` is the driving direction past it (for the wrong-side check).
func _add_element(at: Vector2, open: Vector2, travel: Vector2) -> void:
	_add_cone(Transform3D(Basis.IDENTITY, Vector3(at.x, 0, at.y)), true)
	gates.append({"cone": at, "open": open, "travel": travel.normalized()})
	var dir := Vector3(open.x, 0, open.y)
	var lying := Basis(dir.cross(Vector3.UP), dir, Vector3.UP)
	var s := cone_scale
	for i in range(1, pointers_per_element + 1):
		var p := at - open * pointer_spacing * i
		# Origin is the cone's base, so shift back half its length to centre it.
		var center := Vector3(p.x, 0.16 * s, p.y) - dir * 0.225 * s
		_add_cone(Transform3D(lying, center), penalize_pointers)


## A gate: two standing cones `width` apart, centred on `at` along
## `across`, for a car moving along `travel`. Each has gate_pointers lying
## outside it, tips aimed into the gate.
func _add_gate(at: Vector2, across: Vector2, travel: Vector2, width := gate_width) -> void:
	var half := width / 2.0
	gates.append({"cone": at, "open": across, "travel": travel.normalized(), "half": half, "pair": true})
	var s := cone_scale
	for side in [-1.0, 1.0]:
		var c: Vector2 = at + across * side * half
		_add_cone(Transform3D(Basis.IDENTITY, Vector3(c.x, 0, c.y)), true)
		var dir: Vector3 = Vector3(-across.x, 0, -across.y) * side  # toward the gap
		var lying := Basis(dir.cross(Vector3.UP), dir, Vector3.UP)
		for i in range(1, gate_pointers + 1):
			var q: Vector2 = c + across * side * pointer_spacing * i
			var center: Vector3 = Vector3(q.x, 0.16 * s, q.y) - dir * 0.225 * s
			_add_cone(Transform3D(lying, center), penalize_pointers)


func _add_cone(xform: Transform3D, penalized: bool) -> void:
	var s := cone_scale
	var height := 0.45 * s
	var base_h := 0.04 * s
	var body := RigidBody3D.new()
	body.transform = xform
	body.mass = cone_mass
	body.physics_material_override = _physics_mat
	body.sleeping = true
	body.add_to_group("cone")
	if penalized:
		body.add_to_group("obstacle")

	var cone_y := base_h + height / 2
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02 * s
	cone.bottom_radius = 0.14 * s
	cone.height = height
	cone.material = _cone_mat
	_add_part(body, cone, Vector3(0, cone_y, 0))

	# White reflective band around the middle of the cone.
	var band := CylinderMesh.new()
	band.top_radius = 0.081 * s
	band.bottom_radius = 0.1 * s
	band.height = 0.07 * s
	band.material = _band_mat
	_add_part(body, band, Vector3(0, base_h + 0.2 * s, 0))

	var base := BoxMesh.new()
	base.size = Vector3(0.32 * s, base_h, 0.32 * s)
	base.material = _base_mat
	_add_part(body, base, Vector3(0, base_h / 2, 0))

	var cone_shape := CylinderShape3D.new()
	cone_shape.radius = 0.1 * s
	cone_shape.height = height
	_add_shape(body, cone_shape, Vector3(0, cone_y, 0))
	var base_shape := BoxShape3D.new()
	base_shape.size = base.size
	_add_shape(body, base_shape, Vector3(0, base_h / 2, 0))

	add_child(body)
	_cones.append(body)
	_cone_starts.append(body.transform)


## Green placeholder ground (scenery comes in Phase 6), the paved lot on top
## with white edge lines, and a low barrier far out so the car can't drive off
## the world.
func _add_ground_and_lot() -> void:
	var c := lot.get_center()
	var ground := Vector2(lot.size.x + 300, lot.size.y + 300)
	var g3 := Vector3(c.x, 0, c.y)
	_make_ground_materials()
	var grass := _grass_mat
	_add_static_box(Vector3(ground.x, 1, ground.y), g3 + Vector3(0, -0.5, 0), grass)
	var edge_mat := _mat(Color(0.7, 0.7, 0.68), 0.9)
	for x in [-ground.x / 2, ground.x / 2]:
		_add_static_box(Vector3(1, 0.6, ground.y), g3 + Vector3(x, 0.3, 0), edge_mat, "barrier")
	for z in [-ground.y / 2, ground.y / 2]:
		_add_static_box(Vector3(ground.x, 0.6, 1), g3 + Vector3(0, 0.3, z), edge_mat, "barrier")

	var paving := _asphalt_mat
	_add_flat(lot, 0.004, paving)
	var white := _mat(Color(0.68, 0.68, 0.66), 0.7)
	var w := 0.4
	_add_flat(Rect2(lot.position.x, lot.position.y, w, lot.size.y), 0.008, white)
	_add_flat(Rect2(lot.end.x - w, lot.position.y, w, lot.size.y), 0.008, white)
	_add_flat(Rect2(lot.position.x, lot.position.y, lot.size.x, w), 0.008, white)
	_add_flat(Rect2(lot.position.x, lot.end.y - w, lot.size.x, w), 0.008, white)


## Asphalt and grass materials, made once and reused for every course. Their
## noise is baked into small seamless tiling textures (generated in the
## engine's C++ on a background thread) so the shaders only read textures.
static var _asphalt_mat: ShaderMaterial
static var _grass_mat: ShaderMaterial


static func _make_ground_materials() -> void:
	if _asphalt_mat:
		return
	var detail := _noise_texture(256, 0.06, 4, 11)
	var patches := _noise_texture(128, 0.03, 3, 23)
	var cracks := _noise_texture(256, 0.012, 3, 37)
	_asphalt_mat = ShaderMaterial.new()
	_asphalt_mat.shader = preload("res://shaders/asphalt.gdshader")
	_asphalt_mat.set_shader_parameter("detail", detail)
	_asphalt_mat.set_shader_parameter("patches", patches)
	_asphalt_mat.set_shader_parameter("cracks", cracks)
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = preload("res://shaders/grass.gdshader")
	_grass_mat.set_shader_parameter("detail", detail)
	_grass_mat.set_shader_parameter("patches", patches)


## Seamless tiling fractal noise, `size` pixels square with mipmaps;
## `frequency` is per pixel (0.03 = features about 33 pixels across).
static func _noise_texture(size: int, frequency: float, octaves: int, seed: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	noise.seed = seed
	var tex := NoiseTexture2D.new()
	tex.width = size
	tex.height = size
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.noise = noise
	return tex


## A flat, collision-free rectangle (x/z) at height y.
func _add_flat(r: Rect2, y: float, mat: Material) -> void:
	var plane := PlaneMesh.new()
	plane.size = r.size
	var m := MeshInstance3D.new()
	m.mesh = plane
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := r.get_center()
	m.position = Vector3(c.x, y, c.y)
	add_child(m)


## A flat painted stripe across the direction of travel (no collision).
func _add_line(at: Vector2, heading: float, color: Color) -> void:
	var basis := Basis(Vector3.UP, deg_to_rad(heading))
	_add_mesh(Vector3(20, 0.02, 1.0), Transform3D(basis, Vector3(at.x, 0.01, at.y)), _mat(color))


func _add_part(body: Node3D, mesh: Mesh, pos: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	body.add_child(m)


func _add_shape(body: Node3D, shape: Shape3D, pos: Vector3) -> void:
	var s := CollisionShape3D.new()
	s.shape = shape
	s.position = pos
	body.add_child(s)


func _add_static_box(size: Vector3, pos: Vector3, mat: Material, group := "") -> void:
	var body := StaticBody3D.new()
	body.position = pos
	if group:
		body.add_to_group(group)
	var box := BoxShape3D.new()
	box.size = size
	_add_shape(body, box, Vector3.ZERO)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	_add_part(body, mesh, Vector3.ZERO)
	add_child(body)


func _add_mesh(size: Vector3, xform: Transform3D, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.transform = xform
	add_child(m)


func _dir(heading_deg: float) -> Vector2:
	var a := deg_to_rad(heading_deg)
	return Vector2(sin(a), cos(a))


func _mat(color: Color, roughness := 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat
