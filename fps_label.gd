extends Label

## Debug-only FPS counter, kept in every phase so frame drops show up immediately.


func _ready() -> void:
	visible = OS.is_debug_build()


func _process(_delta: float) -> void:
	text = "FPS: %d" % Engine.get_frames_per_second()
