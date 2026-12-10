class_name CourseGenerator
extends RefCounted
## Random autocross course layouts. The same seed always gives the same course.
##
## A layout is a route (corner points, in driving order, starting at (0, 0)
## heading +Z) plus an element choice for each leg between corners. course.gd
## turns that into cones, gates and a driving line.
##
## Every leg stays within MAX_LEG_ANGLE of straight ahead, so:
##   - no corner turns more than 2 x MAX_LEG_ANGLE (the next section stays near
##     the middle of the portrait screen), and
##   - the route always moves forward down the lot, so it can't cross itself.

const MAX_LEG_ANGLE := 30.0

## Half the lot's width; corners stay at least edge_margin inside it.
var lot_half_width := 65.0
var edge_margin := 22.0
## Total route length is picked from this range (metres).
var target_length := Vector2(480, 660)
## Spacing range for slalom cones; each leg picks its own, and course.gd
## fills the whole leg at that spacing, so there are no long empty stretches.
var slalom_gap := Vector2(20, 28)
## Chance the route crosses to the other side at the next corner (otherwise
## it moves along the same side).
var cross_chance := 0.85


## Returns {"route": Array[Vector2], "legs": Array[Dictionary]}. legs[i] is
## the element for the leg route[i] -> route[i + 1]: {} for none, or
## {"type": "slalom", "gap": metres between cones}.
func generate(seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var max_tan := tan(deg_to_rad(MAX_LEG_ANGLE))
	var max_x := lot_half_width - edge_margin
	var route: Array[Vector2] = [Vector2(0, 0), Vector2(0, 30)]
	var target := rng.randf_range(target_length.x, target_length.y)
	var length := 30.0
	var side := 1.0 if rng.randf() < 0.5 else -1.0

	# Zigzag corners until there's just room left for the run home.
	while length < target - 100.0:
		var prev: Vector2 = route[route.size() - 1]
		var x := side * rng.randf_range(12.0, max_x)
		var dz := maxf(absf(x - prev.x) / max_tan * rng.randf_range(1.05, 1.4), 60.0)
		var p := Vector2(x, prev.y + dz)
		length += prev.distance_to(p)
		route.append(p)
		if rng.randf() < cross_chance:
			side = -side

	# Run home to the centre line, then a straight to the finish.
	var last: Vector2 = route[route.size() - 1]
	var home := Vector2(0, last.y + maxf(absf(last.x) / max_tan * 1.2, 50.0))
	route.append(home)
	route.append(home + Vector2(0, 20))

	# Every leg between the start and finish straights gets a slalom.
	var legs: Array[Dictionary] = []
	for i in route.size() - 1:
		if i == 0 or i == route.size() - 2:
			legs.append({})
		else:
			legs.append({"type": "slalom", "gap": rng.randf_range(slalom_gap.x, slalom_gap.y)})
	return {"route": route, "legs": legs}
