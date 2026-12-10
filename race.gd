extends Node
## Run state for one timed course attempt:
## READY -> (Go) COUNTDOWN -> RUNNING -> (finish line) FINISHED -> (Restart) READY.
## Hitting an obstacle adds PENALTY_SECONDS to the final time.

signal state_changed(state: State)
signal countdown(text: String)
signal penalty_added(hits: int)
signal finished(time: float, hits: int, total: float)

enum State { READY, COUNTDOWN, RUNNING, FINISHED }

const PENALTY_SECONDS := 2.0

@export var car_path: NodePath
@export var course_path: NodePath
## Ignore repeat hits on the same obstacle within this many seconds (bounces).
@export var hit_cooldown := 1.0

var state := State.READY
var elapsed := 0.0
var hits := 0
var _run_id := 0
var _last_hit := {}  # obstacle instance id -> elapsed time of last counted hit

@onready var car: VehicleBody3D = get_node(car_path)
@onready var course: Node3D = get_node(course_path)


func _ready() -> void:
	car.body_entered.connect(_on_car_body_entered)
	course.finish_crossed.connect(_on_finish_crossed)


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
	_set_state(State.RUNNING)
	car.start_driving()


func restart() -> void:
	_run_id += 1  # cancels a countdown in progress
	car.reset_to_start()
	elapsed = 0.0
	hits = 0
	_last_hit.clear()
	_set_state(State.READY)


func _physics_process(delta: float) -> void:
	if state == State.RUNNING:
		elapsed += delta


func _on_car_body_entered(body: Node) -> void:
	if state != State.RUNNING or not body.is_in_group("obstacle"):
		return
	var id := body.get_instance_id()
	if elapsed - _last_hit.get(id, -INF) < hit_cooldown:
		return
	_last_hit[id] = elapsed
	hits += 1
	penalty_added.emit(hits)


func _on_finish_crossed(body: Node3D) -> void:
	if state != State.RUNNING or body != car:
		return
	car.stop_driving()
	_set_state(State.FINISHED)
	finished.emit(elapsed, hits, total_time())


func _set_state(new_state: State) -> void:
	state = new_state
	state_changed.emit(state)
