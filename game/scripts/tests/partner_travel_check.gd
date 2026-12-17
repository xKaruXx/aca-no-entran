extends Node
## Godot --headless --path game --max-fps 60 res://scenes/tests/partner_travel_check.tscn
var checks := 0
var errors := 0
var m: BaseCharacter
var c: BaseCharacter
var chair: InteractiveChair
var house
var driver := preload("res://scripts/tests/live_defender.gd").new()
const Request := preload("res://scripts/core/twin_request.gd")
const PAD: Array[int] = [9]
const TWO_PADS: Array[int] = [9,13]


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",note)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func tap(action: String) -> void:
	Input.action_press(action)
	await frames(1)
	Input.action_release(action)
	await frames(2)


func tap_lb() -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.device = PAD[0]
		event.button_index = JOY_BUTTON_LEFT_SHOULDER
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames(2)


func _ready() -> void:
	await frames(1)
	GameState.progress_file = ""
	GameState.unlocked_act = 6
	GameState.add_tiimo_bond(GameState.tiimo_bond_threshold)
	ConfigLoader.game_config.tutorial.enabled = false
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.get_node("WaveDirector").set_process(false)
	m = main.get_node("Characters/Maximo")
	c = main.get_node("Characters/Constantino")
	chair = main.find_child("ChairWest",true,false).get_node("ChairInteractable")
	for mode in ["follow","stay","coop"]:
		InputRouter.set_coop_mode("2p_local" if mode=="coop" else "1p")
		InputRouter.set_partner_mode("stay" if mode=="stay" else "follow")
		GameState.act = 4
		EventBus.start_game_requested.emit()
		await frames(6)
		house = main.get_node("WaveDirector").house
		await _stairs(mode)
	InputRouter.set_coop_mode("1p")
	InputRouter._pad_source = func(): return PAD
	driver.setup(main,[m,c],true)
	GameState.act = 3
	EventBus.start_game_requested.emit()
	await frames(6)
	house = main.get_node("WaveDirector").house
	await _garage()
	GameState.act = 4
	EventBus.start_game_requested.emit()
	await frames(6)
	house = main.get_node("WaveDirector").house
	await _sideboard()
	await _chute(main.get_node("Tiimo"))
	GameState.act = 6
	EventBus.start_game_requested.emit()
	await frames(6)
	house = main.get_node("WaveDirector").house
	await _journey()
	await _captivity(main.get_node("EnemiesContainer"))
	main.queue_free()
	await frames(6)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func _garage() -> void:
	# El corredor entre el auto y la medianera debe tener una celda propia.
	# Antes la ruta arrancaba en el comedor, del otro lado de la pared.
	var aisle := Vector3(8.4,0,-2.)
	var dining := Vector3(5.,0,-2.)
	InputRouter.set_active_character("maximo")
	m.global_position = aisle
	c.global_position = Vector3(7.6,0,-1.7)
	await frames(4)
	for goal: Vector3 in [dining,aisle]:
		await _walk_route(goal,true)


func _sideboard() -> void:
	# La maceta y el perchero son cilíndricos. La celda alcanzable más cercana
	# tiene que dejar espacio para el cuerpo al acercarse a cada uno.
	for id in ["EmptyFlowerPot","CoatRack"]:
		var shape := house.art.get_node("Furniture/"+id+"/Collision") as CollisionShape3D
		var center := shape.global_position * Vector3(1,0,1)
		var clearance := (shape.shape as CylinderShape3D).radius + (m.collision_shape.shape as CapsuleShape3D).radius
		var route: PackedVector3Array = house.path(Vector3(-1.5,0,0),center)
		check(not route.is_empty() and route[-1].distance_to(center)>=clearance,"margen de paso junto a "+id)
	# En la otra cara del muro, comprobar el camino desde el hueco del
	# aparador hasta el living y hasta el portón, también de regreso.
	var aisle := Vector3(7.6,0,-3.6)
	var garage: Vector3 = house.gateways[4].get_inside_position()
	m.global_position = aisle
	await frames(4)
	for solo in [true,false]:
		if not solo:
			InputRouter._pad_source = func(): return TWO_PADS
			InputRouter.set_coop_mode("2p_local")
			driver.solo = false
			await frames(4)
			check(InputRouter.pad_for("maximo")==9 and InputRouter.pad_for("constantino")==13,"dos mandos independientes en el acto 4")
		for goal: Vector3 in [Vector3(-1.5,0,0),garage]:
			await _walk_route(goal,goal==garage)
			await _walk_route(aisle,goal==garage)
	InputRouter.set_coop_mode("1p")
	InputRouter._pad_source = func(): return PAD
	driver.solo = true


func _walk_route(goal: Vector3, via_garage: bool) -> void:
	var route: PackedVector3Array = house.path(m.global_position,goal)
	check(not route.is_empty() and route[0].distance_to(m.global_position)<.5 and
		route[-1].distance_to(goal)<.5,"ruta del lado correcto de la pared hacia "+str(goal))
	# El destino puede estar muy cerca en línea recta pero al otro lado del
	# muro. Pasar por el umbral calculado por la casa antes de ir hasta él.
	var legs: Array[Vector3] = []
	if via_garage:
		for step in route:
			if is_equal_approx(step.x,8.) and step.z>.2 and step.z<1.8:
				legs.append(step)
				break
		check(not legs.is_empty(),"la ruta incluye el umbral del garaje hacia "+str(goal))
	legs.append(goal)
	var crossed := false
	for leg in legs:
		for i in 300:
			if absf(m.global_position.x-8.)<.15 and m.global_position.z>.2 and m.global_position.z<1.8:
				crossed = true
			if driver._walk(0,leg,.2):
				break
			await frames(1)
	driver.release()
	await frames(9)
	print("Ruta ",InputRouter.coop_mode," ",m.global_position," -> ",goal)
	check(crossed==via_garage and m.global_position.distance_to(goal)<.45,"ruta física hacia "+str(goal))


func _stairs(mode: String) -> void:
	var stair = house.stairways[0]
	InputRouter.set_active_character("constantino")
	c.global_position = Vector3(2.84,0,.03)
	c._set_flashlight_enabled(true)
	c._handle_interact_action()
	await frames(83)
	check(c.is_carrying_chair and not c.is_flashlight_on and not stair.can_interact(c),"carga a dos manos "+mode)
	m.global_position = stair.global_position+Vector3.FORWARD*.52
	c.global_position = stair.global_position+Vector3(.84,0,-.83)
	InputRouter.set_active_character("maximo")
	await frames(3)
	await tap("interact")
	check(m.is_busy,"inicio de escalera "+mode)
	await frames(118)
	check(house.floor_number(m.global_position)==1,"el líder sube "+mode)
	if mode=="follow":
		check(house.floor_number(c.global_position)==1 and not c.is_carrying_chair and c.is_flashlight_on,"seguir con las manos libres")
		check(chair.can_interact(c) and house.floor_number(chair.global_position)==0 and
			chair.global_position.distance_to(stair.global_position)<3.,"misma silla recuperable en origen")
	else:
		check(house.floor_number(c.global_position)==0 and c.is_carrying_chair and not chair.can_interact(m),"conservar carga y posición "+mode)
	if mode=="stay":
		InputRouter.set_partner_mode("follow")
		await frames(120)
		check(house.floor_number(c.global_position)==1 and not c.is_carrying_chair,"de Esperar a Seguir sin llevar la silla")
		check(chair.can_interact(c) and house.floor_number(chair.global_position)==0,"al volver a seguir deja la silla en el descanso de origen")


func _chute(dog: TiimoDog) -> void:
	var chute
	var box: InteractiveContainer
	for item in get_tree().get_nodes_in_group("interactables"):
		if item.get_script()==preload("res://scripts/world/floor_link.gd") and item.chute:
			chute = item
		if item is InteractiveContainer and item.reward_trap_id=="bloques" and house.floor_number(item.global_position)==1:
			box = item
	check(chute!=null and GameState.tiimo_bond_level>=1,"conducto y vínculo")
	var order = get_tree().get_first_node_in_group("twin_request")
	InputRouter.set_active_character("maximo")
	c.global_position = box.to_global(Vector3.BACK*.91)
	m.global_position = box.to_global(Vector3.BACK*1.64)
	await frames(5)
	await tap("twin_request")
	await frames(107)
	check(order.step==Request.Step.SEARCH and InputRouter.active_character_id=="constantino","Máximo dibuja el pedido de bloques en planta alta")
	await tap("twin_request")
	await frames(96)
	check(order.step==Request.Step.RETURN and order.sample=="bloques","Constantino toma la muestra del pasillo")
	for i in 420:
		if driver._walk(1,chute.global_position+Vector3.FORWARD*.27,.35):
			break
		await frames(1)
	driver.release()
	await frames(6)
	check(c._find_nearest_interactable()==chute,"llegar al conducto desde la cómoda")
	dog.global_position = c.global_position+Vector3.LEFT*.85
	check(not chute.can_interact(m) and chute.can_interact(c),"atajo exclusivo")
	await tap("interact")
	await frames(39)
	check(house.floor_number(c.global_position)==0 and house.floor_number(m.global_position)==1,"sólo baja Constantino")
	check(house.floor_number(dog.global_position)==1,"Tiimo no atraviesa la tapa")
	await tap("tiimo_command")
	var at_stairs := false
	var m_stairs := 0
	var arrived := false
	for i in 900:
		await frames(1)
		if dog.global_position.distance_to(house.stairways[1].global_position)<.65:
			at_stairs = true
		if m.is_busy and m._busy_item == house.stairways[1]:
			m_stairs += 1
		if dog._bark_cd>0.:
			arrived = true
		if arrived and order._can_share():
			break
	print("Conducto: ",m.global_position," ",c.global_position," ",dog.global_position," ",m_stairs)
	check(at_stairs and arrived and dog.global_position.distance_to(c.global_position)<1.2,"Tiimo se reúne por la escalera")
	check(m_stairs>=87 and house.floor_number(m.global_position)==0,"Máximo recorre el tramo a ritmo normal")
	check(order._can_share(),"tras el atajo se encuentran sin obstáculos a distancia de compartir el dibujo")
	await tap("twin_request")
	for i in 3*Engine.physics_ticks_per_second:
		if order.step!=Request.Step.HANDOFF:
			break
		await frames(1)
	check(order.step==Request.Step.DONE and m.spare_parts==2,"entrega real tras reunirse en el lavadero")
	await tap_lb()
	check(InputRouter.active_character_id=="maximo","cambiar de gemelo tras el encuentro")


