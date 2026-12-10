extends Node3D
## Phase 4 autocross course, built from cone elements on a paved strip.
##
## The paved strip (white edge lines) is the designated driving space; outside
## it is placeholder ground for later scenery. Leaving the strip, or passing a
## standing cone on its closed side, is a DNF (race.gd asks is_off_course()
## and crossed_wrong_side()).
##
## An element is one standing cone (the turning point you drive around) plus a
## row of pointer cones lying down, tips aimed at the open side you drive
## through. All cones are light rigid bodies that get knocked away; hits are
## penalised by race.gd via the "obstacle" group.
##
## Coordinates: Vector2(x, z) on the ground. Headings/directions are in degrees,
## 0 = +Z (the car's starting direction), 90 = +X, -90 = -X, 180 = -Z.
## The layout is built in _build_layout(), in the order it is driven.

signal finish_crossed(body: Node3D)

## Key for this course's saved best time.
@export var course_id := "course_1"

@export var pointers_per_element := 4
@export var pointer_spacing := 1.5
## Pointer cones count as hits too (autocross rule: any cone hit costs time).
@export var penalize_pointers := true
@export var cone_mass := 1.5
## 1.0 = half real-cone size, matching the half-scale car.
@export var cone_scale := 1.4
## Half the width of the paved strip, measured from the course centre line.
@export var surface_half_width := 10.0
## A car whose centre crosses a gate line more than this far on the closed
## side of the standing cone has gone the wrong way round it.
@export var wrong_side_margin := 0.5
@export var ground_center := Vector2(0, 170)
@export var ground_size := Vector2(500, 600)

## Ideal driving line through the course, in driving order. Used by the
## headless test's autopilot (and later possibly a ghost car).
var racing_line := PackedVector2Array()
## Centre line of the paved strip, in driving order.
var centre_line := PackedVector2Array()
## One gate per standing cone: {cone, open, travel} (Vector2s). The car must
## cross the line through the cone on the `open` side, moving along `travel`.
var gates: Array[Dictionary] = []

var _cones: Array[RigidBody3D] = []
var _cone_starts: Array[Transform3D] = []
var _cone_mat := _mat(Color(1.0, 0.42, 0.05))
var _base_mat := _mat(Color(0.75, 0.3, 0.05))
var _band_mat := _mat(Color(0.95, 0.95, 0.95))
var _physics_mat := PhysicsMaterial.new()


func _ready() -> void:
	_physics_mat.bounce = 0.2
	_add_ground()
	_build_layout()
	_add_surface()


## Distance from `p` to the nearest point on the course centre line.
func distance_from_centre(p: Vector2) -> float:
	var best := INF
	for i in centre_line.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, centre_line[i], centre_line[i + 1])))
	return best


func is_off_course(p: Vector2) -> bool:
	return distance_from_centre(p) > surface_half_width


## True if moving from `from` to `to` crossed a gate on the wrong side of its
## standing cone (going the wrong way round it).
func crossed_wrong_side(from: Vector2, to: Vector2) -> bool:
	for g in gates:
		var before: float = (from - g.cone).dot(g.travel)
		var after: float = (to - g.cone).dot(g.travel)
		if before < 0.0 and after >= 0.0:
			var side: float = (to - g.cone).dot(g.open)
			if absf(side) < surface_half_width + 2.0 and side < -wrong_side_margin:
				return true
	return false


func _build_layout() -> void:
	_add_line(Vector2(0, 1.5), 0, Color.WHITE)
	racing_line.append(Vector2(0, 0))
	centre_line.append(Vector2(0, -15))

	# 1. Start straight heading +Z, slalom.
	_slalom(Vector2(0, 40), 0, 4, 30)
	_straight_point(Vector2(0, 160))
	# 2. 90° right, onto heading -X.
	_turn(Vector2(-25, 170), 25, 0, 90)
	# 3. Straight heading -X, slalom.
	_slalom(Vector2(-55, 195), -90, 3, 25)
	# 4. 90° left, onto heading +Z.
	_turn(Vector2(-130, 220), 25, 270, 180)
	# 5. Straight heading +Z, slalom.
	_slalom(Vector2(-155, 245), 0, 2, 30)
	# 6. 90° left, onto heading +X.
	_turn(Vector2(-130, 300), 25, 180, 90)
	# 7. Long straight heading +X, slalom.
	_slalom(Vector2(-100, 325), 90, 4, 30)
	_straight_point(Vector2(30, 325))
	# 8. 90° left, onto heading -Z.
	_turn(Vector2(40, 300), 25, 90, 0)
	# 9. Final straight heading -Z, slalom, finish.
	_slalom(Vector2(65, 270), 180, 2, 30)
	_finish(Vector2(65, 200), 180)


## Elements alternating either side of a straight line: `count` elements from
## `first`, `gap` metres apart, along `heading`. The first one opens to the
## right of the direction of travel.
## A point on a straight section: on both the racing line and the centre line.
func _straight_point(p: Vector2) -> void:
	racing_line.append(p)
	centre_line.append(p)


