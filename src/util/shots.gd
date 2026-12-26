extends Node
## Saves screenshots at the wall-clock times given by --at, then quits (tools/screenshot.sh).

signal taken

var _out := ""
var _times: Array[float] = []
var _start := 0


func _ready() -> void:
	_out = Args.value("shots")
	if _out == "":
		queue_free()
		return
	for t in Args.value("at", "3").split(","):
		_times.append(float(t))
	_start = Time.get_ticks_msec()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()


func _run() -> void:
	for i in _times.size():
		while (Time.get_ticks_msec() - _start) / 1000.0 < _times[i]:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path := _out
		if _times.size() > 1:
			path = _out.get_basename() + "_%d.%s" % [i + 1, _out.get_extension()]
		get_viewport().get_texture().get_image().save_png(path)
		var view := get_viewport().get_viewport_rid()
		print("shot %s  %d fps, gpu %.1f ms, cpu %.1f ms, %d draw calls" % [path, Engine.get_frames_per_second(),
			RenderingServer.viewport_get_measured_render_time_gpu(view), RenderingServer.viewport_get_measured_render_time_cpu(view),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		taken.emit()
	get_tree().quit()
