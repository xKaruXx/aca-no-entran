extends Node
## Prueba las acciones locales y el efecto real por solapamiento físico.
var errors := 0
var checks := 0
var grips := {}


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",label)
		errors += 1


func wait_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func tap(action: String) -> void:
	Input.action_press(action)
	await wait_frames(3)
	Input.action_release(action)
	await wait_frames(3)


func check_surface(hand: Dictionary, label: String) -> void:
	# En los aros el objetivo está en el eje del tubo. En los demás objetos
	# coincide con la superficie, salvo el redondeo de las mallas de tela.
	var solid = hand.get("solid")
	check(solid != null and absf(solid.distance(hand.target))<.013,"superficie de agarre "+label)


func check_chair(trap: TrapBase) -> void:
	var active := trap.trap_id == "silla"
	check(is_instance_valid(trap._chair)==active,"silla creada sólo para su trampa "+trap.trap_id)
	check(trap.chair_blocker_shape.disabled!=active and trap.chair_blocker.collision_layer==int(active),
			"bloqueo de la silla "+trap.trap_id)
	if active:
		check(trap.find_children("*","MeshInstance3D",true,false).size()==1,"una única malla de silla")


func measure_grip(twin: BaseCharacter) -> void:
	# Godot restaura la pose después de aplicar los modificadores. Medir aquí,
	# cuando los nudillos todavía reflejan el agarre de este fotograma.
	var assembly := twin._assembly
	if not assembly or twin.get_busy_progress()<.36:
		return
	var key := twin.character_id+"/"+assembly.kind
	if grips.has(key):
		return
	grips[key] = true
	var hands := assembly.contacts
	check(hands.has_all(["Left","Right"]),"dos apoyos en "+key)
	var sk := twin._skeleton
	for side in hands:
		var target: Vector3 = hands[side].target
		check(target.is_finite() and hands[side].weight>.0,"contacto activo "+key+" "+side)
		check_surface(hands[side],key+" "+side)
		if hands[side].weight>.9:
			var knuckle := sk.get_bone_global_pose(sk.find_bone(side+"MiddleProximal")).origin
			check(sk.to_global(knuckle).distance_to(target)<.092,"mano cerca del objeto "+key+" "+side)
			var physics = twin._retarget_animator.overlay.hands[side].physics
			check(physics.capsules.size()==15 and physics.touching>0,"contacto de las falanges "+key+" "+side)
			check(physics.depth<.003,"sin penetración mayor a 3 mm "+key+" "+side)
	if assembly.kind=="detergente":
		check(assembly.stream.visible_instance_count>0,"chorro al inclinar la botella")


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	GameState.unlocked_act = 6
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var w = main.get_node("WaveDirector")
	var m = main.get_node("Characters/Maximo")
	var c = main.get_node("Characters/Constantino")
	ConfigLoader.game_config["tutorial"]["enabled"] = false
	InputRouter.set_coop_mode("2p_local")
	InputRouter.joypad_deadzone = 2.
	main.get_node("Tiimo").set_physics_process(false)
	var center := Vector3(4,0,-2.82)
	for act in [2,6]:
		GameState.act = act
		EventBus.start_game_requested.emit()
		await wait_frames(5)
		if act==2:
			for twin in [m,c]:
				twin._retarget_animator.overlay.modification_processed.connect(measure_grip.bind(twin))
		m.global_position = Vector3(-1.2,0,3.99)
		c.global_position = Vector3(4,0,4.7)
		await wait_frames(4)
		await tap("cycle_trap")
		await tap("p2_cycle_trap")
		check(m.selected_trap_id == ("bloques" if act == 2 else "harina"), "selección P1")
		check(c.selected_trap_id == ("alarma" if act == 2 else "red"), "selección P2")
		for twin in [m,c]:
			if twin._find_nearest_interactable():
				twin.global_position = Vector3(-5.8,0,-2.4) if twin == m else Vector3(6,0,4.6)
		await tap("interact")
		await tap("p2_interact")
		check(m.is_busy and c.is_busy and m._laying != null and c._laying != null,"armado en simultáneo")
		m.cancel_timed_action()
		check(m.pocket_items.size() == 2 and not m._laying and not m._assembly,"interrupción sin consumo ni agarre")
		await tap("interact")
		await wait_frames(158)
		check(w._traps_container.get_child_count()==2,"colocación de ambas trampas")
		check(m.pocket_items.size() == 1 and c.pocket_items.size() == 1,"descuento")
		check(m.selected_trap_id == "bolitas" and c.selected_trap_id == "detergente","volver a la selección disponible")
		check(GameState.twin_exp.constantino > 0 and GameState.twin_exp.maximo == 0,"XP de armado solo al completar")
		check(GameState.knows_trap("red") == (act>=5),"recetas disponibles según el acto")
		for obj in w._traps_container.get_children():
			check_chair(obj)
			obj.queue_free()
	await wait_frames(2)
	await tap("interact")
	await tap("p2_interact")
	await wait_frames(22)
	for twin in [m,c]:
		twin.cancel_timed_action()
		twin._retarget_animator.overlay.modification_processed.disconnect(measure_grip.bind(twin))
		check(not twin._assembly and twin.pocket_items.size()==1,"soltar el recipiente sin gastar")
	check(grips.has_all(["maximo/bloques","constantino/alarma","maximo/harina","constantino/red","maximo/bolitas","constantino/detergente"]),"agarres de las seis trampas")

	# El segundo jugador también ve su sombra fuera del living.
	m.global_position = Vector3(2,0,3)
	c.global_position = Vector3(76,0,-1)
	for twin in [m,c]:
		twin._set_flashlight_enabled(false)
		twin.fear_level = 0.
	c.fear_level = 66.
	await wait_frames(133)
	var shades := get_tree().get_nodes_in_group("hallucinations")
	check(c.is_paralyzed and not m.is_paralyzed and shades.size()==1,"susto de P2")
	check(not shades.is_empty() and shades[0].global_position.x>60,"sombra en planta alta")
	m.global_position = c.global_position + Vector3.LEFT*1.3
	await wait_frames(5)
	check(m.together and c.together and not c.is_paralyzed and get_tree().get_nodes_in_group("hallucinations").is_empty(),"reencuentro a oscuras")
	var initial: float = c.fear_level
	await wait_frames(20)
	check(c.fear_level<initial,"el miedo baja al estar juntos")
	m.global_position = Vector3(2,0,3)
	await wait_frames(126)
	check(c.is_paralyzed,"nuevo susto separado")
	await wait_frames(62)
	check(not c.is_paralyzed,"parálisis de un segundo")
	EventBus.power_restored_changed.emit(true)
	await wait_frames(4)
	check(get_tree().get_nodes_in_group("hallucinations").is_empty(),"la luz despeja las sombras")
	var rug := get_tree().get_first_node_in_group("folding_rug")
	rug.update_use(m,1.)
	await wait_frames(39)
	check(rug._height[16]>.09,"pliegue de la alfombra")
	var saved_pose: Transform3D = m.visual_root.global_transform
	m.visual_root.global_transform = Transform3D(Basis.IDENTITY,rug.global_position+Vector3.BACK*.24)
	var rug_hands := preload("res://scripts/characters/trap_contacts.gd").rug(m,rug,.68)
	m.visual_root.global_transform = saved_pose
	check(rug_hands.has_all(["Left","Right"]),"dos puntos de apoyo sobre la alfombra")
	for side in rug_hands:
		check_surface(rug_hands[side],"alfombra "+side)
		check(rug_hands[side].target.y>rug.global_position.y+.07,"la superficie sigue el pliegue "+side)
	rug.step_on(rug.global_position,true)
	await wait_frames(95)
	check(rug._height[16]<.01,"la alfombra se asienta")
	m.global_position = Vector3(72,0,4)
	c.global_position = Vector3(73,0,4)
	w._spawn_interval = 999
	EventBus.start_wave_requested.emit()
	var street = main.find_child("Neighborhood",true,false)
	street._car_at = INF
	street._flash_at = INF
	street._event_at = INF
	w._spawn_next_thief()
	var first = w._enemies_container.get_child(0)
	var other = w._enemies_container.get_child(1)
	for id in ["bloques","alarma","harina","red"]:
		for t in [first,other]:
			t._clear_toy()
			t.state = ThiefNovato.State.PATROL
			t.global_position = center + Vector3.LEFT * (3. if t == first else 4.)
			t.current_moral = 400
			t.velocity = Vector3.ZERO
			t._state_timer = 100
			t._distraction_cd = 0
			t._apply_outside_stealth_mode(false)
		w.place_pocket_trap(id,center,"")
		await wait_frames(6)
		check(first.current_moral == 400, "fuera del radio "+id)
		if id == "harina":
			other.global_position = center + Vector3.RIGHT*2.
			first.apply_trap_hit("detergente",ConfigLoader.get_trap_config("detergente"),center)
		first.global_position = center
		await wait_frames(12)
		check(first._toy_reaction == id and first.current_moral < 400,"colisión "+id)
		match id:
			"bloques":
				var burst := get_tree().get_first_node_in_group("loose_toys")
				check(burst != null and burst.pieces.size()==9,"media carga de bloques físicos")
				var count := 0
				for brick in w._traps_container.get_child(0)._scatter.toy.get_children():
					count += int(brick.visible)
				check(count==9,"reserva de la segunda carga")
			"alarma":
				check(other.state == ThiefNovato.State.INVESTIGATE, "atraer al vecino")
			"harina":
				check(other._toy_reaction == id, "nube de grupo")
				check(first.current_moral < 320,"combo con detergente")
			"red":
				other.global_position = center + Vector3.FORWARD*.45
				await wait_frames(14)
				check(first._net != null and other._net != null, "dos intrusos enredados")
				var snapshot: PackedVector3Array = first._net.points.duplicate()
				check(snapshot.size()==84,"nudos de la red")
				GameState.set_notebook_open(true)
				await wait_frames(7)
				check(snapshot==first._net.points,"red en pausa")
				GameState.set_notebook_open(false)
				await wait_frames(26)
				check(snapshot!=first._net.points,"red flexible")
		for obj in w._traps_container.get_children():
			obj.queue_free()
		await wait_frames(105)
	await wait_frames(380)
	check(not first._net and not other._net, "fin de la red")
	check(get_tree().get_nodes_in_group("loose_toys").is_empty(),"limpieza del rebote")
	for t in [first,other]:
		t.set_physics_process(false)
		t.global_position = center+Vector3.LEFT*4.
		t.state = ThiefNovato.State.PATROL
		t.current_moral = 400
		t.velocity = Vector3.ZERO
	w.place_free_chair_trap(center,"")
	check_chair(w._traps_container.get_child(0))
	w._traps_container.get_child(0)._trigger_on_thief(first)
	await wait_frames(35)
	var chair = get_tree().get_first_node_in_group("fallen_chairs")
	check(chair!=null and chair.pieces[0].global_basis.y.y<.85,"vuelco de la silla")
	await wait_frames(151)
	check(get_tree().get_nodes_in_group("fallen_chairs").is_empty(),"fin del rebote de la silla")
	# La misma nube puede alcanzar a dos ladrones que siguen un único señuelo.
	var bonuses: Array[int] = []
	EventBus.exp_changed.connect(func(_total: int, points: int, key: String):
		if key == "twin_ambush":
			bonuses.append(points))
	for t in [first,other]:
		t.global_position = center + Vector3.LEFT*.38
		t.state = ThiefNovato.State.PATROL
		t._distraction_cd = 0.
	EventBus.decoy_noise_emitted.emit(center,4.,"constantino")
	check(first.state==ThiefNovato.State.INVESTIGATE and other.state==first.state,"dos atraídos")
	w.place_pocket_trap("harina",center,"maximo")
	w._traps_container.get_child(0)._trigger_on_thief(first)
	check(bonuses.size()==2 and bonuses[0]>0 and bonuses[0]==bonuses[1],"un premio por hermano y emboscada")
	check(first._lured_by.is_empty() and other._lured_by.is_empty(),"ambos señuelos consumidos")
	for t in [first,other]:
		t.state = ThiefNovato.State.PATROL
		t.global_position = center+Vector3.LEFT*4.
		t._distraction_cd = 0.
		t._clear_toy()
	for obj in w._traps_container.get_children():
		obj.queue_free()
	EventBus.decoy_noise_emitted.emit(center,6.,"maximo")
	check(not first.consume_ambush("maximo"),"sin premio en solitario con el mismo personaje")
	check(other.consume_ambush("constantino") and not other.consume_ambush("constantino"),"papeles invertidos, sin repetir")
	first._distraction_cd = 0.
	first.state = ThiefNovato.State.PATROL
	EventBus.decoy_noise_emitted.emit(center,6.,"")
	check(not first.consume_ambush("constantino"),"los ruidos incidentales no dan experiencia")
	await wait_frames(130)
	first.state = ThiefNovato.State.PATROL
	# Verificar la activación, las cargas y la reutilización con entradas reales.
	var fixed_once := false
	for id in ["detergente","bolitas","bolitas","bolitas"]:
		w.place_pocket_trap(id,center,"maximo")
		var trap = w._traps_container.get_child(0)
		check_chair(trap)
		trap._trigger_on_thief(first)
		first.state = ThiefNovato.State.PATROL
		if id=="detergente":
			await wait_frames(6)
			check(trap._scatter.drops.size()==42 and trap._scatter.age<.3,"salpicadura")
			trap.queue_free()
		else:
			var balls := get_tree().get_first_node_in_group("loose_toys")
			check(balls!=null and balls.pieces.size()==32,"bolitas físicas")
		await wait_frames(172)
		if id == "detergente":
			continue
		var remains := get_tree().get_first_node_in_group("remnants")
		m.global_position = center+Vector3.LEFT*.78
		c.global_position = center+Vector3.RIGHT*.86
		await wait_frames(4)
		check(remains and remains.can_interact(m) and not remains.can_interact(c),"solo Máximo")
		if not fixed_once:
			await tap("interact")
			check(m.is_busy,"reparación con demora")
			await wait_frames(12)
			check(remains.contacts.has_all(["Left","Right"]) and remains.parts.position.y>.02,"recoger las piezas con ambas manos")
			for side in remains.contacts:
				check_surface(remains.contacts[side],"repuestos "+side)
			m.cancel_timed_action()
			check(not remains.used and m.spare_parts==0,"cancelar no gasta")
			check(remains.contacts.is_empty() and remains.parts.position.is_zero_approx() and not remains.preview,"soltar y devolver las piezas")
			fixed_once = true
		elif m.spare_parts == 0:
			await tap("cycle_trap")
			check(remains.option=="parts","seleccionar piezas")
		else:
			await tap("cycle_trap")
			await tap("cycle_trap")
			check(remains.option=="detergente","otra receta aprendida")
		var choice: String = remains.option
		await tap("interact")
		await wait_frames(223)
		if choice=="parts":
			check(m.spare_parts==1,"guardar la pieza")
		else:
			var rebuilt = w._traps_container.get_child(0)
			check(rebuilt is TrapBase and rebuilt.trap_id==choice and rebuilt.recycled and rebuilt._charges_left==1 and m.spare_parts==0,"rearmado "+choice)
			if rebuilt is TrapBase:
				rebuilt._trigger_on_thief(first)
				first.state = ThiefNovato.State.PATROL
			await wait_frames(173)
			check(get_tree().get_nodes_in_group("remnants").is_empty(),"sin bucle de reciclaje")
		m.global_position = Vector3(72,0,4)
		c.global_position = Vector3(73,0,4)
	check(GameState.twin_exp.maximo>0,"XP de Máximo al activarse sus trampas")
	await check_bursts(w.house,center)
	m.global_position = center
	m.spare_parts = 2
	m.selected_trap_id = "bloques"
	check(m.can_craft("bloques") and not m.can_craft("silla") and not m.can_craft("desconocida"),"solo diseños aprendidos y portátiles")
	await tap("interact")
	check(m.is_busy and m.spare_parts==2,"montaje portátil iniciado")
	m.cancel_timed_action()
	await tap("interact")
	await wait_frames(172)
	check(m.spare_parts==0 and w._traps_container.get_child_count()==1 and w._traps_container.get_child(0).recycled,"fabricación en otro sitio")
	EventBus.return_to_menu_requested.emit()
	await wait_frames(5)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(errors)


