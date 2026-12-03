extends Label

var _frames: int = 0
var _elapsed: float = 0.0
var _last_usec: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_usec = Time.get_ticks_usec()
	text = "60 FPS"

func _process(_delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	var real_dt := float(now_usec - _last_usec) / 1000000.0
	_last_usec = now_usec
	_frames += 1
	_elapsed += real_dt
	if _elapsed < 0.5:
		return
	var fps := int(round(float(_frames) / maxf(_elapsed, 0.001)))
	text = "%d FPS" % fps
	_frames = 0
	_elapsed = 0.0
