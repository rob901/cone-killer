class_name SlalomElement
extends CourseElement
## Slalom: cones in a straight line, evenly spaced. The driving line is one
## sine wave: it starts on the line of cones half a spacing before the
## first cone, peaks `swing` metres beside each cone (alternating sides) and
## ends back on the line half a spacing after the last.
##
## The first cone is a laydown wall, its pointers showing the side to enter
## on; the rest are bare cones. The wrong side of any is off course.


func defaults() -> Dictionary:
	return {
		"cones": 5,         # how many cones
		"spacing": 95.0,    # metres between cones (all the same)
		"swing": 2.25,      # metres the driving line passes beside each cone
		"first_side": 1.0,  # +1 = pass the first cone on the driver's right
	}


func length() -> float:
	return params.spacing * params.cones


func build(course: Node, start: Vector2, dir: Vector2) -> void:
	var g: float = params.spacing
	var right := Vector2(-dir.y, dir.x)
	for i in params.cones:
		var side: float = params.first_side * (1.0 if i % 2 == 0 else -1.0)
		var at := to_world(start, dir, g * (i + 0.5), 0.0)
		if i == 0:
			course.add_laydown_wall(at, right * side, dir)
		else:
			course.add_bare_cone(at, right * side, dir)
	# Driving line: y = swing * sin(pi x / g), peaks at the cones.
	var steps := ceili(length() / 2.0)
	for i in steps + 1:
		var x := length() * i / steps
		var y: float = params.first_side * params.swing * sin(PI * x / g)
		course.add_line_point(to_world(start, dir, x, y))
