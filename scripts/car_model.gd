extends Node3D
## Visual model of the car: a small two-seat roadster (long low bonnet,
## cockpit set back, short rear deck, rounded wheel arches), built in code
## when the car loads. Looks only: collisions stay the simple shapes in
## car.tscn, so handling and cone hits are unchanged.
##
## The body is a loft: a cross-section ring computed at stations along the
## car (z, +Z = forward; ground at y = 0; wheels at z = +-0.6, centre
## y = 0.21, x = +-0.55) and joined into one smooth shell. Vertex colours mark
## paint, the dark cockpit and the dark underside/wheel wells.

@export var paint := Color(0.72, 0.08, 0.07)

const FRONT := 1.02
const REAR := -0.98
const AXLE := 0.6
const WHEEL_Y := 0.21
const ARCH_R := 0.28
const COCKPIT := Vector2(-0.5, 0.02)  # z range of the open cockpit
const DARK := Color(0.05, 0.05, 0.055)
const UNDER := Color(0.09, 0.09, 0.09)


func _ready() -> void:
	_add_body()
	_add_windscreen()
	_add_details()
	_add_rims()


# --- Body shape along the car (all heights in metres) ---

func _bump(z: float, centre: float, width: float) -> float:
	var t := clampf(1.0 - absf(z - centre) / width, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _half_width(z: float) -> float:
	var w := 0.62
	w += 0.04 * (_bump(z, AXLE, 0.38) + _bump(z, -AXLE, 0.38))  # fender flares
	if z > 0.75:
		w = lerpf(w, 0.47, pow((z - 0.75) / (FRONT - 0.75), 2.0))  # rounded nose
	if z < -0.8:
		w = lerpf(w, 0.57, pow((-0.8 - z) / (-0.8 - REAR), 2.0))
	return w


func _shoulder(z: float) -> float:
	var y: float
	if z > 0.15:
		y = lerpf(0.52, 0.37, smoothstep(0.15, FRONT, z))  # bonnet slopes to the nose
	elif z > -0.5:
		y = 0.52
	else:
		y = lerpf(0.55, 0.50, smoothstep(-0.75, REAR, z))  # rear deck, rounded tail
		y = lerpf(0.52, y, smoothstep(-0.5, -0.56, z))
	return y + 0.05 * (_bump(z, AXLE, 0.34) + _bump(z, -AXLE, 0.34))  # fender tops


func _arch_bottom(z: float) -> float:
	var y := 0.13
	for c in [AXLE, -AXLE]:
		var dz: float = z - c
		if absf(dz) < ARCH_R:
			y = maxf(y, WHEEL_Y + sqrt(ARCH_R * ARCH_R - dz * dz))
	if z > 0.85:
		y = lerpf(y, 0.2, (z - 0.85) / (FRONT - 0.85))
	if z < -0.85:
		y = lerpf(y, 0.24, (-0.85 - z) / (-0.85 - REAR))
	return y


func _cockpit_depth(z: float) -> float:
	return 0.17 * smoothstep(COCKPIT.x, COCKPIT.x + 0.03, z) * (1.0 - smoothstep(COCKPIT.y - 0.03, COCKPIT.y, z))


## Right half of the cross-section at z, from bottom centre round to top
## centre: [position (x, y), colour].
func _half_ring(z: float) -> Array:
	var w := _half_width(z)
	var s := _shoulder(z)
	var arch := _arch_bottom(z)
	var d := _cockpit_depth(z)
	var bottom := 0.12 if absf(z) < 0.85 else arch
	var inside := DARK if d > 0.01 else paint
	return [
		[Vector2(0.0, bottom), UNDER],
		[Vector2(0.4, bottom), UNDER],
		[Vector2(w - 0.03, arch), UNDER],
		[Vector2(w, arch + 0.04), paint],
		[Vector2(w + 0.005, s - 0.08), paint],
		[Vector2(w - 0.025, s), paint],
		[Vector2(w - 0.1, s + 0.012), paint],
		[Vector2(w - 0.14, s + 0.014), paint],
		[Vector2(w - 0.16, s + 0.014 - d), inside],
		[Vector2(0.0, s + 0.022 - d), inside],
	]


## Full closed ring: right half, then the left half mirrored back round.
func _ring(z: float) -> Array:
	var half := _half_ring(z)
	var ring := half.duplicate()
	for i in range(half.size() - 2, 0, -1):
		var p: Vector2 = half[i][0]
		ring.append([Vector2(-p.x, p.y), half[i][1]])
	return ring


func _add_body() -> void:
	var zs: Array[float] = []
	var steps := 60
	for i in steps + 1:
		zs.append(lerpf(REAR, FRONT, float(i) / steps))
	# Extra stations so the cockpit's front and back walls stay crisp.
	for z in [COCKPIT.x + 0.005, COCKPIT.x + 0.025, COCKPIT.y - 0.025, COCKPIT.y - 0.005]:
		zs.append(z)
	zs.sort()
	var rings: Array = []
	for z in zs:
		rings.append(_ring(z))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = rings[0].size()
	for k in zs.size() - 1:
		for i in n:
			var j := (i + 1) % n
			var a := _vert(rings[k][i], zs[k])
			var b := _vert(rings[k][j], zs[k])
			var c := _vert(rings[k + 1][i], zs[k + 1])
			var d := _vert(rings[k + 1][j], zs[k + 1])
			_tri(st, a, c, b)
			_tri(st, b, c, d)
	# Close the nose and tail.
	_cap(st, rings[0], zs[0], false)
	_cap(st, rings[rings.size() - 1], zs[zs.size() - 1], true)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.45
	mat.metallic = 0.15
	_mesh(st.commit(), mat)


func _vert(p: Array, z: float) -> Array:
	return [Vector3(p[0].x, p[0].y, z), p[1]]


func _tri(st: SurfaceTool, a: Array, b: Array, c: Array) -> void:
	for v in [a, b, c]:
		st.set_color(v[1])
		st.add_vertex(v[0])


func _cap(st: SurfaceTool, ring: Array, z: float, front: bool) -> void:
	var centre := Vector2.ZERO
	for p in ring:
		centre += p[0]
	centre /= ring.size()
	var mid := [Vector3(centre.x, centre.y, z), paint]
	for i in ring.size():
		var a := _vert(ring[i], z)
		var b := _vert(ring[(i + 1) % ring.size()], z)
		if front:
			_tri(st, mid, a, b)
		else:
			_tri(st, mid, b, a)


# --- Windscreen, seats, roll hoops, lights, mirrors, exhaust ---

func _add_windscreen() -> void:
	var frame := _mat(Color(0.04, 0.04, 0.045), 0.5)
	var glass := _mat(Color(0.12, 0.16, 0.2, 0.55), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.4
	# Raked back about 55 degrees from vertical, from the cowl.
	var base := Vector3(0, 0.535, 0.06)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-55.0))
	var height := 0.34
	var center := base + tilt * Vector3(0, height / 2.0, 0)
	_box(Vector3(1.0, height, 0.012), Transform3D(tilt, center), glass)
	for x in [-0.505, 0.505]:
		_box(Vector3(0.03, height, 0.03), Transform3D(tilt, center + Vector3(x, 0, 0)), frame)
	_box(Vector3(1.04, 0.03, 0.03), Transform3D(tilt, base + tilt * Vector3(0, height, 0)), frame)


