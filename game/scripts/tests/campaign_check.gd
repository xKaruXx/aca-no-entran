extends Node
## Resguardar el cuaderno sin leer ni escribir la partida del jugador.
var checks := 0
var errors := 0
const PADS: Array[int] = [9,13]


func check(value: bool, note: String) -> void:
	checks += 1
	if not value:
		errors += 1
		print("FAIL ", note)


func reopen() -> void:
	var path := GameState.progress_file
	GameState.progress_file = ""
	GameState.progress_file = path


func _ready() -> void:
	await get_tree().process_frame
	var temporary := FileAccess.create_temp(FileAccess.READ_WRITE,"aca-cuaderno-","cfg",true)
	if not temporary:
		push_error("No se pudo aislar la prueba de campaña.")
		get_tree().quit(1)
		return
	var path := temporary.get_path_absolute()
	temporary.close()
	DirAccess.remove_absolute(path)
	GameState.progress_file = path
	var p := ProgressionManager
	check(not GameState.has_campaign and GameState.unlocked_act == 1,"menú inicial")
	GameState.reset_for_act1()
	GameState.set_difficulty("banda_del_barrio")
	ConfigLoader.game_config.tutorial.enabled = false
	GameState.add_raw_exp(6000,"test")
	GameState.add_tiimo_bond(34)
	GameState.tutorial_completed_once = true
	EventBus.tutorial_completed.emit()
	var xp := GameState.session_exp
	for id in p.CHAR_IDS:
		check(p.get_available_points(id)==6,"puntos de experiencia de "+id)
	check(p.learn_jump("maximo"),"salto")
	check(p.upgrade_attribute("maximo","ingenio"),"atributo")
	check(not p.upgrade_attribute("maximo","inexistente"),"rechazar atributo ajeno")
	check(p.unlock_branch_tier("constantino","b",1),"primera habilidad")
	check(p.unlock_branch_tier("constantino","b",2),"segunda habilidad")
	check(p.unlock_branch_tier("constantino","b",3),"especialidad")
	check(not p.unlock_branch_tier("constantino","b",4),"tope de rama")
	check(p.upgrade_attribute("tiimo","mordida"),"atributo de Tiimo")
	GameState.selected_difficulty = "chorros_novatos"
	ConfigLoader.game_config.tutorial.enabled = true
	reopen()
	check(GameState.selected_difficulty=="banda_del_barrio" and not ConfigLoader.game_config.tutorial.enabled,"dificultad y preferencia del tutorial")
	ConfigLoader.game_config.tutorial.enabled = true
	GameState.set_difficulty("chorros_novatos")
	check(GameState.session_exp==xp and GameState.tutorial_completed_once,"EXP y tutorial")
	check(p.knows_jump("maximo") and p.get_attribute_level("maximo","ingenio")==1,"salto y atributo persistentes")
	check(p.get_spent_points("maximo")==2 and p.get_available_points("maximo")==4,"saldo de Máximo")
	check(p.has_skill("constantino","b",3) and p.is_branch_tier3_locked("constantino","a"),"maestría y bloqueo")
	check(p.get_available_points("constantino")==0 and p.get_attribute_level("tiimo","mordida")==1,"costos y páginas independientes")
	GameState.add_raw_exp(1,"test")
	check(p.get_earned_points("maximo")==6,"no volver a cobrar al cruzar un umbral ya ganado")
	GameState.reset_for_act1(true)
	GameState.reset_for_act1()
	check(GameState.tiimo_bond_points==34,"mantener el vínculo al reintentar")
	for act in range(1,7):
		GameState.act = act
		var before := p.get_earned_points("maximo")
		GameState.reset_for_act1()
		GameState.finish_act(false,"test")
		check(p.get_earned_points("maximo")==before,"derrota sin premio %d"%act)
		var expected := 6+clampi(act-1,0,4)
		for attempt in 2:
			GameState.reset_for_act1()
			GameState.finish_act(true,"test")
			for id in p.CHAR_IDS:
				check(p.get_earned_points(id)==expected,"premio único %d/%d %s"%[act,attempt,id])
			reopen()
			check(GameState.unlocked_act==mini(6,act+1) and p.get_earned_points("tiimo")==expected,"avance en disco %d"%act)
		if act>=2:
			check(GameState.tiimo_bond_level==(3 if act>=4 else 2),"vínculo de historia %d"%act)
	GameState.add_tiimo_bond(1)
	check(GameState.tiimo_bond_level==3,"un premio no reduce el vínculo")
	GameState.reset_for_act1(true)
	check(GameState.start_new_campaign(),"reinicio solicitado")
	reopen()
	check(GameState.session_exp==0 and GameState.tiimo_bond_points==0 and not GameState.tutorial_completed_once,"noche nueva")
	check(p.get_earned_points("maximo")==0 and not p.knows_jump("maximo") and p.get_branch_tier("constantino","b")==0,"cuaderno limpio")
	var old := ConfigFile.new()
	old.set_value("campaign","unlocked",5)
	old.save(path)
	reopen()
	check(GameState.unlocked_act==5 and p.get_available_points("tiimo")==3 and GameState.tiimo_bond_level==3,"migrar desbloqueos de la versión original")
	old.set_value("campaign","version",GameState.SAVE_VERSION+1)
	old.save(path)
	reopen()
	check(GameState.save_problem and not GameState.save_campaign(),"respetar una versión posterior")
	old.load(path)
	check(old.get_value("campaign","unlocked")==5,"conservar el archivo desconocido")
	old.set_value("campaign","version",1)
	old.save(path)
	reopen()
	await _check_menu()
	GameState.progress_file = ""
	DirAccess.remove_absolute(path)
	if FileAccess.file_exists(path+".selected"):
		DirAccess.remove_absolute(path+".selected")
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func _tap(device: int, button: JoyButton) -> void:
	for pressed in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.device = device
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		for i in 4:
			await get_tree().physics_frame


