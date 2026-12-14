extends CanvasLayer
## Timer, hit count, speed, countdown, results panel, Go/Restart buttons, and
## the gear menu (Reset, New course).

@export var race_path: NodePath

@onready var _race := get_node(race_path)
@onready var _timer_label: Label = $TimerLabel
@onready var _hits_label: Label = $HitsLabel
@onready var _speed_label: Label = $SpeedLabel
@onready var _best_label: Label = $BestLabel
@onready var _countdown: Label = $CountdownLabel
@onready var _hit_flash: Label = $HitFlash
@onready var _launch_label: Label = $LaunchLabel
@onready var _go_button: Button = $GoButton
@onready var _gear_button: Button = $GearButton
@onready var _menu: Control = $Menu
@onready var _results: Control = $Results
@onready var _result_title: Label = $Results/VBox/Title
@onready var _result_reason: Label = $Results/VBox/Reason
@onready var _result_time: Label = $Results/VBox/Time
@onready var _result_hits: Label = $Results/VBox/Hits
@onready var _result_total: Label = $Results/VBox/Total
@onready var _result_best: Label = $Results/VBox/Best
@onready var _restart_button: Button = $Results/VBox/RestartButton
@onready var _new_course_button: Button = $Results/VBox/NewCourseButton
@onready var _course_label: Label = $CourseLabel
@onready var _help_button: Button = $HelpButton
@onready var _tips: Control = $Tips


func _ready() -> void:
	_go_button.pressed.connect(_race.start)
	# Gear menu: Reset (same course) and New course.
	_gear_button.pressed.connect(func() -> void: _menu.visible = not _menu.visible)
	$Menu/VBox/ResetButton.pressed.connect(func() -> void:
		_menu.hide()
		_race.restart())
	$Menu/VBox/NewCourseButton.pressed.connect(func() -> void:
		_menu.hide()
		_race.new_course())
	# Element tests: a blank course with only that element.
	var tests := {
		"SlalomTest": _race.course.SLALOM_TEST,
		"GateTest": _race.course.GATE_TEST,
		"SweeperTest": _race.course.SWEEPER_TEST,
		"LaydownTest": _race.course.LAYDOWN_TEST,
		"ChicagoTest": _race.course.CHICAGO_TEST,
	}
	for button: String in tests:
		var seed: int = tests[button]
		get_node("Menu/VBox/Tests/" + button).pressed.connect(func() -> void:
			_menu.hide()
			_race.new_course(seed))
	_restart_button.pressed.connect(_race.restart)
	_new_course_button.pressed.connect(func() -> void: _race.new_course())
	_help_button.pressed.connect(_tips.show)
	$Tips/VBox/OkButton.pressed.connect(_tips.hide)
	_race.state_changed.connect(_on_state_changed)
	_race.countdown.connect(_on_countdown)
	_race.penalty_added.connect(_on_penalty_added)
	_race.finished.connect(_on_finished)
	_race.did_not_finish.connect(_on_did_not_finish)
	_race.launched.connect(_on_launched)
	_hit_flash.hide()
	_launch_label.hide()
	_on_state_changed(_race.state)


func _process(_delta: float) -> void:
	_timer_label.text = "%.2f" % _race.elapsed
	_speed_label.text = "%d mph" % roundi(absf(_race.car.forward_speed()) * 2.23694)  # m/s to mph


func _on_state_changed(state: int) -> void:
	_go_button.visible = state == _race.State.READY
	var over: bool = state == _race.State.FINISHED or state == _race.State.DNF
	_results.visible = over
	_help_button.visible = over
	_tips.hide()
	_menu.hide()
	if state == _race.State.READY:
		_launch_label.hide()
	if state == _race.State.READY or over:
		_countdown.hide()
	if state == _race.State.READY:
		_hits_label.text = ""
		var seed: int = _race.course.course_seed
		_course_label.text = _race.course.TEST_NAMES[seed] if _race.course.is_test_course() else "Course #%d" % seed
		var best: float = _race.best_time()
		_best_label.text = "Best  %.2f" % best if best < INF else ""


func _on_countdown(text: String) -> void:
	_countdown.text = text
	_countdown.show()
	if text == "GO!":
		await get_tree().create_timer(0.6).timeout
		if _countdown.text == "GO!":
			_countdown.hide()


func _on_launched(kind: String) -> void:
	var text: String = {"burnout": "Burnout launch", "perfect": "Perfect launch", "bogged": "Bogged launch"}.get(kind, "")
	if text.is_empty():
		return
	_launch_label.text = text
	_launch_label.show()
	await get_tree().create_timer(1.2).timeout
	if _launch_label.text == text:
		_launch_label.hide()


func _on_penalty_added(hits: int) -> void:
	_hits_label.text = "+%d s  (%d %s)" % [hits * _race.PENALTY_SECONDS, hits, "hit" if hits == 1 else "hits"]
	_hit_flash.show()
	_hit_flash.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_property(_hit_flash, "modulate:a", 0.0, 0.8)
	tween.tween_callback(_hit_flash.hide)


func _on_finished(time: float, hits: int, total: float) -> void:
	_result_title.text = "FINISH"
	_result_reason.hide()
	_result_time.text = "Time   %.2f" % time
	_result_hits.text = "Hits   %d  (+%d s)" % [hits, hits * _race.PENALTY_SECONDS]
	_result_total.text = "Total  %.2f" % total
	_result_best.remove_theme_color_override("font_color")
	if _race.last_was_best:
		_result_best.add_theme_color_override("font_color", Color(1, 0.84, 0.2))
		if _race.previous_best < INF:
			_result_best.text = "NEW BEST!  (was %.2f)" % _race.previous_best
		else:
			_result_best.text = "NEW BEST!"
	else:
		_result_best.text = "Best  %.2f" % _race.best_time()


func _on_did_not_finish(time: float, hits: int, reason: String) -> void:
	_result_title.text = "Offcourse"
	# The title already says it for leaving the paving; explain the other case.
	_result_reason.text = reason
	_result_reason.visible = reason != "Off course"
	_result_time.text = "Time   %.2f" % time
	_result_hits.text = "Hits   %d  (DNF)" % hits
	_result_total.text = "Total  DNF"
	_result_best.remove_theme_color_override("font_color")
	var best: float = _race.best_time()
	_result_best.text = "Best  %.2f" % best if best < INF else ""
