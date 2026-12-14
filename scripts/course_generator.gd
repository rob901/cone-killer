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
## {"parts": [part, ...], "launch": true if it opens with a run to
## accelerate (only after a "turn")}, element picks in driving order. course.gd lays out
## as many as fit and fills any room left with slalom cones. Parts:
##   {"type": "slalom", "count": n, "gap": spacing factor (1 = tightest)}
##   {"type": "offset_slalom", "count": n, "offset": cone stagger (m), "gap"}
##   {"type": "lane_change", "count": n gates, "shift": m off centre, "gap"}
##   {"type": "chicago_box", "gap"}
##   {"type": "kink", "shift": m off centre}
##   {"type": "chicane", "shift": m it jogs to the side}
##   {"type": "corridor", "count": n gates, "shift": m off centre}
##   {"type": "pinch", "shift": m off centre} (one narrow gate)
## Each part also has "side" (+1 = starts to the driver's right), used when it
## starts from the centre line (otherwise it alternates from the last cone).
## corners[i] is the corner at route[i]: {"type": "turn"} (cones inside the
## line), {"type": "sweeper", "scale": radius factor} (lined with gates) or
## {"type": "decreasing", "scale": entry radius factor} (tightens to the base
## radius halfway round) or {"type": "increasing", "scale": exit radius
## factor} (opens out from the base radius halfway round). course.gd falls back to "turn" if a bigger corner
## doesn't fit.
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
		if leg > 0 and not slalom_at.has(leg - 1) and rng.randf() < slalom_leg_chance:
			var n := rng.randi_range(3, 5)
			x = clampf(prev.x + rng.randf_range(-8.0, 8.0), -max_x, max_x)
			dz = ((n - 1) * 63.0 + 100.0) * length_scale * rng.randf_range(1.0, 1.1)
			slalom_at[leg] = n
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
			legs.append({"parts": [{"type": "slalom", "count": slalom_at[i],
				"side": 1.0 if rng.randf() < 0.5 else -1.0, "gap": 1.0}]})
			continue
		# Up to three picks, no type twice on the same leg.
		var parts: Array[Dictionary] = []
		var types := {}
		for k in 6:
			var part := _part(rng)
			if types.has(part.type):
				continue
			types[part.type] = true
			parts.append(part)
			if parts.size() == 3:
				break
		legs.append({"parts": parts})
	var corners: Array[Dictionary] = []
	for i in route.size():
		corners.append(_corner(rng) if i > 0 and i < route.size() - 1 else {})
	# Sometimes the leg after a tight turn opens with a run to accelerate.
	for i in range(1, route.size() - 1):
		if corners[i].type == "turn" and legs[i].has("parts") and rng.randf() < launch_chance:
			legs[i].launch = true
	return {"route": route, "legs": legs, "corners": corners}


## Chance a leg is a slalom straight.
var slalom_leg_chance := 0.3
## Chance the leg after a tight turn opens with an acceleration run.
var launch_chance := 0.4
## Relative chance of each element type on a leg.
## (Slaloms get their own straights, slalom_leg_chance; legs are also
## topped up with slalom cones.)
var part_weights := {"offset_slalom": 2.0, "lane_change": 2.0,
	"chicago_box": 1.5, "kink": 1.5, "chicane": 1.5, "corridor": 1.0,
	"pinch": 1.0}
## Relative chance of each corner type.
var corner_weights := {"turn": 4.0, "sweeper": 3.5, "decreasing": 2.0,
	"increasing": 2.0}


func _pick(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var total := 0.0
	for w in weights.values():
		total += w
	var r := rng.randf() * total
	for key in weights:
		r -= weights[key]
		if r <= 0.0:
			return key
	return weights.keys()[0]


func _part(rng: RandomNumberGenerator) -> Dictionary:
	var type := _pick(rng, part_weights)
	var part := {"type": type, "side": 1.0 if rng.randf() < 0.5 else -1.0}
	match type:
		"slalom":
			part.count = rng.randi_range(3, 5)
			part.gap = rng.randf_range(1.0, 1.08)
		"offset_slalom":
			part.count = rng.randi_range(3, 5)
			part.offset = rng.randf_range(2.5, 4.4)
			part.gap = rng.randf_range(1.0, 1.08)
		"lane_change":
			part.count = rng.randi_range(2, 4)
			part.shift = rng.randf_range(2.5, 4.4)
			part.gap = rng.randf_range(1.0, 1.08)
		"chicago_box":
			part.gap = rng.randf_range(1.0, 1.05)
		"kink":
			part.shift = rng.randf_range(2.5, 5.0)
		"chicane":
			part.shift = rng.randf_range(3.75, 5.6)
		"corridor":
			part.count = rng.randi_range(3, 5)
			part.shift = rng.randf_range(0.0, 3.1)
		"pinch":
			part.shift = rng.randf_range(0.0, 1.9)
	return part


func _corner(rng: RandomNumberGenerator) -> Dictionary:
	var type := _pick(rng, corner_weights)
	match type:
		"sweeper":
			return {"type": type, "scale": rng.randf_range(1.5, 2.4)}
		"decreasing", "increasing":
			return {"type": type, "scale": rng.randf_range(1.8, 2.6)}
	return {"type": type}
