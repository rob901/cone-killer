class_name ElementLibrary
extends RefCounted
## The course element database: every element a random course can use, how
## often it comes up and the ranges its random settings are drawn from.
## CourseGenerator picks elements from here; course.gd builds them (its
## _part_knots() for straight elements, _corner() for corners). To add an
## element: add an entry here, then a matching branch where it's built.
##
## Each entry:
##   name      shown in docs and test output
##   place     "straight"     placed along a straight, with others
##             "own_straight" gets a straight of its own (`chance` per leg),
##                            sized to fit it
##             "corner"       how a corner of the route is marked
##   weight    relative chance among elements with the same place
##   chance    (own_straight only) chance a leg is one of these
##   params    random settings: name -> [min, max]; ints if both are ints
##   min_count (if it has a "count") fewest cones it may shrink to when
##             short of room
##   markers   what it's made of, for reference
##
## Markers: "laydown wall" = a standing cone with a row of pointer cones
## lying beside it, tips toward the side to pass (wrong side = DNF); "gate"
## = two standing cones to pass between (outside = DNF); "bare cone" = a
## standing cone with no pointers (wrong side = off course); "wall" = a row
## of standing cones not to cross (off course).

const ELEMENTS := {
	"slalom": {
		"name": "Slalom",
		"place": "own_straight",
		"chance": 0.3,
		"params": {"count": [3, 5]},
		"min_count": 3,
		"markers": "cones in a line: a laydown-wall entry cone showing the side to enter, then bare cones, all evenly spaced for top speed",
	},
	"offset_slalom": {
		"name": "Offset slalom",
		"place": "straight",
		"weight": 2.0,
		"params": {"count": [3, 5], "offset": [2.5, 4.4], "gap": [1.0, 1.08]},
		"min_count": 2,
		"markers": "laydown walls staggered either side of the centre line",
	},
	"lane_change": {
		"name": "Lane change",
		"place": "straight",
		"weight": 2.0,
		"params": {"count": [2, 4], "shift": [2.5, 4.4], "gap": [1.0, 1.08]},
		"min_count": 2,
		"markers": "laydown walls with a big sideways jump between them",
	},
	"chicane": {
		"name": "Chicane",
		"place": "straight",
		"weight": 1.5,
		"params": {"shift": [3.75, 5.6]},
		"markers": "two laydown walls: wide round one, straight back round the other",
	},
	"chicago_box": {
		"name": "Chicago box",
		"place": "straight",
		"weight": 1.5,
		"params": {"gap": [1.0, 1.05]},
		"markers": "entry gate, a laydown wall on the box's near side to duck out round, exit gate",
	},
	"kink": {
		"name": "Kink gate",
		"place": "straight",
		"weight": 1.5,
		"params": {"shift": [2.5, 5.0]},
		"markers": "one gate off to one side",
	},
	"pinch": {
		"name": "Pinch gate",
		"place": "straight",
		"weight": 1.0,
		"params": {"shift": [0.0, 1.9]},
		"markers": "one narrow gate",
	},
	"corridor": {
		"name": "Gate corridor",
		"place": "straight",
		"weight": 1.0,
		"params": {"count": [3, 5], "shift": [0.0, 3.1]},
		"min_count": 2,
		"markers": "gates in a straight line",
	},
	"turn": {
		"name": "Tight turn",
		"place": "corner",
		"weight": 4.0,
		"params": {},
		"markers": "three or more laydown walls on the inside",
	},
	"sweeper": {
		"name": "Sweeper",
		"place": "corner",
		"weight": 3.5,
		"params": {"scale": [1.5, 2.4]},
		"markers": "one laydown wall at the apex, an outside wall of 3-9 cones",
	},
	"decreasing": {
		"name": "Decreasing-radius sweeper",
		"place": "corner",
		"weight": 2.0,
		"params": {"scale": [1.8, 2.6]},
		"markers": "as a sweeper; tightens halfway round",
	},
	"increasing": {
		"name": "Increasing-radius sweeper",
		"place": "corner",
		"weight": 2.0,
		"params": {"scale": [1.8, 2.6]},
		"markers": "as a sweeper; opens out halfway round",
	},
}


## Picks an element id with the given place, by weight.
static func pick(rng: RandomNumberGenerator, place: String) -> String:
	var total := 0.0
	for id in ELEMENTS:
		if ELEMENTS[id].place == place:
			total += ELEMENTS[id].get("weight", 0.0)
	var r := rng.randf() * total
	var last := ""
	for id in ELEMENTS:
		if ELEMENTS[id].place != place:
			continue
		last = id
		r -= ELEMENTS[id].get("weight", 0.0)
		if r <= 0.0:
			return id
	return last


## A random instance of element `id`: {"type": id, "side": +-1, and each
## param drawn from its range}.
static func roll(rng: RandomNumberGenerator, id: String) -> Dictionary:
	var out := {"type": id, "side": 1.0 if rng.randf() < 0.5 else -1.0}
	var params: Dictionary = ELEMENTS[id].params
	for key in params:
		var r: Array = params[key]
		if r[0] is int and r[1] is int:
			out[key] = rng.randi_range(r[0], r[1])
		else:
			out[key] = rng.randf_range(float(r[0]), float(r[1]))
	return out


## Fewest cones element `id` may shrink to (2 if not set).
static func min_count(id: String) -> int:
	return ELEMENTS.get(id, {}).get("min_count", 2)
