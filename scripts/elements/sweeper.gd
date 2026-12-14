class_name SweeperElement
extends CourseElement
## Sweeper: one long constant-radius corner. Its radius is the car's turning
## radius at `speed` using `steer` of full lock, so a sweeper is designed by
## how much steering it holds through the whole corner.
##
## Markers: one laydown-wall cone on the inside at the apex (the middle of
## the corner; pass outside it) and a wall of standing cones `wall_offset`
## outside the driving line. The wall starts `wall_from` of the way into the
## corner (just before the apex) and runs to the exit, where a car running
## wide would go; 3 to 6 cones, more for a longer corner. Crossing it is off
## course. The space between apex and wall is wide (about 19 m) so the
## driver picks their own line through it.

## Worked out in _plan() (m).
var radius := 100.0


func defaults() -> Dictionary:
	return {
		"angle": 90.0,      # degrees the corner turns through
		"side": 1.0,        # +1 = turns right, -1 = turns left
		"speed": 0.0,       # design speed, m/s (0 = the car's top speed)
		"steer": 0.8,       # share of full lock held through the corner
		"wall_offset": 14.25,   # metres from the driving line out to the wall
		"wall_from": 0.35,     # share of the corner before the wall starts
		"wall_spacing": 15.0,  # about one wall cone per this many metres
		"apex_inset": 4.5,     # metres from the driving line in to the apex cone
	}


func _plan() -> void:
	radius = design_radius()


func length() -> float:
	return radius * deg_to_rad(params.angle)


## In the element frame the corner's centre is (0, side * radius). A point
## `a` radians round the corner, `off` metres outside the driving line:
func _local(a: float, off: float) -> Vector2:
	var r: float = radius + off
	return Vector2(r * sin(a), params.side * (radius - r * cos(a)))


## Element frame -> world for a direction (no start offset).
func _turned(dir: Vector2, a: float) -> Vector2:
	var right := Vector2(-dir.y, dir.x)
	return dir * cos(a) + right * params.side * sin(a)


func end_point(start: Vector2, dir: Vector2) -> Vector2:
	var p := _local(deg_to_rad(params.angle), 0.0)
	return to_world(start, dir, p.x, p.y)


func exit_dir(dir: Vector2) -> Vector2:
	return _turned(dir, deg_to_rad(params.angle))


func build(on: Node, start: Vector2, dir: Vector2) -> void:
	var total := deg_to_rad(params.angle)
	# Apex: a laydown wall inside the line at the middle, opening outward.
	var mid := total / 2.0
	var apex := _local(mid, -params.apex_inset)
	var outward := _turned(dir, mid).rotated(-PI / 2.0 * params.side)
	on.add_laydown_wall(to_world(start, dir, apex.x, apex.y), outward, _turned(dir, mid))
	# Outside wall.
	var from: float = total * params.wall_from
	var wall_len: float = (total - from) * (radius + params.wall_offset)
	var n := clampi(roundi(wall_len / params.wall_spacing) + 1, 3, 6)
	var wall := PackedVector2Array()
	for k in n:
		var w := _local(lerpf(from, total, float(k) / (n - 1)), params.wall_offset)
		wall.append(to_world(start, dir, w.x, w.y))
	on.add_wall(wall)
	# Driving line.
	var steps := ceili(length() / 2.0)
	for i in steps + 1:
		var p := _local(total * i / steps, 0.0)
		on.add_line_point(to_world(start, dir, p.x, p.y))
