extends RefCounted
## Sólo para live_run con render real. Los tiempos se miden entre fotogramas
## dibujados, sin depender del reloj de la simulación ni del FPS de un segundo.
var _rig: Node
var _previous := 0
var _samples := {}


func watch(rig: Node) -> void:
	_rig = rig
	RenderingServer.frame_post_draw.connect(_drawn)
	print("RENDERER ", RenderingServer.get_video_adapter_name(), " ",
			RenderingServer.get_current_rendering_method(), " ", rig.get_viewport().size,
			" vsync=", DisplayServer.window_get_vsync_mode(), " limit=", Engine.max_fps)


func reset() -> void:
	_samples.clear()
	_previous = 0


func _drawn() -> void:
	if not is_instance_valid(_rig):
		return
	var phase := GameState.phase
	var intro := GameState.in_prologue and phase == GameState.PHASE_MENU
	if not intro and phase not in [GameState.PHASE_PREP, GameState.PHASE_SIEGE, GameState.PHASE_CLEANUP]:
		_previous = 0
		return
	var now := Time.get_ticks_usec()
	if _previous:
		var dt := now - _previous
		if dt >= 100000:
			print("SLOW ", GameState.act, " ", phase, " ", dt*.001, " ms split=", _rig._split,
					" enemies=", _rig.get_tree().get_node_count_in_group("enemies"),
					" draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		if intro:
			_add("intro", dt)
		else:
			_add("total", dt)
			_add(phase, dt)
			if _rig._split:
				_add("split", dt)
	_previous = now


func _add(key: String, dt: int) -> void:
	if not _samples.has(key):
		_samples[key] = PackedInt32Array()
	_samples[key].append(dt)


func results() -> Dictionary:
	var out := {}
	for key in _samples:
		var times: PackedInt32Array = _samples[key]
		times.sort()
		var duration := 0
		var stalls := 0
		for us in times:
			duration += us
			if us > 50000:
				stalls += 1
		var n := times.size()
		out[key] = {"frames":n, "us":duration, "fps":snappedf(n*1e6/duration, .01),
				"p99_ms":snappedf(times[ceili(n*.99)-1]*.001, .01),
				"max_ms":snappedf(times[-1]*.001, .01), "over_50ms":stalls}
	return out