func _check_menu() -> void:
	InputRouter._pad_source = func(): return PADS
	InputRouter.set_coop_mode("2p_local")
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var hud = main.get_node("PrototypeHUD")
	for i in 5:
		await get_tree().physics_frame
	check(hud._selected_act==5 and hud._menu_new_btn.is_visible_in_tree(),"continuar desde el último acto desbloqueado")
	await _tap(13,JOY_BUTTON_A)
	check(GameState.phase==GameState.PHASE_PREP and GameState.act==5,"continuar con el segundo mando")
	EventBus.return_to_menu_requested.emit()
	for i in 5:
		await _tap(9,JOY_BUTTON_DPAD_DOWN)
	check(get_viewport().gui_get_focus_owner()==hud._menu_new_btn,"llegar a mis partidas con la cruceta")
	await _tap(9,JOY_BUTTON_A)
	check(hud._slots.visible and hud._slots.cursor==0,"abrir en el archivo actual")
	await _tap(13,JOY_BUTTON_DPAD_DOWN)
	check(hud._slots.cursor==1 and not hud._slots.reset.visible,"el segundo mando puede elegir un espacio vacío")
	await _tap(9,JOY_BUTTON_B)
	check(not hud._slots.visible and GameState.active_slot==1,"volver sin cambiar la partida")
	await _tap(13,JOY_BUTTON_Y)
	await _tap(9,JOY_BUTTON_X)
	check(hud._new_prompt.visible and get_viewport().gui_get_focus_owner()==hud._keep_save,"conservar por defecto")
	await _tap(13,JOY_BUTTON_DPAD_RIGHT)
	check(get_viewport().gui_get_focus_owner()==hud._replace_save,"elegir reemplazar")
	await _tap(13,JOY_BUTTON_B)
	check(not hud._new_prompt.visible and hud._slots.visible and GameState.unlocked_act==5,"B conserva el avance")
	await _tap(9,JOY_BUTTON_X)
	await _tap(13,JOY_BUTTON_DPAD_RIGHT)
	await _tap(13,JOY_BUTTON_A)
	check(GameState.in_prologue and GameState.unlocked_act==1,"reiniciar sólo tras confirmar")
	if GameState.in_prologue:
		for i in 6:
			for n in 18:
				await get_tree().physics_frame
			await _tap(9,JOY_BUTTON_A)
	check(GameState.phase==GameState.PHASE_PREP and GameState.act==1,"nueva campaña desde el living")
	await _check_balance(main)


