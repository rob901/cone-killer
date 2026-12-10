extends Node
## Run state for one timed course attempt:
## READY -> (Go) COUNTDOWN -> RUNNING -> (finish line) FINISHED -> (Restart) READY.
## RUNNING -> DNF if the car leaves the paved course or passes a standing cone
## on the wrong side; the run stops there.
## Each cone the car hits adds PENALTY_SECONDS once per run.

signal state_changed(state: State)
signal countdown(text: String)
signal penalty_added(hits: int)
signal finished(time: float, hits: int, total: float)
signal did_not_finish(time: float, hits: int, reason: String)

enum State { READY, COUNTDOWN, RUNNING, FINISHED, DNF }

const PENALTY_SECONDS := 2.0

@export var car_path: NodePath
@export var course_path: NodePath
var state := State.READY
var elapsed := 0.0
var hits := 0
var _run_id := 0
var dnf_reason := ""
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
		countdown.emit(n)
		await get_tree().create_timer(1.0).timeout
		if run != _run_id:
			return
	countdown.emit("GO!")
	_prev_pos = _car_pos()
	_set_state(State.RUNNING)
	car.start_driving()


func restart() -> void:
	_run_id += 1  # cancels a countdown in progress
	car.reset_to_start()
	course.reset_cones()
	elapsed = 0.0
	hits = 0
	dnf_reason = ""
	_hit_ids.clear()
	_set_state(State.READY)


func _physics_process(delta: float) -> void:
	if state != State.RUNNING:
		return
	elapsed += delta
	var pos := _car_pos()
	if course.is_off_course(pos):
		_end_dnf("Off course")
	elif course.crossed_wrong_side(_prev_pos, pos):
		_end_dnf("Wrong side of a cone")
	_prev_pos = pos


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
	car.stop_driving()
	previous_best = best_time()
	last_was_best = save.record_time(course.course_id, total_time())
	_set_state(State.FINISHED)
	finished.emit(elapsed, hits, total_time())


func _set_state(new_state: State) -> void:
	state = new_state
	state_changed.emit(state)