func check_bursts(house: Node3D, center: Vector3) -> void:
	const FX := preload("res://scripts/traps/toy_feedback.gd")
	FX.collect_audio(true)
	for kind in FX.EFFECTS.keys()+["paso","paso_suave"]:
		var clip = FX.sounds.get(kind)
		var seconds: float = FX.EFFECTS[kind][4] if kind in FX.EFFECTS else .8
		check(clip is AudioStreamWAV and absf(clip.get_length()-(seconds-.09))<.001,
				"audio precalculado con la duración correcta de "+kind)
	var unique := {}
	for id in ["bolitas","detergente","silla","red","alfombra","bloques","pelota","alarma","harina"]:
		var instance := FX.new()
		house.add_child(instance)
		instance.start(id,center,1.)
		check(instance.burst != null,"secuencia de "+id)
		var atlas: Texture2D = instance.burst.material_override.get_shader_parameter("sheet")
		check(atlas.get_size()==Vector2(1536,1536) and not unique.has(atlas),"atlas propio de 36 cuadros "+id)
		unique[atlas] = true
		instance.queue_free()
	var flour := FX.new()
	var alarm := preload("res://scripts/traps/toy_feedback.gd").new()
	house.add_child(flour)
	house.add_child(alarm)
	flour.start("harina",center,2.55)
	alarm.start("alarma",center+Vector3.RIGHT*72.,1.)
	await wait_frames(18)
	check(flour.burst.name == "Harina" and alarm.burst.name == "Ondas","dos efectos simultáneos en pisos distintos")
	check(flour.burst.material_override.get_shader_parameter("sheet") != alarm.burst.material_override.get_shader_parameter("sheet"),"atlas diferentes")
	check(flour.burst.get_instance_shader_parameter("phase") < alarm.burst.get_instance_shader_parameter("phase"),"ritmos independientes")
	GameState.set_notebook_open(true)
	var time_before := flour.elapsed
	await wait_frames(12)
	check(flour.elapsed == time_before,"pausa del efecto en el cuaderno")
	GameState.set_notebook_open(false)
	await wait_frames(65)
	check(not is_instance_valid(alarm) and is_instance_valid(flour),"primero termina la alarma")
	await wait_frames(31)
	check(not is_instance_valid(flour),"desaparece la harina")