func _check_balance(main: Node) -> void:
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	var director := main.get_node("WaveDirector")
	GameState.set_difficulty("banda_del_barrio")
	ConfigLoader.game_config.tutorial.enabled = false
	EventBus.start_game_requested.emit()
	GameState.set_tutorial_state(true,false,11,19,"comic")
	m._set_flashlight_enabled(true)
	var start := m.battery_level
	for i in 6:
		await get_tree().physics_frame
	check(m.is_flashlight_on and m.battery_level==start,"el tutorial sin reloj tampoco consume pilas")
	check(is_equal_approx(m._prep_drain_rate*GameState.preparation_seconds(1),20.),"presupuesto de preparación")
	var xp := GameState.session_exp
	GameState.practice_comedy("maximo")
	check(GameState.session_exp==xp+90 and GameState.twin_exp.maximo==90,"pagar la práctica guiada")
	reopen()
	GameState.practice_comedy("constantino")
	GameState.set_tutorial_state(false,true,0,0,"")
	c._trigger_ability_2()
	check(GameState.session_exp==xp+90 and GameState.twin_exp.constantino==0,"ni repetir la práctica ni errar da EXP")
	GameState.add_tiimo_bond(100)
	xp = GameState.session_exp
	GameState.add_tiimo_bond(20)
	check(GameState.session_exp==xp,"no cobrar la pantufla con vínculo completo")
	var normal_place := c.trap_place_seconds("bolitas")
	var normal_radius := c._base_chamuyo_radius
	# Perfiles incompatibles de maestría. Se restauran con el mismo lector del cuaderno.
	ProgressionManager.restore_notebook({"maximo":{"branches":{"a":3,"b":2}},
		"constantino":{"branches":{"a":2,"b":3}}},6000,6)
	check(is_equal_approx(c._base_chamuyo_radius,normal_radius*1.2),"chamuyo de mayor alcance")
	c._set_flashlight_enabled(true)
	var ref := c.battery_level
	start = m.battery_level
	for i in 30:
		await get_tree().physics_frame
	check(c.battery_level<ref and absf((start-m.battery_level)/(ref-c.battery_level)-.8)<.01,"eficiencia de la linterna")
	# Dejar disipar la nube de la práctica antes de presentar un blanco.
	for i in 300:
		await get_tree().physics_frame
	check(get_tree().get_nodes_in_group("gas_clouds").is_empty(),"la nube sin blanco expira")
	# Escena de prueba con un novato inmóvil y sin oleadas.
	director.set_process(false)
	GameState.set_phase(GameState.PHASE_SIEGE)
	var enemy: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	main.get_node("EnemiesContainer").add_child(enemy)
	enemy.set_physics_process(false)
	enemy.state = ThiefNovato.State.PATROL
	enemy.global_position = Vector3(-2.,0.,0.)
	c.global_position = Vector3(-2.,0.,1.5)
	m.global_position = Vector3(-3.,0.,1.5)
	check(is_equal_approx(c.trap_place_seconds("bolitas"),normal_place*.8) and c._movement_speed()>c._walk_speed,"agilidad cerca del chorro")
	c.is_sneaking = true
	check(c._movement_speed()>c._walk_speed*c._sneak_speed_multiplier,"agachado más rápido")
	c.is_sneaking = false
	director.place_pocket_trap("bolitas",enemy.global_position,"maximo")
	var trap: TrapBase = director._traps_container.get_child(-1)
	check(trap._charges_left==2 and is_equal_approx(trap.notice_chance,.03),"doble carga y camuflaje")
	director.place_pocket_trap("alarma",enemy.global_position+Vector3.RIGHT*1.4,"constantino")
	var alarm: TrapBase = director._traps_container.get_child(-1)
	trap._trigger_on_thief(enemy)
	check(trap._charges_left==1 and alarm._charges_left==0,"activar una vecina sin repetir")
	var moral := enemy.current_moral
	c._trigger_ability_1()
	check(is_equal_approx(moral-enemy.current_moral,25.*1.25),"burla potenciada")
	ProgressionManager.reset_session_streak()
	xp = GameState.session_exp
	var contribution := int(GameState.twin_exp.maximo)
	m._trigger_ability_2()
	for i in 4:
		await get_tree().physics_frame
	check(GameState.session_exp==xp+90,"una sola recompensa por nube efectiva")
	check(GameState.twin_exp.maximo==contribution+90,"atribuir la nube a su autor")
	await _check_rescue(m,c)
	ProgressionManager.restore_notebook({"maximo":{"branches":{"b":3}},
		"constantino":{"branches":{"a":3}}},6000,6)
	c.visual_root.rotation.y = 0.
	check(c._walkie_target().distance_to(c.global_position)>1.,"señuelo proyectado")
	var heard: Array[String] = []
	EventBus.approach_heard.connect(func(room: String): heard.append(room))
	m._start_hyperfocus("notebook",m._base_notebook_duration,null)
	for i in 75:
		await get_tree().physics_frame
	check(heard.size()==1,"un aviso de aproximación por consulta")
	check(director._route_reveal_remaining>10.,"rutas prolongadas")
	_check_recovery(main,c)
	main.queue_free()
	for i in 6:
		await get_tree().process_frame


