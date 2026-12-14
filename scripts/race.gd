extends Node
## Run state for one timed course attempt:
## READY -> (Go) COUNTDOWN -> RUNNING -> (finish line) FINISHED -> (Restart) READY.
## RUNNING -> DNF if the car leaves the paved lot or crosses a sweeper's
## outside wall, passes a standing cone on
## the wrong side, goes outside a two-cone gate, or reaches the finish having
## skipped one; the run stops.
## Standing cones (gates) must be passed in order.
## Each cone the car hits adds PENALTY_SECONDS once per run.

signal state_changed(state: State)
signal countdown(text: String)
signal penalty_added(hits: int)
signal finished(time: float, hits: int, total: float)
signal did_not_finish(time: float, hits: int, reason: String)
## Emitted at GO: "burnout", "perfect", "bogged", or "" if no finger was down.
signal launched(kind: String)

enum State { READY, COUNTDOWN, RUNNING, FINISHED, DNF }

const PENALTY_SECONDS := 2.0

@export var car_path: NodePath
@export var course_path: NodePath
## Launch timing, judged on the throttle press held at GO, relative to when
## "1" appears. Pressed before "1" = burnout; within perfect_window seconds
## after = perfect; later = bogged (normal acceleration for now; a stepped
## scale either side of perfect may come later).
@export var perfect_window := 0.2
@export var burnout_multiplier := 0.75
@export var perfect_multiplier := 1.25
var state := State.READY
var elapsed := 0.0
var hits := 0
var _run_id := 0
var dnf_reason := ""
var launch_kind := ""
## Index of the next gate (standing cone) to pass.
var next_gate := 0
var _one_frame := -1  # physics frame when "1" appeared
## Saved best times. Tests may swap in a SaveData with a different path
## before the scene enters the tree.
var save: SaveData
## Set when a run finishes: whether it beat the saved best, and the best
## before this run (INF if there was none).
var last_was_best := false
var previous_best := INF
var _prev_pos := Vector2.ZERO
var _hit_ids := {}  # instance ids of cones already penalised this run

@onready var car: VehicleBody3D = get_node(car_path)
@onready var course: Node3D = get_node(course_path)


func _ready() -> void:
	if save == null:
		save = SaveData.new()
	car.body_entered.connect(_on_car_body_entered)
	course.finish_crossed.connect(_on_finish_crossed)
	if Bench.requested():
		add_child(Bench.new(self))


func best_time() -> float:
	return save.best_time(course.course_id)


func total_time() -> float:
	return elapsed + hits * PENALTY_SECONDS


func start() -> void:
	if state != State.READY:
		return
	_run_id += 1
	var run := _run_id
	_set_state(State.COUNTDOWN)
	for n in ["2", "1"]:
		if n == "1":
			_one_frame = Engine.get_physics_frames()
		countdown.emit(n)
		# Physics-time timer, so launch timing is exact (and testable).
		await get_tree().create_timer(1.0, true, true).timeout
		if run != _run_id:
			return
	countdown.emit("GO!")
	launch_kind = _judge_launch()
	match launch_kind:
		"burnout": car.launch_multiplier = burnout_multiplier
		"perfect": car.launch_multiplier = perfect_multiplier
		_: car.launch_multiplier = 1.0
	launched.emit(launch_kind)
	_prev_pos = _car_pos()
	_set_state(State.RUNNING)
	car.start_driving()


## Which launch the press held at GO earns (see perfect_window).
func _judge_launch() -> String:
	if car.throttle_down_frame < 0:
		return ""
	var since_one := float(car.throttle_down_frame - _one_frame) / Engine.physics_ticks_per_second
	if since_one < 0.0:
		return "burnout"
	if since_one <= perfect_window:
		return "perfect"
	return "bogged"


## Generates a different random course (or the given seed) and resets the run.
func new_course(seed := 0) -> void:
	course.build(seed if seed != 0 else randi_range(1, 99999))
	restart()


func restart() -> void:
	_run_id += 1  # cancels a countdown in progress
	car.reset_to_start()
	course.reset_cones()
	elapsed = 0.0
	hits = 0
	dnf_reason = ""
	launch_kind = ""
	next_gate = 0
	_hit_ids.clear()
	_set_state(State.READY)


func _physics_process(delta: float) -> void:
	if state != State.RUNNING:
		return
	elapsed += delta
	var pos := _car_pos()
	if course.is_off_course(pos) or course.crosses_wall(_prev_pos, pos):
		_end_dnf("Off course")
	elif next_gate < course.gates.size():
		match course.gate_result(next_gate, _prev_pos, pos):
			1: next_gate += 1
			-1: _end_dnf(_wrong_way_reason(course.gates[next_gate]))
	_prev_pos = pos


func _wrong_way_reason(gate: Dictionary) -> String:
	if gate.get("pair", false):
		return "Outside a gate"
	if gate.get("slalom", false):
		return "Off course"
	return "Wrong side of a cone"


func _car_pos() -> Vector2:
	return Vector2(car.global_position.x, car.global_position.z)


func _end_dnf(reason: String) -> void:
	car.stop_driving()
	dnf_reason = reason
	_set_state(State.DNF)
	did_not_finish.emit(elapsed, hits, reason)


func _on_car_body_entered(body: Node) -> void:
	if state != State.RUNNING or not body.is_in_group("obstacle"):
		return
	var id := body.get_instance_id()
	if _hit_ids.has(id):
		return
	_hit_ids[id] = true
	hits += 1
	penalty_added.emit(hits)


func _on_finish_crossed(body: Node3D) -> void:
	if state != State.RUNNING or body != car:
		return
	if next_gate < course.gates.size():
		_end_dnf("Missed a cone")
		return
	car.stop_driving()
	previous_best = best_time()
	last_was_best = save.record_time(course.course_id, total_time())
	_set_state(State.FINISHED)
	finished.emit(elapsed, hits, total_time())


func _set_state(new_state: State) -> void:
	state = new_state
	state_changed.emit(state)
