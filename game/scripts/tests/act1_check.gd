extends Node
## Ejecutar en modo headless con --fixed-fps 60. Ver design/09-acto-1-y-defensa.md.

var errors: int = 0

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		errors += 1

func _ready():
	await get_tree().process_frame
	GameState.progress_file = ""
	GameState.unlocked_act = 1
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	ConfigLoader.game_config["tutorial"]["enabled"] = true
	EventBus.start_game_requested.emit()
	await get_tree().physics_frame
	InputRouter.set_coop_mode("2p_local")
	var m = main.get_node("Characters/Maximo")
	var c = main.get_node("Characters/Constantino")
	var door = main.find_child("DoorInteractable", true, false)
	var win = main.find_child("WindowInteractable", true, false)
	var director = get_tree().get_first_node_in_group("wave_director")
	await frames(4)
	var street = main.find_child("Neighborhood", true, false)
	var guide = main.get_node("TutorialDirector")
	check(GameState.tutorial_active and guide._current_index == 0, "inicio guiado")
	for n in 7:
		m.global_position += Vector3.FORWARD*0.45
		await frames(3)
	check(guide._current_index == 1, "movimiento")
	var arrival = main.get_node("PrototypeHUD/DesignLayer")
	check(arrival._arrival.is_visible_in_tree() and arrival._arrival_caption.text == tr("ARRIVAL_PAUSED"), "reloj visible durante la práctica")
	await tap("start_wave_now")
	check(GameState.phase == GameState.PHASE_PREP and director._prep_remaining == director._prep_duration, "sin descontar ni adelantar hasta el último paso")
	Input.action_press("sneak")
	Input.action_press("move_right")
	await frames(12)
	Input.action_release("move_right")
	Input.action_release("sneak")
	check(guide._current_index == 2, "sigilo")
	await tap("tool_use")
	check(guide._current_index == 3, "luz")
	var furniture = main.find_child("Furniture", true, false)
	furniture.get_node("Bookshelf/ContainerInteractable").interact(m)
	var chair = furniture.get_node("ChairWest/ChairInteractable")
	m.global_position = Vector3(2.84,0,.03)
	m._set_flashlight_enabled(true)
	await tap("interact")
	check(m.is_busy and not m.is_flashlight_on and not chair.can_interact(c),"reserva de la silla y linterna apagada")
	await frames(38)
	m.cancel_timed_action()
	check(m.is_flashlight_on and chair.can_interact(c) and not m.is_carrying_chair, "interrumpir devuelve la silla y la luz")
	await tap("interact")
	await frames(82)
	check(not m.is_flashlight_on and m.is_carrying_chair,"transporte a dos manos")
	await tap("tool_use")
	check(not m.is_flashlight_on, "no puede encender con las manos ocupadas")
	check(guide._current_index == 5 and m.is_carrying_chair, "mueble y silla")
	m.global_position = door.get_inside_position()
	m._handle_interact_action()
	await frames(110)
	check(m.is_flashlight_on and not m.is_carrying_chair,"liberar las manos recupera la luz")
	check(guide._current_index == 6 and door.is_barricaded, "traba puerta guiada")
	c.global_position = Vector3(2.5, 0, -4.8)
	await tap("p2_peek")
	check(guide._current_index == 7 and street._car.visible and director._enemies_container.get_child_count() == 0, "falsa alarma sin ladrones")
	await tap("cycle_trap")
	check(guide._current_index == 8, "selección")
	var target = guide._current_step.target_position
	m.global_position = Vector3(target[0], target[1], target[2])
	m.visual_root.rotation.y = 0.0
	check(m._find_nearest_interactable() == null, "la baliza de trampa no selecciona el ventanal")
	await tap("interact")
	await frames(140)
	check(guide._current_index == 9, "trampa")
	await tap("ability_1")
	check(m.is_hyperfocused, "hiperfoco")
	await frames(200)
	check(guide._current_index == 10, "plan")
	await tap("p2_ability_1")
	check(guide._current_index == 11, "chamuyo")
	check(c._face.weights[1] > .6 and m._face.weights[1] < .1,"burla propia de Constantino")
	await tap("ability_2")
	check(guide._current_index == 12, "cómica")
	m.global_position = Vector3(-5.35,0,1.48)
	var before: Vector3 = m.global_position
	await tap("interact")
	check(not m.is_hidden and m.hide_motion != null and before.distance_to(m.global_position) < .32, "aproximación al sillón")
	await frames(150)
	check(m.is_hidden and m.global_position.z > 3, "detrás del respaldo")
	await tap("interact")
	await frames(150)
	check(not m.is_hidden and not m.collision_shape.disabled and before.distance_to(m.global_position) < .08, "salida del sillón")
	furniture.get_node("TvStand/RadioInteractable").interact(m)
	check(guide._current_index == 14, "escondite y radio")
	m.global_position = furniture.get_node("SchoolBackpack/BackpackInteractable").global_position
	await tap("interact")
	await frames(95)
	check(m.has_backpack and guide._current_index == 15, "mochila en la guía")
	m.global_position = furniture.get_node("DogBiscuitPlate/TiimoItemInteractable").global_position
	await tap("interact")
	await frames(50)
	await tap("interact")
	await frames(50)
	check(GameState.tiimo_bond_level == 1 and guide._current_index == 16, "vínculo con Tiimo")
	var dog = main.get_node("Tiimo")
	await press_key(KEY_I)
	check(guide._current_index == 17 and dog._caller == c and c._ability1_cd <= 0., "I llama a Tiimo con P2 sin activar chamuyo")
	guide._activate_step(16)
	InputRouter.set_coop_mode("1p")
	InputRouter.set_active_character("maximo")
	await press_key(KEY_I)
	check(guide._current_index == 17 and dog._caller == m and not m.is_hyperfocused, "I en solitario avanza sin activar hiperfoco")
	guide._activate_step(16)
	await press_key(KEY_V)
	check(guide._current_index == 17 and dog._caller == m, "llamado a Tiimo con V")
	InputRouter.set_coop_mode("2p_local")
	InputRouter._pad_hints = {"maximo":false, "constantino":false}
	await tap("toggle_notebook")
	await tap("toggle_notebook")
	check(guide._current_index == 18 and GameState.tutorial_can_start_wave, "cuaderno y fin de la guía")
	check(director._prep_remaining < director._prep_duration and arrival._arrival_caption.text == tr("ARRIVAL_IN"), "reloj en marcha al terminar las prácticas")
	await tap("toggle_notebook")
	var frozen: float = director._prep_remaining
	await frames(14)
	check(frozen == director._prep_remaining, "el cuaderno pausa el reloj")
	await tap("toggle_notebook")
	director._prep_remaining = 9.85
	await frames(4)
	check(arrival._arrival_clock.text == "00:10" and arrival._arrival_caption.text == tr("ARRIVAL_SOON"), "aviso de los diez segundos")
	director._prep_remaining = .06
	await frames(8)
	check(GameState.phase == GameState.PHASE_SIEGE and not arrival._arrival.visible and not GameState.tutorial_active and GameState.tutorial_completed_once and director._spawned_count == 1, "inicio automático una sola vez y cierre de la guía")
	# El intervalo del segundo novato depende de la dificultad y del modo.
	# A los tres segundos de su llegada todavía debe resistir la silla.
	await frames(ceili((director._spawn_timer + 3.0) * Engine.physics_ticks_per_second))
	var enemies = main.get_node("EnemiesContainer")
	check(GameState.tutorial_completed_once and enemies.get_child_count() == 2 and door.is_barricaded and win.is_open, "asedio con barrera")
	var break_in: float = door.barricade_remaining + door._entry_open_seconds
	await frames(ceili(break_in * Engine.physics_ticks_per_second) + 5)
	check(door.is_open and not door.is_barricaded and enemies.get_child_count() == 2, "ingreso tras vencer la barrera")

	EventBus.restart_act_requested.emit()
	await frames(6)
	var hud = main.get_node("PrototypeHUD")
	var panel = hud.get_node("DesignLayer")
	var skills = panel._skills_header.text
	var cycle = hud._tutorial_description("TIP_CYCLE")
	check("[Z / K]" in cycle and "[X]" not in cycle, "teclas de ambos jugadores")
	m.global_position = Vector3(-0.4, 0, -1.32)
	c.global_position = Vector3(-0.4, 0, 1.32)
	m.visual_root.rotation.y = -PI/2
	c.visual_root.rotation.y = -PI/2
	m._handle_interact_action()
	c._handle_interact_action()
	check(m.trap_place_seconds("bolitas")>c.trap_place_seconds("bolitas"), "duraciones por dueño")
	await frames(90)
	var traps = director._traps_container.get_children()
	check(traps.size() == 2, "dos trampas a la vez")
	for trap in traps:
		var precise: bool = trap.placer_id == "maximo"
		check(is_equal_approx(trap.notice_chance, 0.06 if precise else 0.36), "camuflaje "+trap.placer_id)
		check(trap._scatter.batch.instance_count == (32 if precise else 42), "partículas "+trap.trap_id)
	m._set_flashlight_enabled(false)
	c._set_flashlight_enabled(false)
	await frames(410)
	check(m.dark_adaptation>0.99 and c.dark_adaptation>0.99 and not GameState.power_on, "adaptación sin luz")
	check(m.dark_vision_fill.light_energy>0.1 and m.dark_vision_fill.omni_range<3, "alcance local")
	await tap("ability_1")
	check(m.is_hyperfocused and m.dark_vision_fill.omni_range<1.1 and not panel._tunnel.visible, "hiperfoco local en cooperativo")
	await tap("move_up")
	await tap("p2_move_down")
	check(not m.is_hyperfocused and panel._skills_header.text == skills, "cancelación y panel estable")
	EventBus.start_wave_requested.emit()
	street._car_at = 0.1
	street._flash_at = 1.2
	await frames(25)
	check(street._car.visible and not GameState.power_on, "auto y apagón")
	var t = director._enemies_container.get_child(0)
	t.flashlight_remaining = 0.07
	await frames(15)
	check(t._face.skin != null and t._face.skin.mesh.get_blend_shape_count() == 5, "gestos faciales del novato")
	check(not t.torch_lit() and not t.vision_cone_mesh.visible and t.sight_distance()<2.2, "sin pilas")
	await frames(52)
	check(GameState.power_on and m.dark_adaptation<0.1 and t.sight_distance()>3, "luz temporal")
	await frames(180)
	check(not GameState.power_on and not street._car.visible and not street._sweep.visible, "vuelve el corte")
	EventBus.restart_act_requested.emit()
	await frames(3)
	EventBus.start_wave_requested.emit()
	street._flash_at = 0.01
	await frames(6)
	check(GameState.power_on, "segundo destello")
	EventBus.restart_act_requested.emit()
	await frames(4)
	check(not GameState.power_on and not street._car.visible, "reinicio durante destello")
	# Acomodar la escena para verificar la visión de Máximo sin la IA de por medio.
	EventBus.start_wave_requested.emit()
	await frames(3)
	t = director._enemies_container.get_child(0)
	t.set_physics_process(false)
	t.flashlight_remaining = 0.0
	t.global_position = Vector3(0.2, 0, -2)
	m.global_position = Vector3(0.2, 0, 2)
	c.global_position = Vector3(-0.4, 0, 1)
	m.visual_root.rotation.y = 0
	c.visual_root.rotation.y = 0
	m._set_flashlight_enabled(false)
	c._set_flashlight_enabled(false)
	await frames(4)
	check(not m._can_sketch(t), "sin retrato a oscuras a cuatro metros")
	c._set_flashlight_enabled(true)
	await frames(4)
	check(m._can_sketch(t), "Constantino ilumina el retrato")
	m._trigger_ability_1()
	await frames(8)
	c._set_flashlight_enabled(false)
	await frames(8)
	check(not m.is_hyperfocused and not t.is_sketched, "perder de vista cancela el retrato")
	EventBus.restart_act_requested.emit()
	await frames(5)
	InputRouter.set_coop_mode("2p_local")
	for twin: BaseCharacter in [m,c]:
		await close_entry(twin,door)
		await close_entry(twin,win)
		twin.global_position = Vector3(0,0,2)
	print("CHECKS ERRORS ", errors)
	get_tree().quit(errors)


func close_entry(twin: BaseCharacter, entry: InteractiveEntry) -> void:
	entry.reset_interactable()
	entry.advance_breach(null,4.)
	twin.global_position = entry.get_inside_position()
	await frames(2)
	twin._handle_interact_action()
	var samples := {"frames":0,"near":0,"miss":0.,"pivot":0.,"travel":0.,"start":Vector3.ZERO}
	var sk := twin._skeleton
	# Tomar la pose después de los modificadores, antes de que el motor la restaure.
	var measure := func() -> void:
		if twin._busy_item!=entry or twin.get_busy_progress()<.53 or twin.get_busy_progress()>.8:
			return
		var contacts: Dictionary = twin._retarget_animator.overlay.contacts
		for side in ["Left","Right"]:
			if contacts.get(side,{}).get("weight",0.)<.95:
				return
			if side=="Right":
				var handle: Vector3 = entry.handle_position() if entry.is_door else entry._grips[1].global_position
				if samples.frames==0:
					samples.start = handle
				samples.travel = maxf(samples.travel,handle.distance_to(samples.start))
				samples.pivot = maxf(samples.pivot,handle.distance_to(contacts[side].target))
			var ph := twin._retarget_animator.overlay.hands[side].physics
			samples.miss = maxf(samples.miss,maxf(absf(ph.gap),ph.depth))
			if ph.touching>0:
				samples.near += 1
		samples.frames += 1
	sk.skeleton_updated.connect(measure)
	await frames(90)
	sk.skeleton_updated.disconnect(measure)
	var label := twin.character_id+" "+entry.entry_id
	check(not entry.is_open and not twin.is_busy,"cierre "+label)
	check(samples.frames>=10 and samples.pivot<.04 and samples.travel>.06,"recorrido del agarre "+label)
	check(samples.miss<.0065 and samples.near>=samples.frames*1.8,"contacto de ambas manos en movimiento %s %.4f m"%[label,samples.miss])
	if not entry.is_door:
		var start := entry._grips[1].global_position
		twin._handle_interact_action()
		await frames(38)
		twin.cancel_timed_action()
		check(not entry.is_latched and entry._grips[1].global_position.is_equal_approx(start),"interrumpir la traba "+label)
		twin._handle_interact_action()
		await frames(65)
		check(entry.is_latched and entry._grips[1].global_position.distance_to(start)>.03,"giro de manivela "+label)


func frames(count: int):
	for i in count:
		await get_tree().physics_frame

func press_key(key: Key) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = down
		Input.parse_input_event(ev)
		await frames(3)


func tap(action: String):
	Input.action_press(action)
	await frames(4)
	Input.action_release(action)
	await frames(4)