func _slalom(first: Vector2, heading: float, count: int, gap: float) -> void:
	var fwd := _dir(heading)
	var right := Vector2(-fwd.y, fwd.x)  # driver's right (screen right)
	for i in count:
		var open := right if i % 2 == 0 else -right
		var at := first + fwd * gap * i
		# Standing cone 1 m to the open side, so its pointers cross the centre
		# line and you have to weave.
		_add_element(at + open, open, fwd)
		racing_line.append(at + open * 3.5)
		centre_line.append(at)


## A constant-radius turn of the driving line around `center`, from angle
## `from_deg` to `to_deg` (angles of the offset from centre, in the x/z plane,
## 0 = +X, 90 = +Z). Elements sit 3 m inside the line, opening outward.
func _turn(center: Vector2, radius: float, from_deg: float, to_deg: float) -> void:
	var sweep := 1.0 if to_deg > from_deg else -1.0
	var steps := maxi(2, roundi(absf(to_deg - from_deg) / 45.0))
	for i in steps + 1:
		var a := deg_to_rad(lerpf(from_deg, to_deg, float(i) / steps))
		var radial := Vector2(cos(a), sin(a))
		var travel := Vector2(-radial.y, radial.x) * sweep
		_add_element(center + radial * (radius - 3.0), radial, travel)
		racing_line.append(center + radial * radius)
	# Centre line of the paved strip: 2 m inside the driving line, every 10°.
	var fine := maxi(2, roundi(absf(to_deg - from_deg) / 10.0))
	for i in fine + 1:
		var a := deg_to_rad(lerpf(from_deg, to_deg, float(i) / fine))
		centre_line.append(center + Vector2(cos(a), sin(a)) * (radius - 2.0))


func _finish(at: Vector2, heading: float) -> void:
	racing_line.append(at)
	racing_line.append(at + _dir(heading) * 15.0)
	centre_line.append(at)
	centre_line.append(at + _dir(heading) * 40.0)  # run-off after the finish
	_add_line(at, heading, Color(0.95, 0.95, 0.95))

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


## Placeholder ground outside the course (scenery comes in Phase 6), with a
## low barrier at the far edge so the car can't drive off the world.
func _add_ground() -> void:
	var c := Vector3(ground_center.x, 0, ground_center.y)
	_add_static_box(Vector3(ground_size.x, 1, ground_size.y), c + Vector3(0, -0.5, 0), _mat(Color(0.47, 0.56, 0.4)))
	var edge_mat := _mat(Color(0.75, 0.75, 0.7))
	var hx := ground_size.x / 2
	var hz := ground_size.y / 2
	for x in [-hx, hx]:
		_add_static_box(Vector3(1, 0.6, ground_size.y), c + Vector3(x, 0.3, 0), edge_mat, "barrier")
	for z in [-hz, hz]:
		_add_static_box(Vector3(ground_size.x, 0.6, 1), c + Vector3(0, 0.3, z), edge_mat, "barrier")


## The paved strip along the centre line, plus white edge lines. Visual only:
## it sits a few mm above the ground, which provides the collision.
func _add_surface() -> void:
	var paving := ShaderMaterial.new()
	paving.shader = preload("res://grid.gdshader")
	paving.set_shader_parameter("base_color", Color(0.62, 0.63, 0.62))
	paving.set_shader_parameter("line_color", Color(0.56, 0.57, 0.56))
	paving.set_shader_parameter("cell_size", 10.0)
	_add_strip(-surface_half_width, surface_half_width, 0.004, paving)
	var white := _mat(Color(0.95, 0.95, 0.95))
	_add_strip(-surface_half_width, -surface_half_width + 0.3, 0.008, white)
	_add_strip(surface_half_width - 0.3, surface_half_width, 0.008, white)


## A flat ribbon following the centre line, between sideways offsets `a` and
## `b` from it (metres; the sign picks the side), at height `y`.
func _add_strip(a: float, b: float, y: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var prev_a := Vector3.ZERO
	var prev_b := Vector3.ZERO
	for i in centre_line.size():
		var n := _miter(i)
		var pa := Vector3(centre_line[i].x + n.x * a, y, centre_line[i].y + n.y * a)
		var pb := Vector3(centre_line[i].x + n.x * b, y, centre_line[i].y + n.y * b)
		if i > 0:
			for v in [prev_a, pa, prev_b, prev_b, pa, pb]:
				st.add_vertex(v)
		prev_a = pa
		prev_b = pb
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


## Sideways offset direction at centre-line point i, lengthened at corners so
## the strip keeps its width through bends.
func _miter(i: int) -> Vector2:
	var line := centre_line
	var d_in := (line[i] - line[i - 1]).normalized() if i > 0 else (line[1] - line[0]).normalized()
	var d_out := (line[i + 1] - line[i]).normalized() if i < line.size() - 1 else d_in
	var n_in := Vector2(-d_in.y, d_in.x)
	var n_out := Vector2(-d_out.y, d_out.x)
	var n := (n_in + n_out).normalized()
	return n / maxf(n.dot(n_out), 0.5)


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


func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat
