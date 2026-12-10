extends Node3D
## Phase 3 test course: a straight walled corridor running along +Z from the
## start (z = 0) to the finish line, with small boxes to weave around.
## Boxes are light rigid bodies in the "obstacle" group: the car knocks them
## away (and loses time); side walls are solid, in the "barrier" group.

signal finish_crossed(body: Node3D)

@export var length := 340.0
@export var width := 14.0
## Box positions as Vector2(z, x). Rows cover half the corridor so you weave.
@export var boxes: Array[Vector2] = [
	Vector2(40, 1), Vector2(40, 2.5), Vector2(40, 4), Vector2(40, 5.5),
	Vector2(70, -1), Vector2(70, -2.5), Vector2(70, -4), Vector2(70, -5.5),
	Vector2(100, 1), Vector2(100, 2.5), Vector2(100, 4), Vector2(100, 5.5),
	Vector2(130, -1), Vector2(130, -2.5), Vector2(130, -4), Vector2(130, -5.5),
	Vector2(160, 0), Vector2(175, -4), Vector2(175, 4), Vector2(190, 0),
	Vector2(220, 1), Vector2(220, 2.5), Vector2(220, 4), Vector2(220, 5.5),
	Vector2(250, -1), Vector2(250, -2.5), Vector2(250, -4), Vector2(250, -5.5),
	Vector2(280, 1), Vector2(280, 2.5), Vector2(280, 4), Vector2(280, 5.5),
	Vector2(300, -1), Vector2(300, 0), Vector2(300, 1),
]
@export var box_size := 0.9
## Light compared with the 100 kg car, so hits knock boxes away instead of stopping it.
@export var box_mass := 6.0

var _boxes: Array[RigidBody3D] = []
var _box_starts: Array[Transform3D] = []


func _ready() -> void:
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = preload("res://grid.gdshader")
	_add_box(Vector3(width + 80, 1, length + 140), Vector3(0, -0.5, length / 2), floor_mat)

	# Side walls, plus end walls behind the start and after the run-off.
	var wall_mat := _mat(Color(0.55, 0.58, 0.65))
	var wall_start := -10.0
	var wall_end := length + 30.0
	var wall_len := wall_end - wall_start
	var wall_mid := (wall_start + wall_end) / 2
	var half := width / 2 + 0.5
	for x in [-half, half]:
		_add_box(Vector3(1, 1, wall_len), Vector3(x, 0.5, wall_mid), wall_mat, "barrier")
	for z in [wall_start, wall_end]:
		_add_box(Vector3(width + 2, 1, 1), Vector3(0, 0.5, z), wall_mat, "barrier")

	var box_mats := [_mat(Color(0.95, 0.75, 0.3)), _mat(Color(0.4, 0.7, 0.9)), _mat(Color(0.6, 0.85, 0.5))]
	var bounce := PhysicsMaterial.new()
	bounce.bounce = 0.3
	for i in boxes.size():
		_add_loose_box(Vector3(boxes[i].y, box_size / 2, boxes[i].x), box_mats[i % 3], bounce)

	_add_line(1.5, Color.WHITE)
	_add_finish()


## Puts every box back where it started (called on restart).
func reset_boxes() -> void:
	for i in _boxes.size():
		var box := _boxes[i]
		box.linear_velocity = Vector3.ZERO
		box.angular_velocity = Vector3.ZERO
		box.global_transform = _box_starts[i]
		box.reset_physics_interpolation()
		box.sleeping = true


func _add_loose_box(pos: Vector3, mat: Material, physics_mat: PhysicsMaterial) -> void:
	var size := Vector3.ONE * box_size
	var body := RigidBody3D.new()
	body.position = pos
	body.mass = box_mass
	body.physics_material_override = physics_mat
	body.can_sleep = true
	body.sleeping = true
	body.add_to_group("obstacle")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.add_child(_mesh(size, mat))
	add_child(body)
	_boxes.append(body)
	_box_starts.append(body.transform)


func _add_finish() -> void:
	_add_line(length, Color(0.1, 0.1, 0.1))
	var arch_mat := _mat(Color(0.9, 0.2, 0.2))
	var half := width / 2 + 1.5
	for x in [-half, half]:
		_add_mesh(Vector3(0.6, 5, 0.6), Vector3(x, 2.5, length), arch_mat)
	_add_mesh(Vector3(width + 3.6, 0.8, 0.6), Vector3(0, 5, length), arch_mat)

	var area := Area3D.new()
	area.position = Vector3(0, 2, length + 1)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 4, 2)
	shape.shape = box
	area.add_child(shape)
	area.body_entered.connect(func(body: Node3D) -> void: finish_crossed.emit(body))
	add_child(area)


## A flat painted stripe across the corridor (no collision).
func _add_line(z: float, color: Color) -> void:
	_add_mesh(Vector3(width, 0.02, 1.0), Vector3(0, 0.01, z), _mat(color))


func _add_box(size: Vector3, pos: Vector3, mat: Material, group := "") -> void:
	var body := StaticBody3D.new()
	body.position = pos
	if group:
		body.add_to_group(group)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.add_child(_mesh(size, mat))
	add_child(body)


func _add_mesh(size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := _mesh(size, mat)
	m.position = pos
	add_child(m)


func _mesh(size: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	m.mesh = box
	return m


func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat
