extends SceneTree
## Launch timing:
##   godot --headless --fixed-fps 60 --script res://tests/launch_test.gd
## Presses the throttle at set times relative to "1" appearing, then measures
## speed 0.5 s after GO. Bogged (normal acceleration) is the baseline.

# name, press time in seconds relative to "1" (null = press right after GO), expected kind
const CASES := [
	["held since 2", -0.8, "burnout"],
	["at the 1 +0.1 s", 0.1, "perfect"],
	["at the 1 +0.3 s", 0.3, "bogged"],
	["after GO", null, ""],
	["perfect, lift, press again", 0.1, "perfect"],
]

var _race: Node
var _car: VehicleBody3D
var _case := -1
var _frame := 0
var _one_frame := -1
var _go_frame := -1
var _kind := "?"
var _speeds := {}
var _ok := true
var _relift_rate := 0.0
var _relift_mult := 0.0
var _v_mark := 0.0


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_race = main.get_node("Race")
	_race.save = SaveData.new("user://test_save.cfg")
	_car = main.get_node("Car")
	_race.countdown.connect(func(t):
		if t == "1":
			_one_frame = Engine.get_physics_frames())
	_race.launched.connect(func(k):
		_kind = k
		_go_frame = Engine.get_physics_frames())


func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _frame < 5:
		return false
	if _case == -1 or (_go_frame > 0 and _since_go() >= 1.6):
		if _case >= 0:
			_report()
		_case += 1
		if _case >= CASES.size():
			_summary()
			return true
		_race.restart()
		_one_frame = -1
		_go_frame = -1
		_kind = "?"
		_race.start()
	var c: Array = CASES[_case]
	var press_now := false
	if c[1] == null:
		press_now = _go_frame > 0
	elif _one_frame > 0 or c[1] < 0:
		var t_rel := -1.0 + _since(_race_start_frame()) if _one_frame < 0 else _since(_one_frame)
		press_now = t_rel >= c[1]
	# Relift case: lift 0.5-0.75 s after GO, then press again.
	if _case == 4 and _go_frame > 0 and _since_go() >= 0.5 and _since_go() < 0.75:
		press_now = false
	_car.input_override = true
	_car.override_steer = 0.0
	_car.override_throttle = press_now
	if _go_frame > 0 and is_equal_approx(_since_go(), 0.5):
		_speeds[_case] = _car.forward_speed()
	if _case == 4 and _go_frame > 0:
		if is_equal_approx(_since_go(), 0.85):
			_v_mark = _car.forward_speed()
			_relift_mult = _car.launch_multiplier
		if is_equal_approx(_since_go(), 1.05):
			_relift_rate = (_car.forward_speed() - _v_mark) / 0.2
	return false


var _start_frame := -1
func _race_start_frame() -> int:
	if _start_frame < 0 or _race.state == _race.State.READY:
		_start_frame = Engine.get_physics_frames()
	return _start_frame


func _since(frame: int) -> float:
	return float(Engine.get_physics_frames() - frame) / Engine.physics_ticks_per_second


func _since_go() -> float:
	return _since(_go_frame)


func _report() -> void:
	var c: Array = CASES[_case]
	var pass_kind: bool = _kind == c[2]
	_ok = _ok and pass_kind
	print("%-28s launch='%s' (expect '%s') %s   speed 0.5 s after GO = %.2f m/s" % [
		c[0], _kind, c[2], "ok" if pass_kind else "FAIL", _speeds.get(_case, -1.0)])
	_start_frame = -1


func _summary() -> void:
	var base: float = _speeds[2]  # bogged = normal acceleration
	var burn: float = _speeds[0] / base
	var perf: float = _speeds[1] / base
	print("RATIOS vs normal: burnout %.2f (expect ~0.75), perfect %.2f (expect ~1.25)" % [burn, perf])
	print("AFTER LIFT + PRESS AGAIN: multiplier %.2f (expect 1.00), accel %.1f m/s^2 (normal ~11.4)" % [_relift_mult, _relift_rate])
	_ok = _ok and absf(burn - 0.75) < 0.05 and absf(perf - 1.25) < 0.05 and is_equal_approx(_relift_mult, 1.0)
	print("LAUNCH TEST: %s" % ("PASS" if _ok else "FAIL"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.cfg"))
