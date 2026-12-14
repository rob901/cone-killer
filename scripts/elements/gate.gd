class_name GateElement
extends CourseElement
## Gates: a run of two-cone gates, each shifted `shift` metres off the
## centre line, alternating sides. The driving line is a sine wave through
## the middle of each gate (the gates sit at its peaks), so it's a gentle
## weave: designed for light steering, a fast element. Passing outside a
## gate is off course.
##
## Like the slalom, spacing comes from speed and steering: each peak of the
## line needs `steer` of the car's full lock at `speed`.

## Worked out in _plan() (m).
var spacing := 60.0


func defaults() -> Dictionary:
	return {
		"gates": 4,         # how many gates
		"speed": 0.0,       # design speed, m/s (0 = the car's top speed)
		"steer": 0.4,       # share of full lock each peak needs at that speed
		"shift": 2.5,       # metres each gate's middle sits off the centre line
		"first_side": 1.0,  # +1 = first gate off to the driver's right
	}


## Same sine-wave sum as the slalom: tightest radius g^2 / (pi^2 A).
func _plan() -> void:
	spacing = PI * sqrt(params.shift * design_radius())


func length() -> float:
	return spacing * params.gates


func build(on: Node, start: Vector2, dir: Vector2) -> void:
	var g := spacing
	var right := Vector2(-dir.y, dir.x)
	for i in params.gates:
		var side: float = params.first_side * (1.0 if i % 2 == 0 else -1.0)
		on.add_gate(to_world(start, dir, g * (i + 0.5), side * params.shift), right, dir)
	var steps := ceili(length() / 2.0)
	for i in steps + 1:
		var x := length() * i / steps
		on.add_line_point(to_world(start, dir, x, params.first_side * params.shift * sin(PI * x / g)))
