class_name ChicagoBoxElement
extends CourseElement
## Chicago box: an entry gate off to one side, a laydown-wall cone on the
## centre line to swing round on the other side, then an exit gate back on
## the first side. The driving line is one sine wave (like the slalom's)
## through the middle of both gates, peaking beside the cone.
##
## Spacing comes from speed and steering: each peak needs `steer` of the
## car's full lock at `speed`.

## Worked out in _plan() (m).
var spacing := 50.0


func defaults() -> Dictionary:
	return {
		"speed": 0.0,       # design speed, m/s (0 = the car's top speed)
		"steer": 0.76,      # share of full lock each peak needs at that speed
		"swing": 3.0,       # metres the line swings off the centre line
		"side": 1.0,        # +1 = gates on the driver's right, cone passed left
	}


func _plan() -> void:
	spacing = PI * sqrt(params.swing * design_radius())


func length() -> float:
	return spacing * 3.0


func build(on: Node, start: Vector2, dir: Vector2) -> void:
	var g := spacing
	var right := Vector2(-dir.y, dir.x)
	var b: float = params.side * params.swing
	on.add_gate(to_world(start, dir, g * 0.5, b), right, dir)
	on.add_laydown_wall(to_world(start, dir, g * 1.5, 0.0), -right * params.side, dir)
	on.add_gate(to_world(start, dir, g * 2.5, b), right, dir)
	var steps := ceili(length() / 2.0)
	for i in steps + 1:
		var x := length() * i / steps
		on.add_line_point(to_world(start, dir, x, b * sin(PI * x / g)))
