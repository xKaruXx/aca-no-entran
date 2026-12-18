extends Node
## Conexión de gemelos. La cruceta y los sticks recorren la casa real.
## Cada ejecución crea sus propias dos partidas bajo user://.
const Request := preload("res://scripts/core/twin_request.gd")
const Driver := preload("res://scripts/tests/live_defender.gd")
const MATERIALS := ["alarma","harina","bloques","red","detergente"]
var driver := Driver.new()
var pads: Array[int] = [9]
var order
var note
var m: BaseCharacter
var c: BaseCharacter
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",GameState.act," ",InputRouter.coop_mode," ",label)
		errors += 1


func frames(n := 3) -> void:
	for i in n:
		await get_tree().physics_frame


func shot(label: String) -> void:
	var folder := OS.get_environment("ANE_DEMO")
	if not folder.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join(label+".png"))


func tap(p: int, button := JOY_BUTTON_DPAD_LEFT) -> void:
	driver._tap(p,button)
	await frames(3)
	driver.release()
	await frames(3)


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = "user://twin_request_test_%d.cfg"%Time.get_ticks_usec()
	InputRouter._pad_source = func(): return pads
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	order = get_tree().get_first_node_in_group("twin_request")
	note = main.get_node("PrototypeHUD/DesignLayer/TwinNote")
	m = main.get_node("Characters/Maximo")
	c = main.get_node("Characters/Constantino")
	driver.setup(main,[m,c],true)
	check(Engine.time_scale==1. and GameState.select_slot(1,true),"primera partida aislada")
	await play(2,true,true)
	var consumed := GameState.used_drawing_bonuses
	var first_xp := GameState.session_exp
	check(GameState.select_slot(2,true) and not GameState.used_drawing_bonuses,"el error del primer perfil no quita la EXP al segundo")
	pads.append(13)
	driver.solo = false
	await play(2,false,false)
	var paid := GameState.session_exp
	check(GameState.select_slot(1) and paid>first_xp and GameState.session_exp==first_xp and GameState.used_drawing_bonuses==consumed,"se guardan la penalización y el saldo por partida")
	check(GameState.select_slot(2) and GameState.session_exp==paid and GameState.used_drawing_bonuses&2,"se recupera el premio al volver al segundo perfil")
	for act in [3,4,5,6]:
		await play(act,false,false)
	driver.release()
	await keyboard_timeout()
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames()


func keyboard_timeout() -> void:
	check(GameState.select_slot(3,true),"tercer perfil para vencimiento")
	GameState.set_difficulty("banda_del_barrio")
	GameState.unlocked_act = 2
	GameState.act = 2
	EventBus.start_game_requested.emit()
	await frames(12)
	var initial := GameState.session_exp
	await key(KEY_9)
	check(order.step==Request.Step.IDLE,"P2 no da la orden de Máximo")
	await key(KEY_T)
	await get_tree().create_timer(1.8).timeout
	check(order.step==Request.Step.SEARCH and "[T]" not in note.prompt.text,"dibujar con T")
	for box in get_tree().get_nodes_in_group("interactables"):
		if box is InteractiveContainer and box.reward_trap_id=="alarma":
			check(await walk(box),"llegar a la alacena para tomar una muestra con el teclado")
			# walk() usó el stick de P2. Volver al teclado sin tomar la muestra.
			c.add_pocket_item("detergente",c.get_free_pocket_slots())
			await key(KEY_M)
			check("[9]" in note.prompt.text and "[L]" not in note.prompt.text and box.get_prompt_text(c)==tr("ONOM_POCKETS_FULL"),"se puede tomar la muestra con los dos bolsillos ocupados")
			c.consume_pocket_item(c.pocket_items.back())
			await frames()
			check("[9]" in note.prompt.text and "[L]" in note.prompt.text,"9 toma la muestra y L guarda provisiones")
			await key(KEY_9)
			await get_tree().create_timer(1.4).timeout
			break
	check(order.step==Request.Step.RETURN and order.sample=="alarma","recoger con 9")
	var left: float = order.seconds
	check(left>30. and left<50.,"cuenta de la pista mientras se camina")
	await get_tree().create_timer(left+.2).timeout
	check(order.step==Request.Step.IDLE and order.sample.is_empty() and order.message=="TWINS_LATE","vence a tiempo real")
	check(GameState.session_exp==initial and GameState.used_drawing_bonuses&2 and m.spare_parts==0,"vencimiento sin premio")
	EventBus.return_to_menu_requested.emit()
	await frames()


