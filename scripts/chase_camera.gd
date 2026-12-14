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
## Corner view: the camera turns by the same angle as the car's front wheels,
## showing more of the world on the side the car is turning toward. Capped at
## `turn_view_share` of the screen's width; none when the wheels are straight.
@export var turn_view_share := 0.15
## Higher = the view tracks the wheels more tightly (only smooths frame steps).
@export var turn_view_sharpness := 20.0

var _target: Node3D
var _heading := Vector3.BACK
var _turn_view := 0.0  # radians, positive = left (same sign as wheel steering)


func _ready() -> void:
	_target = get_node(target_path)
	if _target.has_signal("was_reset"):
		_target.was_reset.connect(snap)
	snap()


func snap() -> void:
	_heading = _flat_forward(_target.get_global_transform_interpolated())
	_turn_view = 0.0
	_place(_target.get_global_transform_interpolated().origin)


func _process(delta: float) -> void:
	var t := _target.get_global_transform_interpolated()
	_heading = _heading.lerp(_flat_forward(t), 1.0 - exp(-heading_sharpness * delta)).normalized()
	var wheels: float = _target.get("steering") if _target.get("steering") != null else 0.0
	var cap := turn_view_share * deg_to_rad(_horizontal_fov())
	_turn_view = lerpf(_turn_view, clampf(wheels, -cap, cap), 1.0 - exp(-turn_view_sharpness * delta))
	_place(t.origin)


func _place(car_pos: Vector3) -> void:
	global_position = car_pos - _heading * distance + Vector3.UP * height
	look_at(car_pos + _heading * look_ahead)
	# Turn with the wheels. Positive wheel steering turns left, and so does a
	# positive turn about the up axis, so the signs already match.
	global_rotate(Vector3.UP, _turn_view)


func _horizontal_fov() -> float:
	if keep_aspect == KEEP_WIDTH:
		return fov
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) * aspect))


func _flat_forward(t: Transform3D) -> Vector3:
	var fwd := t.basis.z
	fwd.y = 0.0
	return fwd.normalized() if fwd.length_squared() > 0.001 else _heading
