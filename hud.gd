extends CanvasLayer
## Go button, 2..1 countdown, speed readout and reset.

@export var car_path: NodePath

var _run_id := 0

@onready var _car := get_node(car_path)
@onready var _go_button: Button = $GoButton
@onready var _reset_button: Button = $ResetButton
@onready var _countdown: Label = $CountdownLabel
@onready var _speed_label: Label = $SpeedLabel


func _ready() -> void:
	_go_button.pressed.connect(_on_go)
	_reset_button.pressed.connect(_on_reset)
	_countdown.hide()


func _process(_delta: float) -> void:
	_speed_label.text = "%d km/h" % roundi(absf(_car.forward_speed()) * 3.6)


func _on_go() -> void:
	_run_id += 1
	var run := _run_id
	_go_button.hide()
	_countdown.show()
	for n in ["2", "1"]:
		_countdown.text = n
		await get_tree().create_timer(1.0).timeout
		if run != _run_id:
			return
	_countdown.text = "GO!"
	_car.start_driving()
	await get_tree().create_timer(0.6).timeout
	if run == _run_id:
		_countdown.hide()


func _on_reset() -> void:
	_run_id += 1  # cancels any countdown in progress
	_car.reset_to_start()
	_countdown.hide()
	_go_button.show()
