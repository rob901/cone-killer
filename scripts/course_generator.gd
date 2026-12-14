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
## Total route length is picked from this range (metres), before scaling.
var target_length := Vector2(480, 660)
## Multiplies every length along the route (total, legs, straights), so a
## faster car gets proportionally longer legs. course.gd sets it from the
## car's top speed (1 = 22 m/s).
var length_scale := 1.0
## Chance the route crosses to the other side at the next corner (otherwise
## it moves along the same side).
var cross_chance := 0.85


## Returns {"route": Array[Vector2], "legs": Array[Dictionary],
## "corners": Array[Dictionary]}.
## legs[i] is what fills the leg route[i] -> route[i + 1]: {} for nothing, or
## {"parts": [element, ...], "launch": true if it opens with a run to
## accelerate (only after a tight turn)}, in driving order. Each element is
## a random instance from ElementLibrary (elements.gd): {"type": id, "side":
## +-1 (+1 = starts to the driver's right), and its params}. A slalom gets a
## leg of its own; other legs get up to three "straight" elements, no type
## twice. course.gd lays out as many as fit and fills any room left with
## single turning cones.
## corners[i] is the corner at route[i]: a random "corner" element from the
## library. course.gd falls back to a tight turn if a bigger corner doesn't
## fit.
func generate(seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var max_tan := tan(deg_to_rad(MAX_LEG_ANGLE))
	var max_x := lot_half_width - edge_margin
	var route: Array[Vector2] = [Vector2(0, 0), Vector2(0, 30 * length_scale)]
	var target := rng.randf_range(target_length.x, target_length.y) * length_scale
	var length := 30.0 * length_scale
	var side := 1.0 if rng.randf() < 0.5 else -1.0

	# Zigzag corners until there's just room left for the run home. Some
	# legs are slalom straights instead: nearly straight ahead and long
	# enough for a 3-5 cone slalom (about 63 m per cone plus ~45 m to swing
	# in and out at each end, at 22 m/s, scaled).
	var slalom_at := {}  # leg index -> cone count
	while length < target - 100.0 * length_scale:
		var prev: Vector2 = route[route.size() - 1]
		var x := side * rng.randf_range(12.0, max_x)
		var dz := maxf(absf(x - prev.x) / max_tan * rng.randf_range(1.05, 1.4) * length_scale, 60.0 * length_scale)
		var leg := route.size() - 1
		if leg > 0 and not slalom_at.has(leg - 1) and rng.randf() < ElementLibrary.ELEMENTS.slalom.chance:
			var slalom := ElementLibrary.roll(rng, "slalom")
			var n: int = slalom.count
			x = clampf(prev.x + rng.randf_range(-8.0, 8.0), -max_x, max_x)
			dz = ((n - 1) * 63.0 + 100.0) * length_scale * rng.randf_range(1.0, 1.1)
			slalom_at[leg] = slalom
		var p := Vector2(x, prev.y + dz)
		length += prev.distance_to(p)
		route.append(p)
		if rng.randf() < cross_chance:
			side = -side

	# Run home to the centre line, then a straight to the finish.
	var last: Vector2 = route[route.size() - 1]
	var home := Vector2(0, last.y + maxf(absf(last.x) / max_tan * 1.2, 50.0 * length_scale))
	route.append(home)
	route.append(home + Vector2(0, 20 * length_scale))

	# Every leg between the start and finish straights gets elements.
	var legs: Array[Dictionary] = []
	for i in route.size() - 1:
		if i == 0 or i == route.size() - 2:
			legs.append({})
			continue
		if slalom_at.has(i):
			legs.append({"parts": [slalom_at[i]]})
			continue
		# Up to three picks, no type twice on the same leg.
		var parts: Array[Dictionary] = []
		var types := {}
		for k in 6:
			var part := ElementLibrary.roll(rng, ElementLibrary.pick(rng, "straight"))
			if types.has(part.type):
				continue
			types[part.type] = true
			parts.append(part)
			if parts.size() == 3:
				break
		legs.append({"parts": parts})
	var corners: Array[Dictionary] = []
	for i in route.size():
		corners.append(ElementLibrary.roll(rng, ElementLibrary.pick(rng, "corner")) if i > 0 and i < route.size() - 1 else {})
	# Sometimes the leg after a tight turn opens with a run to accelerate.
	for i in range(1, route.size() - 1):
		if corners[i].type == "turn" and legs[i].has("parts") and rng.randf() < launch_chance:
			legs[i].launch = true
	return {"route": route, "legs": legs, "corners": corners}


## Chance the leg after a tight turn opens with an acceleration run.
var launch_chance := 0.4
