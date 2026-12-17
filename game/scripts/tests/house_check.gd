extends Node
## Prueba de integración. Las transiciones y las interacciones pasan por los actores del juego.
## ANE_ROUTE_PLAYERS=1 prueba el cambio de gemelo. Con 2 se inyectan dos mandos.
const PADS: Array[int] = [9,13]
var solo := OS.get_environment("ANE_ROUTE_PLAYERS")=="1"
var errors := 0
var checks := 0


func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		print("FAIL ", message)
		errors += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _tap_key(code: Key) -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		await frames(2)


func _move(device: int, x: float) -> void:
	var stick := InputEventJoypadMotion.new()
	stick.device = device
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = x
	Input.parse_input_event(stick)
	Input.flush_buffered_events()


func _check_controls(m: BaseCharacter,c: BaseCharacter) -> void:
	var first := m.global_position
	var second := c.global_position
	if solo:
		await _tap_key(KEY_2)
		check(c.is_controlled and not m.is_controlled,"control de Constantino en solitario")
		_move(PADS[0],1.)
	else:
		check(c.is_controlled and m.is_controlled,"dos controles activos")
		_move(PADS[0],-1.)
		_move(PADS[1],1.)
	await frames(8)
	_move(PADS[0],0.)
	_move(PADS[1],0.)
	await frames(2)
	check(c.global_position.distance_to(second)>.08,"la palanca mueve a Constantino")
	if solo:
		check(m.global_position.distance_to(first)<.05,"Máximo espera sin mando")
		await _tap_key(KEY_1)
		check(m.is_controlled and not c.is_controlled,"devolver el mando a Máximo")
		_move(PADS[0],-1.)
		await frames(8)
		_move(PADS[0],0.)
		await frames(2)
	check(m.global_position.distance_to(first)>.08,"la palanca mueve a Máximo")
	check((m.global_position-first).dot(c.global_position-second)<0.,"direcciones independientes")


