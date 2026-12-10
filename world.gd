extends Node3D
## Phase 2 test ground: a big flat floor, boundary walls and scattered boxes.
## Built in code so the scene file stays small; real levels come in Phase 4.

@export var floor_size := 400.0
@export var obstacle_count := 60
@export var obstacle_seed := 7
## No obstacles within this distance of the start.
@export var clear_radius := 25.0


func _ready() -> void:
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = preload("res://grid.gdshader")
	_add_box(Vector3(floor_size, 1.0, floor_size), Vector3(0, -0.5, 0), floor_mat)

	var wall_mat := _color_mat(Color(0.55, 0.58, 0.65))
	var half := floor_size / 2.0
	_add_box(Vector3(floor_size, 2.0, 1.0), Vector3(0, 1.0, half), wall_mat)
	_add_box(Vector3(floor_size, 2.0, 1.0), Vector3(0, 1.0, -half), wall_mat)
	_add_box(Vector3(1.0, 2.0, floor_size), Vector3(half, 1.0, 0), wall_mat)
	_add_box(Vector3(1.0, 2.0, floor_size), Vector3(-half, 1.0, 0), wall_mat)

	var mats := [
		_color_mat(Color(0.95, 0.75, 0.3)),
		_color_mat(Color(0.4, 0.7, 0.9)),
		_color_mat(Color(0.6, 0.85, 0.5)),
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = obstacle_seed
	var placed := 0
	while placed < obstacle_count:
		var pos := Vector3(rng.randf_range(-half + 10, half - 10), 0, rng.randf_range(-half + 10, half - 10))
		if pos.length() < clear_radius:
			continue
		var size := Vector3(rng.randf_range(1.0, 4.0), rng.randf_range(1.0, 3.0), rng.randf_range(1.0, 4.0))
		pos.y = size.y / 2.0
		_add_box(size, pos, mats[placed % mats.size()])
		placed += 1


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	box_mesh.material = mat
	mesh.mesh = box_mesh
	body.add_child(shape)
	body.add_child(mesh)
	add_child(body)


func _color_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat
