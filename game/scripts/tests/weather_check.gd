extends Node
## Desde scenes/tests/weather_check.tscn con --headless --fixed-fps 60.
var errors := 0
var count := 0
var cues: Array[String] = []


func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		errors += 1
		print("FAIL ", label)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func check_tracks(storm, twin: BaseCharacter, dog: TiimoDog) -> void:
	var marks: MultiMesh = storm.tracks.multimesh
	storm.next_flash = INF
	# Dos teclas diagonales de la cámara isométrica equivalen a avanzar en -Z.
	twin.global_position = Vector3(4.5, 0., 13.)
	Input.action_press("move_up")
	Input.action_press("move_right")
	await frames(25)
	check(marks.visible_instance_count == 0, "los zapatos secos no manchan la cocina")
	twin.global_position = Vector3(4.5, 0., 18.5)
	await frames(35)
	var before := marks.visible_instance_count
	check(before > 0, "apoyos en el patio mojado")
	await frames(44)
	Input.action_release("move_up")
	Input.action_release("move_right")
	check(twin.global_position.z < 15. and marks.visible_instance_count > before, "huellas al entrar en la cocina")
	await frames(18)
	before = marks.visible_instance_count
	await frames(12)
	check(marks.visible_instance_count == before, "quieto no vuelve a estampar las suelas")
	dog.global_position = Vector3(4., 0., 19.)
	dog._target_pos = Vector3(4.1, 0., 14.5)
	dog._has_move_target = true
	await frames(46)
	check(marks.visible_instance_count > before + 5, "las patas de Tiimo dejan rastro al trotar")
	GameState.set_notebook_open(true)
	before = marks.visible_instance_count
	var paused: float = storm.tracks._time
	await frames(10)
	check(marks.visible_instance_count == before and storm.tracks._time == paused, "el cuaderno congela las huellas")
	GameState.set_notebook_open(false)
	dog._on_restart_act_requested()
	storm._process(storm.tracks.LIFE + .01)
	check(marks.visible_instance_count == 0, "el agua se evapora sin dejar marcas permanentes")