func play(act: int, solo: bool, miss: bool) -> void:
	InputRouter.set_coop_mode(InputRouter.MODE_1P if solo else InputRouter.MODE_2P_LOCAL)
	InputRouter.set_active_character("maximo")
	GameState.unlocked_act = act
	GameState.act = act
	GameState.set_difficulty("banda_del_barrio")
	EventBus.start_game_requested.emit()
	await frames(8)
	print("PEDIDO ",GameState.act," ",InputRouter.coop_mode," ",order.material)
	check(order.enabled() and order.material==MATERIALS[act-2],"pedido del acto")
	if solo:
		await tap(0,JOY_BUTTON_RIGHT_STICK)
		check(InputRouter.partner_mode==InputRouter.PARTNER_STAY,"Máximo espera al cambiar de personaje")
	elif act==2:
		await tap(1)
		check(order.step==Request.Step.IDLE,"sólo Máximo inicia el dibujo")
	var xp := GameState.session_exp
	if act==2:
		await tap(0)
		check(order.step==Request.Step.DRAWING and m.is_hyperfocused,"empieza el dibujo")
		driver._move(0,Vector3.FORWARD)
		await frames(4)
		driver.release()
		await frames(10)
		check(order.step==Request.Step.IDLE and not m.is_hyperfocused and not GameState.used_drawing_bonuses,"moverse interrumpe sin gastar el bonus")
	var drawn := Engine.get_physics_frames()
	await tap(0)
	for i in 125:
		if order.step != Request.Step.DRAWING:
			break
		await frames(1)
	check(order.step==Request.Step.SEARCH and Engine.get_physics_frames()-drawn >= 98,"dibujo completo de 1,65 segundos")
	if order.step == Request.Step.SEARCH:
		await frames(4)
		check(note.is_visible_in_tree() and note.sketch==order.material and (solo or "P2" in note.title.text),"el dibujo orienta a Constantino")
		if solo:
			check(InputRouter.active_character_id=="constantino","tras dibujar se controla a Constantino")
		if act==2:
			check(note.prompt.text==tr("TWINS_LENSES") or order.nearby!=null,"presenta la pista de búsqueda")
			if not solo:
				await shot("lupas")
			await pause_check()
		if miss and await deliver("bolitas"):
			check(order.step==Request.Step.SEARCH and order.message=="TWINS_MISS" and m.spare_parts==0,"la muestra incorrecta permite volver a buscar")
			check(GameState.used_drawing_bonuses&2 and GameState.session_exp==xp,"el error sólo gasta el bonus del acto")
		if await deliver(order.material):
			check(order.step==Request.Step.DONE and order.sample.is_empty() and m.spare_parts==2,"las piezas llegan a Máximo")
			var delta := GameState.session_exp-xp
			var expected := roundi(ConfigLoader.get_exp_reward("conexion_de_gemelos")*float(ConfigLoader.get_difficulty(GameState.selected_difficulty).exp_multiplier))
			check(delta==(0 if miss else expected) and order.earned==delta,"sólo la primera entrega correcta otorga EXP")
			check(GameState.twin_exp.maximo==floori(delta*.5) and GameState.twin_exp.constantino==ceili(delta*.5),"reparto del premio")
			await tap(1)
			check(GameState.session_exp==xp+delta and m.spare_parts==2,"no se duplica la entrega")
	EventBus.return_to_menu_requested.emit()
	await frames(7)
	check(order.step==Request.Step.IDLE and order.sample.is_empty(),"el menú borra el pedido en curso")


