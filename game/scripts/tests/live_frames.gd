extends RefCounted
## Sólo para live_run con render real. Los tiempos se miden entre fotogramas
## dibujados, sin depender del reloj de la simulación ni del FPS de un segundo.
var _rig: Node
var _hud: CanvasLayer
var _previous := 0
var _samples := {}
var _panel := -1
var _cuts: Array[float] = []
var _panes: Array[String] = []
var _splash_until := 0
var resolution := ""


func watch(rig: Node, hud: CanvasLayer) -> bool:
	_rig = rig
	_hud = hud
	var root := rig.get_tree().root
	var target := OS.get_environment("ANE_RESOLUTION")
	if not target.is_empty():
		var dims := target.split("x")
		if dims.size()!=2 or int(dims[0])<=0 or int(dims[1])<=0:
			return false
		root.size = Vector2i(int(dims[0]),int(dims[1]))
	# Con escalado de Windows la textura lógica puede diferir del búfer
	# dibujado. Leer los píxeles una sola vez, antes de medir la campaña.
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		return false
	var size := image.get_size()
	resolution = "%dx%d" % [size.x,size.y]
	print("OUTPUT ",resolution," window=",root.size," canvas=",root.get_visible_rect().size,
			" 3D=",root.scaling_3d_scale," time_scale=",Engine.time_scale)
	if not target.is_empty() and (target!=resolution or root.size!=size or not is_equal_approx(root.scaling_3d_scale,1.)):
		return false
	root.size_changed.connect(func():
		if root.size!=size:
			push_error("Cambió la resolución de la campaña a "+str(root.size))
			root.get_tree().quit(1))
	RenderingServer.frame_post_draw.connect(_drawn)
	EventBus.trap_triggered.connect(_triggered)
	print("RENDERER ", RenderingServer.get_video_adapter_name(), " ",
			RenderingServer.get_current_rendering_method(), " ", rig.get_viewport().size,
			" vsync=", DisplayServer.window_get_vsync_mode(), " limit=", Engine.max_fps)
	return true


func reset() -> void:
	_samples.clear()
	_previous = 0
	_panel = -1
	_cuts.clear()
	_panes.clear()
	_splash_until = 0


func _triggered(id: String, _damage: float, _key: String, _at: Vector3) -> void:
	if id == "detergente" and _splash_until == 0:
		_splash_until = Time.get_ticks_usec() + 250000


func _drawn() -> void:
	if not is_instance_valid(_rig):
		return
	var phase := GameState.phase
	var intro := GameState.in_prologue and phase == GameState.PHASE_MENU
	if not intro and phase not in [GameState.PHASE_PREP, GameState.PHASE_SIEGE, GameState.PHASE_CLEANUP]:
		_previous = 0
		return
	var now := Time.get_ticks_usec()
	if intro and is_instance_valid(_hud._comic) and _panel != _hud._comic.panel:
		if _panel>=0 and _previous:
			var cut := snappedf((now-_previous)*.001,.001)
			_cuts.append(cut)
			print("CUT ",_panel," -> ",_hud._comic.panel," ",cut," ms")
		_panel = _hud._comic.panel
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
			# La vista previa se construye al empezar el gesto y la señal
			# trap_placed se emite al terminarlo. Medir el paso entero.
			if GameState.tutorial_active and GameState.tutorial_action == "trap_placed":
				_add("detergente_montaje", dt)
			if _previous < _splash_until:
				_add("detergente_impacto", dt)
			if _rig._split:
				_add("split", dt)
				if _panes.is_empty():
					for camera in [_rig._left_camera,_rig._other_camera]:
						var half: Vector2i = camera.get_viewport().size
						_panes.append("%dx%d" % [half.x,half.y])
					print("SPLIT ",_panes)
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
	if out.has("intro"):
		out.intro.cuts_ms = _cuts.duplicate()
	if out.has("split"):
		out.split.views = _panes.duplicate()
	return out