func _add_details() -> void:
	var dark := _mat(Color(0.05, 0.05, 0.055), 0.8)
	var seat := _mat(Color(0.1, 0.09, 0.085), 0.9)
	var chrome := _mat(Color(0.8, 0.8, 0.82), 0.25)
	chrome.metallic = 1.0
	var lens := _mat(Color(0.85, 0.87, 0.9), 0.1)
	lens.metallic = 0.3
	var tail := _mat(Color(0.75, 0.04, 0.03), 0.3)
	tail.emission_enabled = true
	tail.emission = Color(0.5, 0.02, 0.01)

	for x in [-0.24, 0.24]:
		# Seat back leaning rearward, headrest, and a roll hoop behind it.
		var lean := Basis(Vector3.RIGHT, deg_to_rad(15.0))
		_box(Vector3(0.34, 0.3, 0.08), Transform3D(lean, Vector3(x, 0.47, -0.4)), seat)
		_box(Vector3(0.2, 0.12, 0.07), Transform3D(lean, Vector3(x, 0.66, -0.44)), seat)
		_box(Vector3(0.36, 0.035, 0.035), Transform3D(Basis(), Vector3(x, 0.71, -0.5)), dark)
		for side in [-0.165, 0.165]:
			_box(Vector3(0.035, 0.18, 0.035), Transform3D(Basis(), Vector3(x + side, 0.62, -0.5)), dark)
		# Headlights: wide teardrop lamps on the nose corners.
		var hz := 0.86
		var hl := Basis(Vector3.UP, deg_to_rad(18.0 * signf(x))) * Basis(Vector3.RIGHT, deg_to_rad(12.0))
		_box(Vector3(0.17, 0.03, 0.1), Transform3D(hl, Vector3(x * 1.35, _shoulder(hz) + 0.012, hz)), lens)
		# Tail lights.
		_box(Vector3(0.2, 0.07, 0.02), Transform3D(Basis(), Vector3(x * 1.6, 0.44, REAR - 0.005)), tail)
		# Door mirrors.
		_box(Vector3(0.08, 0.055, 0.04), Transform3D(Basis(), Vector3(signf(x) * 0.62, 0.58, 0.04)), dark)
		_box(Vector3(0.05, 0.03, 0.02), Transform3D(Basis(), Vector3(signf(x) * 0.585, 0.55, 0.04)), dark)
	# Grille mouth and number-plate recess at the front; exhausts at the back.
	_box(Vector3(0.44, 0.08, 0.04), Transform3D(Basis(), Vector3(0, 0.26, FRONT - 0.03)), dark)
	_box(Vector3(0.3, 0.09, 0.02), Transform3D(Basis(), Vector3(0, 0.33, REAR - 0.005)), dark)
	var pipe := CylinderMesh.new()
	pipe.top_radius = 0.025
	pipe.bottom_radius = 0.025
	pipe.height = 0.08
	pipe.material = chrome
	for x in [-0.36, -0.29]:
		_mesh_at(pipe, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(x, 0.17, REAR - 0.02)))


