class_name SaveData
extends RefCounted
## Persistent player data: best total time per course, kept in a small
## ConfigFile in the app's private storage (user://), so it survives closing
## and reopening the app.

const SECTION := "best_times"

var path: String
var _cfg := ConfigFile.new()


func _init(save_path := "user://save.cfg") -> void:
	path = save_path
	_cfg.load(path)  # a missing file just means no data yet


func has_best(course_id: String) -> bool:
	return _cfg.has_section_key(SECTION, course_id)


## Best total time (time + penalties) for the course, or INF if none yet.
func best_time(course_id: String) -> float:
	return _cfg.get_value(SECTION, course_id, INF)


## Records a finished run's total. Returns true (and saves) if it's a new best.
func record_time(course_id: String, total: float) -> bool:
	if total >= best_time(course_id):
		return false
	_cfg.set_value(SECTION, course_id, total)
	_cfg.save(path)
	return true
