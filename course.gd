extends Node3D
## Autocross test course on open tarmac. The course runs along +Z from the
## start line (z = 0) to the finish line.
##
## Each course element is one standing cone (the turning point you drive
## around) plus a row of pointer cones lying down, tips aimed at the open side
## you should drive through. All cones are light rigid bodies that get knocked
## away; hits are penalised by race.gd via the "obstacle" group.

signal finish_crossed(body: Node3D)

@export var length := 340.0
## Each element is Vector3(z, standing_cone_x, open_side) where open_side is
## -1 (open toward -X, which is screen-right) or +1 (toward +X, screen-left).
@export var elements: Array[Vector3] = [
	Vector3(40, -1, -1), Vector3(70, 1, 1), Vector3(100, -1, -1), Vector3(130, 1, 1),
	Vector3(160, -1, -1), Vector3(190, 1, 1), Vector3(220, -1, -1), Vector3(250, 1, 1),
	Vector3(280, -1, -1), Vector3(310, 1, 1),
]
@export var pointers_per_element := 4
@export var pointer_spacing := 1.5
## Pointer cones count as hits too (autocross rule: any cone hit costs time).
@export var penalize_pointers := true
@export var cone_mass := 1.5
## Size of the tarmac area.
@export var tarmac_size := Vector2(500, 600)

const CONE_HEIGHT := 0.45
const CONE_RADIUS := 0.14
const BASE_SIZE := 0.32
const BASE_HEIGHT := 0.04

var _cones: Array[RigidBody3D] = []
var _cone_starts: Array[Transform3D] = []
var _cone_mat := _mat(Color(1.0, 0.42, 0.05))
var _base_mat := _mat(Color(0.75, 0.3, 0.05))
var _band_mat := _mat(Color(0.95, 0.95, 0.95))
var _physics_mat := PhysicsMaterial.new()


func _ready() -> void:
	_physics_mat.bounce = 0.2
	var center_z := length / 2

	var tarmac := ShaderMaterial.new()
	tarmac.shader = preload("res://grid.gdshader")
	tarmac.set_shader_parameter("base_color", Color(0.29, 0.3, 0.31))
	tarmac.set_shader_parameter("line_color", Color(0.34, 0.35, 0.36))
	tarmac.set_shader_parameter("cell_size", 10.0)
	_add_static_box(Vector3(tarmac_size.x, 1, tarmac_size.y), Vector3(0, -0.5, center_z), tarmac)

	# Low barrier at the far edge of the tarmac so the car can't drive off the world.
	var edge_mat := _mat(Color(0.75, 0.75, 0.7))
	var hx := tarmac_size.x / 2
	var hz := tarmac_size.y / 2
	for x in [-hx, hx]:
		_add_static_box(Vector3(1, 0.6, tarmac_size.y), Vector3(x, 0.3, center_z), edge_mat, "barrier")
	for z in [center_z - hz, center_z + hz]:
		_add_static_box(Vector3(tarmac_size.x, 0.6, 1), Vector3(0, 0.3, z), edge_mat, "barrier")

	for e in elements:
		_add_element(e.x, e.y, signf(e.z))

	_add_line(1.5, Color.WHITE)
	_add_finish()


## Puts every cone back where it started (called on restart).
func reset_cones() -> void:
	for i in _cones.size():
		var cone := _cones[i]
		cone.linear_velocity = Vector3.ZERO
		cone.angular_velocity = Vector3.ZERO
		cone.global_transform = _cone_starts[i]
		cone.reset_physics_interpolation()
		cone.sleeping = true


func _add_element(z: float, cone_x: float, open_side: float) -> void:
	_add_cone(Transform3D(Basis.IDENTITY, Vector3(cone_x, 0, z)), true)
	# Pointers extend away from the open side; each lies with its tip toward it.
	var dir := Vector3(open_side, 0, 0)
	var lying := Basis(dir.cross(Vector3.UP), dir, Vector3.UP)
	for i in range(1, pointers_per_element + 1):
		var center := Vector3(cone_x - open_side * pointer_spacing * i, BASE_SIZE / 2, z)
		# Origin is the cone's base, so shift back half its length to centre it.
		_add_cone(Transform3D(lying, center - dir * CONE_HEIGHT / 2), penalize_pointers)


func _add_cone(xform: Transform3D, penalized: bool) -> void:
	var body := RigidBody3D.new()
	body.transform = xform
	body.mass = cone_mass
	body.physics_material_override = _physics_mat
	body.sleeping = true
	body.add_to_group("cone")
	if penalized:
		body.add_to_group("obstacle")

	var cone_y := BASE_HEIGHT + CONE_HEIGHT / 2
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = CONE_RADIUS
	cone.height = CONE_HEIGHT
	cone.material = _cone_mat
	_add_part(body, cone, Vector3(0, cone_y, 0))

	# White reflective band around the middle of the cone.
	var band := CylinderMesh.new()
	band.top_radius = 0.081
	band.bottom_radius = 0.1
	band.height = 0.07
	band.material = _band_mat
	_add_part(body, band, Vector3(0, BASE_HEIGHT + 0.2, 0))

	var base := BoxMesh.new()
	base.size = Vector3(BASE_SIZE, BASE_HEIGHT, BASE_SIZE)
	base.material = _base_mat
	_add_part(body, base, Vector3(0, BASE_HEIGHT / 2, 0))

	var cone_shape := CylinderShape3D.new()
	cone_shape.radius = 0.1
	cone_shape.height = CONE_HEIGHT
	_add_shape(body, cone_shape, Vector3(0, cone_y, 0))
	var base_shape := BoxShape3D.new()
	base_shape.size = base.size
	_add_shape(body, base_shape, Vector3(0, BASE_HEIGHT / 2, 0))

	add_child(body)
	_cones.append(body)
	_cone_starts.append(body.transform)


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


func _add_finish() -> void:
	_add_line(length, Color(0.95, 0.95, 0.95))
	var arch_mat := _mat(Color(0.9, 0.2, 0.2))
	var half := 11.0
	for x in [-half, half]:
		_add_mesh(Vector3(0.6, 5, 0.6), Vector3(x, 2.5, length), arch_mat)
	_add_mesh(Vector3(half * 2 + 0.6, 0.8, 0.6), Vector3(0, 5, length), arch_mat)

	var area := Area3D.new()
	area.position = Vector3(0, 2, length + 1)
	var box := BoxShape3D.new()
	box.size = Vector3(half * 2, 4, 2)
	_add_shape(area, box, Vector3.ZERO)
	area.body_entered.connect(func(body: Node3D) -> void: finish_crossed.emit(body))
	add_child(area)


## A flat painted stripe across the course (no collision).
func _add_line(z: float, color: Color) -> void:
	_add_mesh(Vector3(20, 0.02, 1.0), Vector3(0, 0.01, z), _mat(color))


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


func _add_mesh(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	add_child(m)


func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat
