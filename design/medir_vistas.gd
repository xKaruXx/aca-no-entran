extends SceneTree
## Comparación en el PCK real. Las vistas son independientes de la campaña.
## Usar --main-pack juego.pck --disable-vsync --script <ruta absoluta de este archivo>.
var rig
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func measure(key: String, split: bool) -> void:
	# Esperar a que terminen la interpolación de las cámaras, el encendido
	# de las luces y la compilación inicial de las variantes de material.
	var warmup := Time.get_ticks_usec()
	while Time.get_ticks_usec() - warmup < 1800000:
		await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var previous := start
	var frames := PackedInt32Array()
	var calls := 0
	var primitives := 0
	while previous - start < 5000000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames.append(now-previous)
		previous = now
		calls += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if rig._split != split:
			push_error("Cambio de cámara durante "+key)
			failures += 1
			return
	var n := frames.size()
	frames.sort()
	print("VISTA ",JSON.stringify({"vista":key,"frames":n,
			"fps":snappedf(n*1e6/(previous-start),.01),"p99_ms":snappedf(frames[ceili(n*.99)-1]*.001,.01),
			"draws":roundi(float(calls)/n),"primitives":roundi(float(primitives)/n)}))
	# Leer la salida real fuera del intervalo medido. Con canvas_items el
	# tamaño lógico de la textura puede diferir de sus píxeles.
	var image := root.get_texture().get_image()
	var size := image.get_size()
	if "--1080p" in OS.get_cmdline_user_args() and size!=Vector2i(1920,1080):
		failures += 1
		push_error("La ventana no alcanzó 1920 × 1080")
	var views: Array[Vector2i] = []
	if split:
		for eye in [rig._left_camera,rig._other_camera]:
			views.append(eye.get_viewport().get_texture().get_image().get_size())
		if views[0].x+views[1].x!=size.x or views[0].y!=size.y or views[1].y!=size.y:
			failures += 1
			push_error("Las dos vistas no alcanzan la resolución de la ventana")
	print("SALIDA ",key," ",size," cámaras ",views)
	var folder := OS.get_environment("ANE_VISTAS")
	if not folder.is_empty():
		var err := image.save_png(folder.path_join(key+".png"))
		if err != OK:
			failures += 1


func run() -> void:
	var args := OS.get_cmdline_args()
	if DisplayServer.get_name()=="headless" or args.has("--fixed-fps") or args.has("--disable-render-loop"):
		push_error("Esta prueba requiere reloj normal y render activo.")
		quit(1)
		return
	if "--1080p" in OS.get_cmdline_user_args():
		root.size = Vector2i(1920,1080)
	seed(7615)
	var state = root.get_node("GameState")
	var bus = root.get_node("EventBus")
	var input = root.get_node("InputRouter")
	root.get_node("ConfigLoader").game_config.tutorial.enabled = false
	state.progress_file = ""
	state.unlocked_act = 6
	input.set_coop_mode("1p")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	rig = main.get_node("CameraRig")
	state.act = 6
	bus.start_game_requested.emit()
	print("GPU ",RenderingServer.get_video_adapter_name()," ",root.size," vsync=",DisplayServer.window_get_vsync_mode())
	await measure("solo",false)
	input.set_coop_mode("2p_local")
	main.get_node("Characters/Maximo").global_position = Vector3(-5.94,0,-.54)
	main.get_node("Characters/Constantino").global_position = Vector3(76,0,0)
	await measure("separados",true)
	bus.power_restored_changed.emit(true)
	await measure("con_luz",true)
	main.queue_free()
	for i in 8: await process_frame
	quit(failures)