func _journey() -> void:
	InputRouter.set_active_character("constantino")
	c.global_position = Vector3(2.84,0,.03)
	c._handle_interact_action()
	m.global_position = house.stairways[2].global_position + Vector3.FORWARD*.8
	InputRouter.set_active_character("maximo")
	await frames(8)
	check(c.is_busy and c._busy_item==chair,"Seguir no interrumpe el levantamiento")
	await frames(67)
	check(c.is_carrying_chair and not c.is_busy,"el compañero termina su acción antes de buscar la escalera")
	for floor_id in [2,-1]:
		m.global_position = house.stairways[floor_id].global_position + Vector3.FORWARD*.8
		var visited := []
		for i in 900:
			await frames(1)
			if c.is_busy and c._busy_item and c._busy_item.is_in_group("stairs"):
				if not visited.has(c._busy_item.floor_id):
					visited.append(c._busy_item.floor_id)
			elif c.global_position.distance_to(m.global_position)<2.:
				break
		print("Recorrido ",visited," ",c.global_position," -> ",m.global_position)
		check(visited==([0,1] if floor_id==2 else [2,1,0]),"cada tramo en orden sin atajos")
		check(c.global_position.distance_to(m.global_position)<2. and not c.is_busy,"reunirse en el piso "+str(floor_id))
		check(c.global_position.distance_to(m.global_position)>=.62,"no superponer los gemelos si el líder espera en el descanso")
	check(not c.is_carrying_chair and chair.can_interact(c) and house.floor_number(chair.global_position)==0,"la carga queda en planta baja")


func _captivity(parent: Node) -> void:
	GameState.set_phase(GameState.PHASE_SIEGE)
	m.global_position = Vector3(-2.,0.,0.)
	c.global_position = Vector3(-1.,0.,0.)
	var thief: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	parent.add_child(thief)
	thief.global_position = Vector3(-2.,0.,-1.)
	thief._begin_grab_twin(m)
	check(m.is_in_escape_qte and InputRouter.active_character_id=="constantino","cambio al libre durante el agarre")
	await tap("switch_next")
	check(InputRouter.active_character_id=="constantino","no seleccionar al que están llevando")
	for i in 45:
		if thief._qte_cursor>=.45:
			break
		await frames(1)
	await tap("interact")
	check(m.is_grab_immune() and not m.is_being_carried and not c.is_busy,"escapar sin activar otra acción en 1P")
	thief.queue_free()
	await tap("select_maximo")
	check(InputRouter.active_character_id=="maximo","seleccionar después de zafar")
	var seat := Vector3(-2.,0.,1.5)
	m.set_captured(seat,28.)
	c.global_position = seat+Vector3.RIGHT*.55
	await tap("select_maximo")
	check(m.is_captured and InputRouter.active_character_id=="constantino","no cambiar al cautivo")
	await tap_lb()
	check(InputRouter.active_character_id=="constantino","LB conserva el control del rescatista")
	await tap("interact")
	await frames(124)
	check(not m.is_captured,"el hermano libre puede rescatar")
	await tap_lb()
	check(InputRouter.active_character_id=="maximo","volver al rescatado")
