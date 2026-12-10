extends MeshInstance3D

## Degrees per second. Proves the game loop is running on the phone.
@export var speed_degrees := 45.0


func _process(delta: float) -> void:
	rotate_y(deg_to_rad(speed_degrees) * delta)
