class_name SlalomElement
extends CourseElement
## Slalom: cones in a straight line, evenly spaced. The driving line is one
## sine wave: it starts on the line of cones half a spacing before the
## first cone, peaks `swing` metres beside each cone (alternating sides) and
## ends back on the line half a spacing after the last. Because the cone is
## the peak, the driver starts turning before each cone.
##
## The spacing isn't set directly: the slalom is designed for a speed and a
## steering amount, and the spacing is whatever makes each peak of the sine
## wave need exactly that much steering at that speed. Steering above the
## car's dead zone (15%) slows the car, so `steer` sets how much speed the
## slalom costs.
##
## The first cone is a laydown wall, its pointers showing the side to enter
## on; the rest are bare cones. The wrong side of any is off course.

## Worked out in _plan() (m).
var spacing := 80.0


func defaults() -> Dictionary:
	return {
		"cones": 5,         # how many cones
		"speed": 0.0,       # design speed, m/s (0 = the car's top speed)
		"steer": 0.20,      # share of full lock each peak needs at that speed
		"swing": 2.25,      # metres the driving line passes beside each cone
		"first_side": 1.0,  # +1 = pass the first cone on the driver's right
	}


## A sine wave of height A and wavelength 2g has tightest radius
## g^2 / (pi^2 A) at its peaks; set that to the car's turning radius at the
## design speed and steering, and solve for g.
func _plan() -> void:
	var v: float = params.speed if params.speed > 0.0 else course.top_speed()
	var r: float = course.radius_at(v, params.steer)
	spacing = PI * sqrt(params.swing * r)


func length() -> float:
	return spacing * params.cones


func build(on: Node, start: Vector2, dir: Vector2) -> void:
	var g := spacing
	var right := Vector2(-dir.y, dir.x)
	for i in params.cones:
		var side: float = params.first_side * (1.0 if i % 2 == 0 else -1.0)
		var at := to_world(start, dir, g * (i + 0.5), 0.0)
		if i == 0:
			on.add_laydown_wall(at, right * side, dir)
		else:
			on.add_bare_cone(at, right * side, dir)
	# Driving line: y = swing * sin(pi x / g), peaks at the cones.
	var steps := ceili(length() / 2.0)
	for i in steps + 1:
		var x := length() * i / steps
		var y: float = params.first_side * params.swing * sin(PI * x / g)
		on.add_line_point(to_world(start, dir, x, y))