func pause_check() -> void:
	await tap(1,JOY_BUTTON_BACK)
	var remaining: float = order.seconds
	await frames(30)
	check(GameState.is_notebook_open and order.seconds==remaining and not note.is_visible_in_tree(),"el cuaderno congela la cuenta")
	await tap(1,JOY_BUTTON_B)
	check(not GameState.is_notebook_open and order.seconds<remaining,"cerrar el cuaderno reanuda la búsqueda")


func at_goal(box: InteractiveContainer) -> bool:
	return order.nearby==box if box else order.together


func walk(box: InteractiveContainer) -> bool:
	var goal := m.global_position
	if box:
		goal = box.to_global(Vector3.BACK*.91) if box.slider or box.drawer else box.global_position
	for i in 330:
		if order.step not in [Request.Step.SEARCH,Request.Step.RETURN]:
			break
		if at_goal(box):
			driver.release()
			await frames(7)
			if at_goal(box):
				return true
		if not c.is_busy:
			driver._walk(1,goal,.17)
		await frames()
		if driver.queued:
			driver.release()
	driver.release()
	print("RUTA ",c.global_position," -> ",goal," paso=",order.step," segundos=",order.seconds)
	return false


func deliver(material: String) -> bool:
	var wanted: InteractiveContainer
	for box in get_tree().get_nodes_in_group("interactables"):
		if box is InteractiveContainer and box.reward_trap_id==material:
			wanted = box
			break
	check(wanted!=null,"existe un mueble para "+material)
	if not wanted:
		return false
	if not await walk(wanted):
		check(false,"llegar al mueble de "+material)
		return false
	var pockets := c.pocket_items.duplicate()
	var stock := wanted.is_searched
	check("Left" in note.prompt.get_node("ControlGlyphs").icons,"cruceta izquierda al tomar la muestra")
	if not driver.solo and GameState.act==2:
		var glyphs = note.prompt.get_node("ControlGlyphs")
		var capacity := c.max_pocket_slots
		c.max_pocket_slots = c.pocket_items.size()
		await frames()
		check("A" not in glyphs.icons and tr("TWINS_NO_SLOT") in note.prompt.text,"con mochila llena sólo se ofrece la muestra")
		c.max_pocket_slots += 1
		await frames()
		check("A" in glyphs.icons and "Left" in glyphs.icons,"distingue la mochila y el pedido")
		await shot("muestra")
		c.max_pocket_slots = capacity
		await tap(0)
		check(not c.is_busy and order.step==Request.Step.SEARCH,"el mando de Máximo no recoge la muestra")
	await tap(1)
	check(c.is_busy and wanted._sample_owner==c and order.sample.is_empty(),"animación de búsqueda")
	for i in 100:
		if not c.is_busy:
			break
		await frames(1)
	check(c.pocket_items==pockets and wanted.is_searched==stock and wanted._sample_owner==null,"no ocupa la mochila ni consume el mueble")
	check(order.step==Request.Step.RETURN and order.sample==material,"encuentra la muestra "+material)
	if order.step != Request.Step.RETURN:
		return false
	if not order.together:
		if not driver.solo and GameState.act==2:
			await frames(7)
			await shot("regreso")
		await tap(1)
		check(order.step==Request.Step.RETURN,"no se entrega a distancia")
	if not await walk(null):
		check(false,"regresar desde "+material)
		return false
	await tap(1)
	check(order.step==Request.Step.HANDOFF and c.is_busy and m.is_busy,"los dos empiezan el pase")
	for i in 3*Engine.physics_ticks_per_second:
		if order.step!=Request.Step.HANDOFF:
			break
		await frames(1)
	print("ENTREGA ",material," ",order.message," EXP=",order.earned)
	return true
