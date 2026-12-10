extends VehicleBody3D
## Grey-box car. Once the run starts: hold a finger on the lower part of the
## screen to accelerate, drag it left/right to steer; lift it to slow down.
## Desktop: Up arrow = throttle, Left/Right = steer.

signal was_reset

## Top speed in metres per second.
@export var max_speed := 22.0
## Engine force per rear wheel while the throttle is held (2 x 600 / 100 kg ~ 12 m/s^2).
@export var accel_force := 600.0
## Slow-down force with no throttle, as a fraction of accel_force. Rolling
## friction adds a little, so measured slow-down is ~0.55 of acceleration.
@export var coast_decel_ratio := 0.5
## Steering angle (radians) at low speed.
@export var max_steer := 0.45
## Steering angle (radians) at top speed, so high speed stays controllable.
@export var high_speed_steer := 0.18
## How fast the wheels turn toward the target angle (radians per second).
@export var steer_rate := 3.0
## Full lock is reached when the finger reaches the screen edge it is
## dragging toward. If the touch starts close to that edge, full lock is
## this fraction of screen width away instead, so steering doesn't get twitchy.
@export var min_lock_drag := 0.3
## Steering response near the centre, relative to a straight-line mapping
## (1.25 matches the old feel). The response then tapers off toward the
## edge, so wide drags add turn more gently. Keep it above edge_lock.
@export var center_sensitivity := 1.2
## Steering at the screen edge, as a fraction of full lock. Lower = gentler
## wide drags (the taper gets stronger); 1 = full lock at the edge.
@export var edge_lock := 0.85
## Touches that start below this fraction of screen height steer the car.
@export var steer_zone_top := 0.4

var driving := false
## Launch effect for the current throttle press, set by race.gd at GO:
## below 1 for a burnout (held too early), above 1 for a perfect launch.
## Multiplies engine force until the throttle is released, then resets to 1.
var launch_multiplier := 1.0
## Physics frame when the current throttle press began; -1 when not pressed.
var throttle_down_frame := -1
## When true, steering and throttle come from override_steer/override_throttle
## instead of touch or keys (used by the headless test's autopilot).
var input_override := false
var override_steer := 0.0
var override_throttle := false
var steer_input := 0.0
var _touch_index := -1
var _touch_start_x := 0.0
var _start_transform: Transform3D


func _ready() -> void:
	_start_transform = global_transform


func start_driving() -> void:
	driving = true


func stop_driving() -> void:
	driving = false


func reset_to_start() -> void:
	driving = false
	_touch_index = -1
	steer_input = 0.0
	launch_multiplier = 1.0
	throttle_down_frame = -1
	steering = 0.0
	engine_force = 0.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = _start_transform
	reset_physics_interpolation()
	was_reset.emit()


## Speed along the car's facing direction (m/s); negative when rolling backwards.
func forward_speed() -> float:
	return linear_velocity.dot(global_basis.z)


func _physics_process(delta: float) -> void:
	var input := steer_input if _touch_index != -1 else Input.get_axis("ui_left", "ui_right")
	if input_override:
		input = override_steer
	var speed_ratio := clampf(absf(forward_speed()) / max_speed, 0.0, 1.0)
	var limit := lerpf(max_steer, high_speed_steer, speed_ratio)
	# Positive VehicleBody3D steering turns left, so screen-right input is negated.
	steering = move_toward(steering, -input * limit, steer_rate * delta)

	var throttle := _touch_index != -1 or Input.is_action_pressed("ui_up")
	if input_override:
		throttle = override_throttle
	# Track when this press began (for launch timing); lifting ends any launch effect.
	if throttle and throttle_down_frame < 0:
		throttle_down_frame = Engine.get_physics_frames()
	elif not throttle:
		throttle_down_frame = -1
		launch_multiplier = 1.0
	if driving and throttle:
		# Eases off near top speed. Tyre scrub in turns still costs some speed.
		var taper := clampf((max_speed - forward_speed()) / 3.0, 0.0, 1.0)
		engine_force = accel_force * launch_multiplier * taper
		brake = 0.0
	elif driving and forward_speed() > 0.5:
		# Finger lifted: slow down at coast_decel_ratio of the acceleration rate.
		engine_force = -accel_force * coast_decel_ratio
		brake = 0.0
	elif driving:
		# Nearly stopped: hold still rather than let the coast force reverse the car.
		engine_force = 0.0
		brake = 2.0
	else:
		engine_force = 0.0
		brake = 10.0


# _input (not _unhandled_input) so a finger that taps GO and stays down
# counts as throttle; the only buttons in the touch zone appear when the car
# isn't driving (GO, Restart, the results panel).
func _input(event: InputEvent) -> void:
	var screen := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1 and event.position.y > screen.y * steer_zone_top:
			_touch_index = event.index
			_touch_start_x = event.position.x
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			steer_input = 0.0
	elif event is InputEventScreenDrag and event.index == _touch_index:
		var drag: float = event.position.x - _touch_start_x
		var to_edge := (screen.x - _touch_start_x) if drag > 0.0 else _touch_start_x
		var reach := maxf(to_edge, screen.x * min_lock_drag)
		steer_input = signf(drag) * steer_curve(absf(drag) / reach, center_sensitivity, edge_lock)


## Maps drag (0 = start point, 1 = screen edge) to steering: slope `center`
## at the start, easing off to reach `edge` at the screen edge.
static func steer_curve(d: float, center: float, edge := 1.0) -> float:
	d = clampf(d, 0.0, 1.0)
	return center * d + (edge - center) * d * d