func _ready() -> void:
	# Probar la pausa también con el controlador de audio sin salida.
	OS.set_environment("ANE_TEST_AUDIO","1")
	await frames(1)
	GameState.progress_file = ""
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode("2p_local")
	InputRouter.joypad_deadzone = 2.
	GameState.act = 6
	GameState.unlocked_act = 6
	EventBus.start_game_requested.emit()
	EventBus.onomatopoeia_requested.connect(func(id: String, _pos: Vector3, _color: Color): cues.append(id))
	await frames(12)
	var street = get_tree().get_first_node_in_group("neighborhood")
	var lamp: SpotLight3D = main.get_node("BlackoutEnvironment/WindowMoonSpot")
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	var view = main.find_child("WindowView", true, false)
	var baseline := lamp.light_energy
	var storm = street.storm
	check(is_instance_valid(storm) and storm.elapsed > 0., "tormenta desde la preparación")
	check(get_tree().get_node_count_in_group("wind_exposed") > 12, "vegetación, telas y cortina")
	check(get_tree().get_node_count_in_group("window_moonlight") > 1, "ventanas de la casa")
	storm.next_flash = storm.elapsed
	await frames(12)
	check(storm.light > .9 and lamp.light_energy > baseline * 6., "un relámpago ilumina el piso")
	check(not GameState.power_on and not cues.has("EVENT_THUNDER"), "sin electricidad ni trueno simultáneo")
	GameState.set_notebook_open(true)
	var paused_time: float = storm.elapsed
	await frames(16)
	check(storm.elapsed == paused_time and storm._drops.stream_paused, "el cuaderno congela también el audio")
	GameState.set_notebook_open(false)
	await frames(58)
	check(storm.light == 0. and lamp.light_energy == baseline, "ventanas normales después de un segundo")
	await frames(140)
	check(cues.count("EVENT_THUNDER") == 1, "un solo trueno diferido")
	EventBus.power_restored_changed.emit(true)
	storm.next_flash = storm.elapsed
	await frames(12)
	check(storm.light == 0. and storm.next_flash > storm.elapsed, "el destello espera al apagón")
	EventBus.power_restored_changed.emit(false)
	await check_tracks(storm, m, main.get_node("Tiimo"))
	street._draw.seed = 71
	var last := ""
	for i in 2:
		var seen := []
		for j in street.SURPRISES.size():
			var choice: String = street._next_event()
			check(choice != last and choice not in seen, "sorteo sin repeticiones")
			last = choice
			seen.append(choice)
	EventBus.start_wave_requested.emit()
	check(GameState.phase == GameState.PHASE_SIEGE and get_tree().has_group("enemies"), "empieza la oleada real")
	check(street.storm == storm, "la tormenta continúa durante el asedio")
	check(street._car_at == INF and street._flash_at == INF and street._event_at < INF, "una sorpresa por oleada")
	street._event_at = INF
	m.global_position = Vector3(2.5, 0., -4.8)
	await frames(43)
	check(storm.tracks.multimesh.visible_instance_count >= 2, "botas en el camino al ventanal")
	m.battery_level = 39.
	m._set_flashlight_enabled(true)
	c.battery_level = 78.
	c._set_flashlight_enabled(true)
	street._surprise = "battery"
	street._run_event()
	check(m.battery_level == 12. and c.battery_level == 78., "pilas bajas afectan una sola linterna en uso")
	var remote := main.find_child("BatteryInteractable", true, false) as InteractiveBattery
	check(remote.interact(m) and m.battery_level > 26., "el control recarga la linterna")
	remote._uses_remaining = 0
	m.battery_level = 35.
	street._run_event()
	check(m.battery_level == 35. and is_finite(street._car_at), "sin repuesto pasa el auto en su lugar")
	street._car_at = INF
	var wave = main.get_node("WaveDirector")
	wave._spawn_next_thief()
	street._surprise = "neighbor"
	street._run_event()
	check(not street.visitor and is_finite(street._event_at), "la visita espera al ladrón de la puerta")
	for thief: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		thief.queue_free()
	await frames(2)
	for kind in ["neighbor", "delivery"]:
		street._surprise = kind
		street._run_event()
		var actor = street.visitor
		var before: int = storm.tracks.multimesh.visible_instance_count
		await frames(32)
		check(storm.tracks.multimesh.visible_instance_count >= before + 2, "huellas de la visita " + kind)
		actor.set_process(false)
		actor._process(actor.RING+.1-actor.elapsed)
		check(cues.has("EVENT_KNOCK" if kind == "neighbor" else "EVENT_BUZZ"), "llamado de " + kind)
		actor.identify()
		check(not actor.identified, "identidad reservada hasta la espera")
		actor._process(3.48)
		m.fear_level = 38.
		c.fear_level = 39.
		Input.action_press("peek")
		await frames(4)
		check(actor.identified and view.visible and view._caption.text.ends_with(tr(actor.caption())), "cámara y diálogo " + kind)
		check(m.fear_level < 28. and c.fear_level < 29., "alivio para ambos")
		var fear := m.fear_level
		actor.identify()
		check(m.fear_level == fear, "sin alivio repetido")
		Input.action_release("peek")
		actor._process(actor.END)
		await frames(3)
		check(not is_instance_valid(actor) and not view._image.visible, "se retira " + kind)
	storm.next_flash = storm.elapsed
	await frames(9)
	EventBus.return_to_menu_requested.emit()
	await frames(3)
	check(street.storm == null and lamp.light_energy == baseline, "sin tormenta residual en menú")
	GameState.act = 1
	EventBus.start_game_requested.emit()
	await frames(4)
	EventBus.start_wave_requested.emit()
	check(not street.storm and street._event_at == INF and street._car_at < INF and street._flash_at < INF, "el tutorial conserva auto y electricidad")
	# Dejar que se apague el ambiente antes de cerrar el mezclador.
	await frames(18)
	print("WEATHER CHECKS ", count, " ERRORS ", errors)
	get_tree().quit(int(errors != 0))
