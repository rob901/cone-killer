extends Camera3D
## Follows the car from behind and above. Heading is smoothed so steering
## doesn't whip the view around; look-ahead suits the tall portrait screen.

@export var target_path: NodePath
@export var distance := 6.0
@export var height := 3.5
## How far ahead of the car the camera aims.
@export var look_ahead := 6.0
## Higher = camera swings round to the car's heading faster.
@export var heading_sharpness := 4.0

var _target: Node3D
var _heading := Vector3.BACK


func _ready() -> void:
	_target = get_node(target_path)
	if _target.has_signal("was_reset"):
		_target.was_reset.connect(snap)
	snap()


func snap() -> void:
	_heading = _flat_forward(_target.get_global_transform_interpolated())
	_place(_target.get_global_transform_interpolated().origin)


func _process(delta: float) -> void:
	var t := _target.get_global_transform_interpolated()
	_heading = _heading.lerp(_flat_forward(t), 1.0 - exp(-heading_sharpness * delta)).normalized()
	_place(t.origin)


func _place(car_pos: Vector3) -> void:
	global_position = car_pos - _heading * distance + Vector3.UP * height
	look_at(car_pos + _heading * look_ahead)


func _flat_forward(t: Transform3D) -> Vector3:
	var fwd := t.basis.z
	fwd.y = 0.0
	return fwd.normalized() if fwd.length_squared() > 0.001 else _heading
