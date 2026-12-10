extends SceneTree
## Best-time saving:
##   godot --headless --script res://tests/save_test.gd
## Uses its own save file and deletes it afterwards.

const PATH := "user://test_save.cfg"


func _initialize() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	var ok := true
	var s := SaveData.new(PATH)
	ok = _check("no best at first", not s.has_best("c1") and s.best_time("c1") == INF) and ok
	ok = _check("first finish is a best", s.record_time("c1", 60.0)) and ok
	ok = _check("slower run is not", not s.record_time("c1", 62.0)) and ok
	ok = _check("faster run is", s.record_time("c1", 58.5)) and ok
	ok = _check("courses are separate", not SaveData.new(PATH).has_best("c2")) and ok
	var reopened := SaveData.new(PATH)  # like closing and reopening the app
	ok = _check("best survives reload (58.50)", is_equal_approx(reopened.best_time("c1"), 58.5)) and ok
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	print("SAVE TEST: %s" % ("PASS" if ok else "FAIL"))
	quit()


func _check(what: String, cond: bool) -> bool:
	print("  %s %s" % ["ok  " if cond else "FAIL", what])
	return cond