func _ready() -> void:
	await get_tree().process_frame
	var temporary := FileAccess.create_temp(FileAccess.READ_WRITE, "aca-campana-", "cfg", false)
	if not temporary:
		push_error("No se pudo aislar la prueba de campaña.")
		get_tree().quit(1)
		return
	# Al asignar progress_file se carga la partida. El archivo temporal vacío
	# parecería una partida dañada y bloquearía el guardado de los seis actos.
	var path := temporary.get_path_absolute()+".partida.cfg"
	temporary.close()
	GameState.progress_file = path
	check(not GameState.save_problem and not GameState.has_campaign,"partida temporal limpia")
	GameState.unlocked_act = 1
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var w = main.get_node("WaveDirector")
	var hud = main.get_node("PrototypeHUD")
	var m = main.get_node("Characters/Maximo")
	var c = main.get_node("Characters/Constantino")
	ConfigLoader.game_config["tutorial"]["enabled"] = false
	InputRouter._pad_source = func(): return PADS
	InputRouter.set_coop_mode("1p" if solo else "2p_local")
	if solo:
		InputRouter.set_partner_mode(InputRouter.PARTNER_STAY)
	hud._select_act(6)
	check(hud._selected_act == 1 and hud._menu_act_labels[5].disabled,"casa cerrada al empezar")
	hud._select_act(1)
	hud._on_menu_play_pressed()
	await frames(18)
	check(GameState.in_prologue and GameState.phase == GameState.PHASE_MENU and not hud._main_menu_overlay.visible,"prólogo antes de preparar")
	var stage = hud._comic.stage
	check(is_instance_valid(stage) and stage.own_world_3d and stage.actors.size()==4,"despedida en un mundo aparte")
	if is_instance_valid(stage):
		for id in ["mama","papa"]:
			var sk = stage.actors[id].find_children("*","Skeleton3D",true,false)[0]
			check(sk.find_bone("Head")>=0 and sk.find_bone("RightMiddleProximal")>=0 and sk.find_bone("LeftMiddleProximal")>=0,"cabeza y manos de "+id)
			check(stage.faces[id].skin != null and stage.faces[id].skin.get_blend_shape_count()==2,"diálogo y parpadeo de "+id)
		check(stage.players.mama.current_animation=="agree","clip original de mamá")
		await frames(252)
		check(stage.players.papa.current_animation=="familia/Idle_Talking" and stage.players.mama.current_animation=="familia/Idle","papá toma la palabra")
	var next := InputEventJoypadButton.new()
	next.button_index = JOY_BUTTON_A
	next.pressed = true
	Input.parse_input_event(next)
	await frames(18)
	check(hud._comic.panel == 1 and GameState.phase == GameState.PHASE_MENU,"A pasa de viñeta")
	check(not is_instance_valid(stage) and hud._comic.stage.panel == 1,"se liberan la escena y la cámara de la despedida")
	next.pressed = false
	Input.parse_input_event(next)
	var skip := InputEventKey.new()
	skip.keycode = KEY_ESCAPE
	skip.pressed = true
	Input.parse_input_event(skip)
	await frames(5)
	skip.pressed = false
	Input.parse_input_event(skip)
	check(not GameState.in_prologue and GameState.phase == GameState.PHASE_PREP and not GameState.is_notebook_open,"salto limpio al acto")
	var start := Vector3(3.94,0,2.04)
	c.global_position = Vector3(5.26,0,2.04)
	m.global_position = start
	m._handle_interact_action()
	c._handle_interact_action()
	var largest := 0.0
	for frame in 135:
		var previous: Vector3 = m.global_position
		await frames(1)
		largest = maxf(largest, previous.distance_to(m.global_position))
	check(largest < 0.08, "entrada continua bajo mesa")
	check(m.is_hidden and c.is_hidden and m.global_position.distance_to(c.global_position) > .75, "dos lugares bajo la mesa")
	check(not m.is_flashlight_on and not c.is_flashlight_on, "apagar al esconderse")
	m.exit_hide_spot()
	await frames(140)
	check(c.is_hidden and m.global_position.distance_to(start)<0.06 and m.is_flashlight_on, "salir sin sacar al otro")
	c.exit_hide_spot()
	await frames(12)
	EventBus.restart_act_requested.emit()
	await frames(6)
	check(not c.is_hidden and c.hide_motion == null and not c.collision_shape.disabled, "reinicio durante salida")
	var pizza = main.find_child("PizzaInteractable",true,false)
	var soda = main.find_child("SodaInteractable",true,false)
	var charges: int = c.fart_charges
	c.fart_charges = 0
	m.global_position = Vector3(3.83,0,1.93)
	c.global_position = Vector3(5.41,0,-.33)
	await frames(3)
	check(m._find_nearest_interactable().table_snack(m)==pizza and c._find_nearest_interactable().table_snack(c)==soda,"comer y tomar sin agarrar la silla")
	var plate: Transform3D = pizza._portions.back().transform
	m._handle_interact_action(true)
	await frames(43)
	check(not pizza._portions.back().transform.is_equal_approx(plate),"la porción sale del plato")
	m.cancel_timed_action()
	check(pizza._portions.back().transform.is_equal_approx(plate) and pizza._uses_left==4,"interrumpir devuelve la porción")
	m._handle_interact_action(true)
	c._handle_interact_action(true)
	await frames(91)
	check(c.fart_charges==2 and pizza._uses_left==3 and soda._uses_left==1,"ambos completan la merienda")
	check(soda._cup.transform.is_equal_approx(Transform3D.IDENTITY),"vaso de vuelta en la mesa")
	c.fart_charges = charges
	var table = main.find_child("DiningTable",true,false).get_node("HideSpotInteractable")
	for approach in [Vector3(-.65,0,-1.22),Vector3(.74,0,1.26)]:
		var p: Vector3 = table.global_position+approach
		m.global_position = p
		c.global_position = Vector3(1,0,1)
		m._handle_interact_action()
		await frames(145)
		check(m.is_hidden, "entrada desde ambos lados")
		c.global_position = p + Vector3(.04,0,0)
		c._handle_interact_action()
		var separation := INF
		var jump := 0.
		for i in 236:
			var old: Vector3 = c.global_position
			await frames(1)
			separation = minf(separation,c.global_position.distance_to(m.global_position))
			jump = maxf(jump,c.global_position.distance_to(old))
		check(c.is_hidden and separation > .61 and jump < .08, "esquina compartida sin saltar ni atravesar")
		c.exit_hide_spot()
		await frames(238)
		check(c.global_position.distance_to(p)<.09 and m.is_hidden, "regreso por esquina compartida")
		c.global_position = Vector3(1,0,1)
		m.exit_hide_spot()
		await frames(154)
		check(not m.is_hidden and m.global_position.distance_to(p)<.06, "salida por ambos lados")
	EventBus.restart_act_requested.emit()
	await frames(4)
	for act in range(1,7):
		await frames(5)
		check(GameState.act == act and GameState.phase == GameState.PHASE_PREP, "avance %d" % act)
		var seconds := int(ConfigLoader.get_difficulty(GameState.selected_difficulty).prep_seconds) + 10*(act-1)
		if solo: seconds = roundi(seconds*1.10)
		var banner = hud.get_node("DesignLayer")
		check(banner._arrival.is_visible_in_tree() and w._prep_duration == seconds and w._prep_remaining < seconds and banner._arrival_clock.text == banner._fmt_time(w._prep_remaining), "cuenta según dificultad y acto %d" % act)
		check(w.house.rooms.size() == [2,6,9,15,18,21][act-1], "ambientes %d" % act)
		check(w.house.gateways.size() == mini(2*act,11), "accesos %d" % act)
		check(GameState.total_thieves == act+1 and w._thieves_to_spawn == act+1, "cantidad %d" % act)
		await _check_controls(m,c)
		if act > 1:
			for i in w.house.gateways:
				var e: InteractiveEntry = w.house.gateways[i]
				check(not w.house.path(e.get_inside_position(),w.house.items[i].global_position).is_empty(),"camino %d" % i)
			for door in GameState.plan.doors:
				if not (w.house.rooms.has(door.a) and w.house.rooms.has(door.b)):
					continue
				var room: Dictionary = w.house.rooms[door.a]
				var p := Vector3(room.floor*72+door.x,.02,door.z)
				var normal := Vector3.RIGHT if (door.x == room.x or door.x == room.x+room.width) else Vector3.BACK
				var start_pose: Transform3D = m.global_transform
				start_pose.origin = p-normal*.68
				check(not m.test_move(start_pose,normal*1.36,null,.01,true),door.a+" a "+door.b)
		if act == 6:
			var detail = w.house.details
			var box: InteractiveContainer
			for item in get_tree().get_nodes_in_group("interactables"):
				if item is InteractiveContainer and item.slider and item.reward_trap_id == "alarma":
					box = item
			check(box!=null,"alacena de la cocina disponible")
			if box:
				var pockets = m.pocket_items.duplicate()
				var original: Vector3 = m.global_position
				var other_pos: Vector3 = c.global_position
				c.global_position = box.global_position+Vector3(-.71,0,.87)
				check(box.can_interact(c),"el otro gemelo también puede revisar la alacena")
				m.pocket_items.clear()
				m.global_position = box.global_position+Vector3.FORWARD*1.1
				check(not box.can_interact(m),"no se saquea la alacena desde el comedor")
				m.global_position = box.global_position+Vector3(.41,0,.80)
				await frames(3)
				m._handle_interact_action()
				await frames(34)
				check(absf(m.global_position.x-box.global_position.x)<.11,"búsqueda de frente")
				check(box.lid.position.x < -.59 and box.slider.position.x > .59 and box.stash.visible,"separación de hojas y provisiones")
				check(not box.can_interact(c),"el segundo jugador no roba el turno")
				m.cancel_timed_action()
				await frames(38)
				check(box.can_interact(c) and is_equal_approx(box.slider.position.x,box.CLOSED) and is_equal_approx(box.lid.position.x,-box.CLOSED) and not box.stash.visible and not box.is_searched,"cancelación sin perder objetos")
				m._handle_interact_action()
				await frames(104)
				check(box.is_searched and m.get_pocket_count("alarma")==1 and not box.can_interact(c) and is_equal_approx(box.slider.position.x,box.CLOSED) and is_equal_approx(box.lid.position.x,-box.CLOSED),"un solo premio al completar")
				m.pocket_items.assign(pockets)
				m.global_position = original
				c.global_position = other_pos
			var angle: float = detail.drum.rotation.z
			EventBus.power_restored_changed.emit(true)
			await frames(34)
			check(absf(angle-detail.drum.rotation.z)>.02 and detail.lamps[0].visible,"gira el tambor al volver la luz")
			EventBus.power_restored_changed.emit(false)
			await frames(81)
			check(absf(detail._spin)<.01 and not detail.lamps[0].visible,"se detiene por inercia en el apagón")
			var count := 0
			for link in get_tree().get_nodes_in_group("interactables"):
				if link.get_script() != preload("res://scripts/world/floor_link.gd"):
					continue
				count += 1
				var twin = c if link.chute else m
				twin.global_position = link.global_position + Vector3.FORWARD*.27
				if link.chute:
					check(not link.can_interact(m), "atajo exclusivo")
				check(twin._find_nearest_interactable() == link, "selección "+link.title)
				twin._handle_interact_action()
				if link.chute:
					await frames(42)
				else:
					check(link.get_parent().find_children("Escalera*","MeshInstance3D",false,false).size()==1,"una sola escalera por planta")
					await frames(58)
					var goes_below: bool = link.floor_id > 0
					var has_well: bool = link.get_parent().has_node("BarandaHueco")
					check(has_well == goes_below,"hueco solo en los pisos superiores")
					var y: float = twin.global_position.y
					check(twin.is_busy and (y < -.21 if goes_below else y > .21),"recorre los escalones "+link.title)
					await frames(38)
				check(twin.global_position.distance_to(link.destination)<.25, "escalera "+link.title)
				if link.has_lower_exit():
					twin.global_position = link.global_position + Vector3.FORWARD*.49
					twin._handle_interact_action(true)
					await frames(58)
					if link.floor_id > 0:
						check(twin.global_position.y < -.21 and w.house.floor_number(twin.global_position)==link.floor_id,"baja dentro del hueco antes del cambio de piso")
					await frames(38)
					check(twin.global_position.distance_to(link.exits[link.floor_id-1])<.25,"bajar desde el mismo descanso")
			check(count == 5, "cuatro descansos y conducto")
			var shared = w.house.stairways[0]
			m.global_position = shared.global_position + Vector3(-.29,0,-.49)
			c.global_position = shared.global_position + Vector3(.29,0,-.49)
			m._handle_interact_action()
			c._handle_interact_action(true)
			await frames(97)
			check(w.house.floor_number(m.global_position)==1 and w.house.floor_number(c.global_position)==-1,"destinos simultáneos de ambos gemelos")
			m.global_position = shared.global_position + Vector3.FORWARD*.53
			m._handle_interact_action()
			await frames(58)
			m.cancel_timed_action()
			check(m.global_position.y<.05 and not m.is_busy,"interrumpir la subida vuelve al descanso")
			var upstairs := Vector3(71,0,4)
			var dog = main.get_node("Tiimo")
			check(GameState.tiimo_bond_level==3,"vínculo completo antes del acto final")
			m.global_position = upstairs
			dog.global_position = Vector3(-3.9,0,.9)
			EventBus.tiimo_command_requested.emit("maximo")
			await frames(5)
			check(dog._listening>0 and dog._has_move_target,"Tiimo escucha antes de salir")
			for j in 580:
				await frames(1)
				if not dog._has_move_target:
					break
			check(dog.global_position.distance_to(upstairs)<1.2 and dog._bark_cd>0, "Tiimo llega por la escalera y ladra")
			w.place_pocket_trap("bolitas",upstairs,"maximo")
			check(w._traps_container.get_child(0).global_position.distance_to(upstairs)<.01,"trampa en planta alta")
		# Acelerar la oleada y la huida para probar el avance de los seis
		# actos. Este recorrido no pretende medir la dificultad del combate.
		check(w._pending_model.ends_with("ladron_novato_1.glb"), "antes del asedio sólo se pide el primer novato")
		EventBus.start_wave_requested.emit()
		for i in range(w._spawned_count, w._thieves_to_spawn):
			var pending: String = w._pending_model
			w._spawn_next_thief()
			var shown = w._enemies_container.get_child(i)
			check(not pending.is_empty() and shown._model_root.scene_file_path==pending and shown.prepared_model==null,
					"usar y soltar el modelo anticipado de "+str(shown.name))
			w._schedule_next()
		check(w._pending_model.is_empty(), "sin cargas pendientes al completar la oleada")
		await frames(2)
		check(w._enemies_container.get_child_count() == act+1, "instancias %d" % act)
		for enemy in w._enemies_container.get_children():
			check(enemy.enemy_id == GameState.plan.roster[enemy.get_index()], "tipo "+str(enemy.name))
			enemy.apply_environmental_moral_damage(500)
		await frames(450)
		check(GameState.phase == GameState.PHASE_CLEANUP, "limpieza %d" % act)
		GameState.finish_express_cleanup()
		await frames(3)
		check(GameState.phase == GameState.PHASE_VICTORY, "victoria %d" % act)
		check(GameState.unlocked_act == mini(6,act+1), "desbloqueo de un acto")
		if act==6:
			check(get_viewport().disable_3d and not hud.is_split_screen(), "el reencuentro oculta ambas vistas de la casa")
			check(GameState.in_prologue and is_instance_valid(hud._reunion),"epílogo tras defender la casa")
			await frames(15)
			await _tap_key(KEY_ESCAPE)
			await frames(3)
			# Si siguen en pisos distintos se reactivan las dos mitades.
			var rig = main.get_node("CameraRig")
			check(get_viewport().disable_3d == hud.is_split_screen(), "reactivar el render al cerrar el cómic")
			if hud.is_split_screen():
				check(rig._panes.size()==2 and rig._panes[0].visible and rig._panes[1].visible,
						"recuperar las dos plantas en cooperativo")
			check(not GameState.in_prologue and hud._results_overlay.visible,"salir del epílogo a los resultados")
		var p := ProgressionManager
		var xp := GameState.session_exp
		var expected := mini(4,act-1)
		for threshold in p.exp_point_thresholds:
			expected += int(xp >= threshold)
		for id in p.CHAR_IDS:
			check(p.get_earned_points(id)==expected,"experiencia e hitos para "+id)
		if act==2:
			check(p.learn_jump("maximo") and p.upgrade_attribute("constantino","agilidad") and p.unlock_branch_tier("tiimo","a",1),"gastar en las tres páginas")
		GameState.unlocked_act = 1
		GameState.load_campaign()
		check(GameState.unlocked_act == mini(6,act+1), "recuperar avance en disco %d" % act)
		check(GameState.session_exp==xp and p.get_earned_points("tiimo")==expected,"recuperar EXP y puntos")
		if act>=2:
			check(p.knows_jump("maximo") and p.get_attribute_level("constantino","agilidad")==1 and p.has_skill("tiimo","a",1),"recuperar compras tras el acto %d"%act)
		print(InputRouter.coop_mode," · Acto ",act," · ",xp," EXP · ",expected," puntos · ",checks," comprobaciones acumuladas")
		hud._on_results_retry_pressed()
	await frames(3)
	check(GameState.act == 1, "volver al comienzo")
	check(not get_viewport().disable_3d and not hud.is_split_screen(), "el primer acto vuelve a una sola cámara")
	EventBus.return_to_menu_requested.emit()
	hud._select_act(4)
	hud._on_menu_play_pressed()
	await frames(5)
	EventBus.start_wave_requested.emit()
	for i in GameState.theft_limit():
		GameState.record_theft()
	check(GameState.phase == GameState.PHASE_DEFEAT, "derrota por botín")
	EventBus.restart_act_requested.emit()
	await frames(5)
	check(GameState.act == 4 and GameState.phase == GameState.PHASE_PREP and GameState.stolen == 0, "reintentar el mismo acto")
	EventBus.return_to_menu_requested.emit()
	await frames(5)
	check(w.house.rooms.size()==2 and get_tree().get_nodes_in_group("entries").size()==2,"descargar ampliaciones")
	var chair = main.find_child("ChairWest",true,false).get_node("ChairInteractable")
	var home: Vector3 = chair.global_position
	m.global_position = Vector3(2.84,0,.03)
	var speed: float = m._movement_speed()
	chair.interact(m)
	check(m._movement_speed() < speed*.6 and not m.is_flashlight_on,"peso y linterna")
	m.global_position = Vector3(3.2,0,-2.4)
	m.set_being_grabbed(c)
	m.escape_from_grab(m.global_position,1.)
	await frames(26)
	check(chair.can_interact(c) and chair.global_position.distance_to(m.global_position)<1.0,"la silla caída se puede recuperar")
	chair.reset_interactable()
	check(chair.global_position.is_equal_approx(home),"la silla vuelve a su lugar al reiniciar")
	GameState.load_campaign()
	check(GameState.unlocked_act == 6, "reintentar un acto anterior conserva todos los desbloqueos")
	DirAccess.remove_absolute(GameState.progress_file)
	GameState.progress_file = ""
	print("CHECKS ", checks, " ERRORS ", errors)
	get_tree().quit(errors)
