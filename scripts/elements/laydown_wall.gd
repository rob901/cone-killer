class_name LaydownWallElement
extends CourseElement
## Laydown walls: a standing cone with a row of pointers lying across the
## closed side. The driving line comes in on the cone's line, swings
## `swing` metres out round it on the open side and comes back: one bump,
## y = swing * (1 - cos(2 pi x / L)) / 2, with the cone at its peak. The
## element is `walls` of these with `gap` metres of straight between,
## alternating sides. The wrong side of a wall is off course.
##
## Spacing comes from speed and steering: the bump's tightest bends need
## `steer` of the car's full lock at `speed`.

## Length of one bump (m), worked out in _plan().
var bump := 70.0


func defaults() -> Dictionary:
	return {
		"walls": 3,         # how many walls
		"speed": 0.0,       # design speed, m/s (0 = the car's top speed)
		"steer": 0.6,       # share of full lock the bends need at that speed
		"swing": 3.0,       # metres the line passes beside each cone
		"gap": 40.0,        # straight between walls (m)
		"first_side": 1.0,  # +1 = pass the first wall on the driver's right
	}


## The bump's tightest radius (at its peak and both ends) is L^2 / (2 pi^2 A);
## set that to the design radius and solve for L.
func _plan() -> void:
	bump = PI * sqrt(2.0 * params.swing * design_radius())


func length() -> float:
	return bump * params.walls + params.gap * (params.walls - 1)


func build(on: Node, start: Vector2, dir: Vector2) -> void:
	var right := Vector2(-dir.y, dir.x)
	for i in params.walls:
		var side: float = params.first_side * (1.0 if i % 2 == 0 else -1.0)
		var x0: float = (bump + params.gap) * i
		on.add_laydown_wall(to_world(start, dir, x0 + bump / 2.0, 0.0), right * side, dir)
		var steps := ceili(bump / 2.0)
		for k in steps + 1:
			var x := bump * k / steps
			var y: float = side * params.swing * (1.0 - cos(TAU * x / bump)) / 2.0
			on.add_line_point(to_world(start, dir, x0 + x, y))