## Alloy rims on each wheel, inside the existing tyre meshes.
func _add_rims() -> void:
	var alloy := _mat(Color(0.62, 0.63, 0.65), 0.35)
	alloy.metallic = 0.9
	var rim := CylinderMesh.new()
	rim.top_radius = 0.16
	rim.bottom_radius = 0.16
	rim.height = 0.205
	rim.radial_segments = 24
	rim.material = alloy
	var hub := CylinderMesh.new()
	hub.top_radius = 0.05
	hub.bottom_radius = 0.05
	hub.height = 0.215
	hub.material = _mat(Color(0.15, 0.15, 0.16), 0.5)
	for wheel in get_parent().get_children():
		if wheel is VehicleWheel3D:
			var tyre := wheel.get_node("Mesh") as MeshInstance3D
			for m in [rim, hub]:
				var mi := MeshInstance3D.new()
				mi.mesh = m
				mi.transform = tyre.transform
				wheel.add_child(mi)


# --- Helpers ---

func _mat(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _mesh(mesh: Mesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)


func _mesh_at(mesh: Mesh, xform: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xform
	add_child(mi)


func _box(size: Vector3, xform: Transform3D, mat: Material) -> void:
	var b := BoxMesh.new()
	b.size = size
	b.material = mat
	_mesh_at(b, xform)
