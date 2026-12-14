class_name CourseElement
extends RefCounted
## Base for a course element: one self-contained piece of a course (a
## slalom, a gate, a Chicago box...). Each element type is its own script
## in scripts/elements/ and builds only its own cones and its own stretch
## of the driving line, from a start point and a heading; it knows nothing
## about the rest of the course.
##
## An element works in its own frame: x = metres forward from its start
## along `dir`, y = metres to the driver's right. It places markers through
## the course's marker functions (course.gd):
##   course.add_laydown_wall(pos, open, travel)  standing cone + pointers
##   course.add_bare_cone(pos, open, travel)     standing cone, no pointers
##   course.add_gate(pos, across, travel, width) two cones to pass between
##   course.add_wall(points)                     cones not to cross
##   course.add_line_point(pos)                  next driving line point
## (open = toward the side to pass; wrong side, outside a gate or across a
## wall ends the run.)

## Settings for this element (see each element's defaults()).
var params := {}


func _init(p := {}) -> void:
	params = defaults()
	params.merge(p, true)


## Default settings; each element overrides this.
func defaults() -> Dictionary:
	return {}


## Length of road the element takes, start to end (m).
func length() -> float:
	return 0.0


## Builds the element on `course`, starting at `start` heading `dir` (a unit
## vector). It ends at start + dir * length(), on the same heading and
## back on that line.
func build(_course: Node, _start: Vector2, _dir: Vector2) -> void:
	pass


## Element frame -> course position.
static func to_world(start: Vector2, dir: Vector2, x: float, y: float) -> Vector2:
	return start + dir * x + Vector2(-dir.y, dir.x) * y
