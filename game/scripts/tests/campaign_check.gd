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
	check(get_viewport().gui_get_focus_owner()==hud._menu_new_btn,"llegar a nueva partida con la cruceta")
	await _tap(9,JOY_BUTTON_A)
	check(hud._new_prompt.visible and get_viewport().gui_get_focus_owner()==hud._keep_save,"conservar por defecto")
	await _tap(13,JOY_BUTTON_DPAD_RIGHT)
	check(get_viewport().gui_get_focus_owner()==hud._replace_save,"elegir reemplazar")
	await _tap(13,JOY_BUTTON_B)
	check(not hud._new_prompt.visible and GameState.unlocked_act==5,"B conserva el avance")
	await _tap(9,JOY_BUTTON_A)
	await _tap(13,JOY_BUTTON_DPAD_RIGHT)
	await _tap(13,JOY_BUTTON_A)
	check(GameState.in_prologue and GameState.unlocked_act==1,"reiniciar sólo tras confirmar")
	if GameState.in_prologue:
		for i in 6:
			for n in 18:
				await get_tree().physics_frame
			await _tap(9,JOY_BUTTON_A)
	check(GameState.phase==GameState.PHASE_PREP and GameState.act==1,"nueva campaña desde el living")