func _check_recovery(main: Node, c: BaseCharacter) -> void:
	var carrier: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	main.get_node("EnemiesContainer").add_child(carrier)
	carrier.set_physics_process(false)
	carrier.global_position = c.global_position+Vector3.RIGHT
	carrier.state = ThiefNovato.State.PATROL
	carrier.loot = Node3D.new()
	main.add_child(carrier.loot)
	carrier._stealing = 2.
	check(carrier.apply_gas_hit(5.,1.) and carrier._stealing==0. and not carrier.can_be_taunted(),"interrumpir mientras guarda el botín")
	carrier._bag = MeshInstance3D.new()
	carrier.add_child(carrier._bag)
	carrier.loot.hide()
	carrier._has_loot = true
	var stolen := GameState.stolen
	c._ability1_cd = 0.
	c._trigger_ability_1()
	check(c._can_finish_lure and c._ability1_cd>0.,"Chamuyo reserva el remate al caer en la trampa")
	check(carrier.apply_gas_hit(5.,1.) and carrier._has_loot and c.can_recover_with_taunt(),"alcanza con la burla sólo cuando lleva la bolsa")
	carrier._crossing = true
	check(not carrier.can_be_taunted() and not c.can_recover_with_taunt(),"no recuperar un botín en pleno cruce")
	carrier._crossing = false
	c._trigger_ability_1()
	check(not c._can_finish_lure and c._ability1_cd>0.,"el remate no deja repetir el señuelo")
	check(carrier.is_fleeing() and not carrier._has_loot and carrier.loot.visible,"la burla recupera el objeto")
	check(GameState.stolen==stolen and not carrier.can_be_taunted(),"recuperar una sola vez antes de salir")


func _check_rescue(m: BaseCharacter, c: BaseCharacter) -> void:
	var seat := Vector3(-2.,0.,1.5)
	var xp := GameState.session_exp
	var contribution := int(GameState.twin_exp.constantino)
	m.set_captured(seat,28.)
	c.global_position = seat+Vector3.RIGHT*.55
	c._handle_interact_action()
	check(c.is_busy and is_equal_approx(c._busy_total,1.),"rescate relámpago")
	for i in 65:
		await get_tree().physics_frame
	check(not m.is_captured and m._grab_immunity_timer>1.,"salir de la silla con margen")
	check(GameState.session_exp==xp+440,"bonus al rescatar con Constantino")
	check(GameState.twin_exp.constantino==contribution+440,"aporte del rescatista")
	xp = GameState.session_exp
	c.set_captured(seat,28.)
	c.rescue("maximo")
	check(GameState.session_exp==xp+220,"sin bonus al ser rescatado Constantino")
