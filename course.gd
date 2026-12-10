extends Node3D
## Phase 3 test course: a straight walled corridor running along +Z from the
## start (z = 0) to the finish line, with obstacles to weave around.
## Obstacles are in the "obstacle" group (hitting one costs time); side walls
## are in the "barrier" group (no penalty).

signal finish_crossed(body: Node3D)

@export var length := 340.0
@export var width := 14.0
## Each obstacle is Vector3(z, x_center, block_width); all are 1.2 m tall, 2 m deep.
@export var obstacles: Array[Vector3] = [
	Vector3(40, 3, 8), Vector3(70, -3, 8), Vector3(100, 3, 8), Vector3(130, -3, 8),
	Vector3(160, 0, 2), Vector3(175, -4, 2), Vector3(175, 4, 2), Vector3(190, 0, 2),
	Vector3(220, 3, 8), Vector3(250, -3, 8), Vector3(280, 3, 8), Vector3(300, 0, 4),
]

var _obstacle_mats: Array[StandardMaterial3D] = []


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

	_obstacle_mats = [_mat(Color(0.95, 0.75, 0.3)), _mat(Color(0.4, 0.7, 0.9)), _mat(Color(0.6, 0.85, 0.5))]
	for i in obstacles.size():
		var o := obstacles[i]
		_add_box(Vector3(o.z, 1.2, 2), Vector3(o.y, 0.6, o.x), _obstacle_mats[i % 3], "obstacle")

	_add_line(1.5, Color.WHITE)
	_add_finish()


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
