extends Node
## Se sitúan los personajes al principio de cada escenario. Las acciones pasan
## por los dos mandos virtuales, los temporizadores y los cuerpos del juego.
const Lift := preload("res://scripts/world/team_lift.gd")
const Request := preload("res://scripts/core/twin_request.gd")
var driver := preload("res://scripts/tests/live_defender.gd").new()
var pads: Array[int] = [9]
var m: BaseCharacter
var c: BaseCharacter
var order: Request
var note
var checks := 0
var errors := 0
var max_foot_error := 0.
var max_knee_error := 0.
var max_palm_y := -1.
var max_slope := 0.
var braces := {}
var steps := {}


# Medir después de los modificadores. El que ayuda permanece arrodillado
# durante el ascenso y hasta que la última zapatilla deja la espalda.
func record(twin: BaseCharacter) -> void:
	if not twin._busy_item is Lift:
		return
	var shelf: Lift = twin._busy_item
	if not shelf.climber:
		return
	var p := shelf.climber.get_busy_progress()
	var rig = twin._retarget_animator.overlay
	var sk := twin._skeleton
	if twin==shelf.supporter and p>.28 and p<.84:
		braces[twin.character_id] = true
		var hip := sk.to_global(sk.get_bone_global_pose(rig._bones.Hips).origin)
		var head := sk.to_global(sk.get_bone_global_pose(rig._bones.Head).origin)
		max_slope = maxf(max_slope,absf(hip.direction_to(head).y))
		for side in ["Left","Right"]:
			var knee := sk.to_global(sk.get_bone_global_pose(rig._bones[side+"LowerLeg"]).origin)
			max_knee_error = maxf(max_knee_error,absf(knee.y-shelf.global_position.y-.042))
			var hand = rig.hands[side]
			var inward: Vector3 = -hand.sign_x*(sk.global_basis*hand.frame(sk).z).normalized()
			max_palm_y = maxf(max_palm_y,inward.y)
	elif twin==shelf.climber and p>.27 and p<.857 and not rig.treads.is_empty():
		var heights: Array[float] = []
		for side in ["Left","Right"]:
			var id: int = rig._bones[side+"Foot"]
			var sole := sk.to_global(sk.get_bone_global_pose(id).origin)
			sole.y -= absf(sk.get_bone_global_rest(id).origin.dot(rig.axis_up))*sk.global_basis.y.length()
			max_foot_error = maxf(max_foot_error,sole.distance_to(rig.treads[side]))
			heights.append(sole.y-shelf.global_position.y)
		if heights.min()<.012 and heights.max()>.37:
			steps[twin.character_id+("sube" if p<.5 else "baja")] = true


func check(ok: bool,desc: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",GameState.act," ",desc)


func frames(n := 4) -> void:
	for i in n:
		await get_tree().physics_frame


func tap(p: int,button := JOY_BUTTON_DPAD_LEFT) -> void:
	driver._tap(p,button)
	await frames(3)
	driver.release()
	await frames(3)


func _ready() -> void:
	await frames(1)
	GameState.progress_file = "user://dupla_%d.cfg"%Time.get_ticks_usec()
	InputRouter._pad_source = func(): return pads
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	m = main.get_node("Characters/Maximo")
	c = main.get_node("Characters/Constantino")
	order = get_tree().get_first_node_in_group("twin_request")
	note = main.get_node("PrototypeHUD/DesignLayer/TwinNote")
	if not order or not note:
		get_tree().quit(1)
		return
	driver.setup(main,[m,c],true)
	m._skeleton.skeleton_updated.connect(record.bind(m))
	c._skeleton.skeleton_updated.connect(record.bind(c))
	check(GameState.select_slot(1,true),"partida aislada")
	GameState.set_difficulty("banda_del_barrio")
	await start(2,true)
	var lifts := get_tree().get_nodes_in_group("team_lifts")
	check(lifts.size()==1 and lifts[0].clock,"la cocina aparece en el segundo acto")
	await solo(lifts[0])
	EventBus.return_to_menu_requested.emit()
	await frames()
	pads.append(13)
	await start(4,false)
	lifts = get_tree().get_nodes_in_group("team_lifts")
	check(lifts.size()==2,"se suma el banco del garaje")
	if lifts.size()==2:
		await invitations(lifts[0],lifts[1])
		for shelf: Lift in lifts:
			await back_out(shelf)
			await swap_roles(shelf)
	for shelf: Lift in lifts:
		if not shelf.clock:
			await duo(shelf)
	print("Caballito, error máximo de las suelas (mm) ",max_foot_error*1000.)
	check(max_foot_error<.009,"las plantas alcanzan los apoyos después del ajuste de piernas")
	check(braces.size()==2 and max_slope<.22,"ambos hermanos ponen la espalda horizontal")
	check(max_knee_error<.007,"las dos rodillas permanecen en el suelo")
	check(max_palm_y<-.76,"las palmas miran al suelo")
	check(steps.size()==4,"ambos hermanos suben y bajan un pie por vez")
	await extra_order()
	await watch()
	if not lifts.is_empty():
		await siege_exit(lifts[0])
	print("DUPLA ",checks," comprobaciones, ",errors," errores")
	get_tree().quit(errors)


func start(act: int,one: bool) -> void:
	driver.solo = one
	InputRouter.set_coop_mode(InputRouter.MODE_1P if one else InputRouter.MODE_2P_LOCAL)
	InputRouter.set_active_character("maximo")
	GameState.unlocked_act = act
	GameState.act = act
	EventBus.start_game_requested.emit()
	await frames(12)
	m.pocket_items.clear()
	c.pocket_items.clear()


func stage(first: Vector3,second: Vector3) -> void:
	m.global_position = first
	c.global_position = second
	m.velocity = Vector3.ZERO
	c.velocity = Vector3.ZERO
	await frames(6)


func reach_shelf(shelf: Lift) -> void:
	for i in ceili(Lift.DURATION*Engine.physics_ticks_per_second):
		if not shelf.climber or shelf.climber.get_busy_progress()>=.54:
			break
		await frames(1)


func solo(shelf: Lift) -> void:
	var at := shelf.global_position
	c.equip_backpack()
	var bag_rest := c._backpack_prop.transform
	await stage(at+Vector3(-.33,0,.68),at+Vector3(-.24,0,2.99))
	check(order.lift==shelf and order.lift_actor==m and note.visible,"se ofrece caballito al llegar")
	check(m._find_nearest_interactable() is InteractiveContainer,"A sigue abriendo la alacena")
	await tap(0)
	check(shelf.caller==m or shelf.climber==m,"invitación al compañero automático")
	for i in 160:
		if m.is_busy: break
		await frames(1)
	check(m.is_busy and c.is_busy and shelf.climber==m,"Tino se acerca para ayudar en solitario")
	await reach_shelf(shelf)
	check(m.visual_root.position.y>.38 and shelf.prize.visible,"Máximo trepa hasta el despertador")
	check_pose(m,c)
	check(c.has_backpack and c._backpack_prop.visible and absf(c._backpack_prop.position.x)>.16,"el apoyo queda libre sin perder la mochila")
	c.cancel_timed_action()
	await frames()
	check(not m.is_busy and not c.is_busy and m.visual_root.position.y==0.,"una interrupción baja y libera a ambos")
	check(c._backpack_prop.transform.is_equal_approx(bag_rest) and c._retarget_animator.overlay.kneel==0.,"interrumpir restaura mochila y postura")
	check(not shelf.collected and shelf.prize.visible and m.pocket_items.is_empty(),"se puede reintentar")
	for actor: BaseCharacter in [m,c]:
		actor.add_pocket_item("bolitas",actor.get_free_pocket_slots())
	await tap(0)
	check(not m.is_busy and not c.is_busy and not shelf.collected,"no se pierde el reloj con ambos bolsillos llenos")
	m.pocket_items.clear()
	await tap(0)
	await reach_shelf(shelf)
	await check_grip(m,c)
	await frames(62)
	check(shelf.collected and m.get_pocket_count("alarma")==1 and not shelf.prize.visible,"un despertador por alacena")
	check(c.has_backpack and c._backpack_prop.visible and c._backpack_prop.transform.is_equal_approx(bag_rest),"vuelve a llevar la mochila después de ayudar")
	check(not shelf.in_reach(m),"no se duplica la alarma")


func invitations(first: Lift,second: Lift) -> void:
	await stage(first.helper_target(),second.helper_target())
	await tap(0)
	await tap(1)
	check(first.caller==m and not second.caller and not order.lift_ready,"una sola invitación aunque estén en ambientes distintos")
	check(note.countdown.visible and note.title.text.begins_with("P2 ") and note.position.x>640,"P2 recibe su invitación a la derecha")
	check(note.prompt.text==tr("LIFT_KITCHEN" if first.clock else "LIFT_GARAGE"),"destino al estar separados")
	check(note.countdown.text=="%d s"%int(Lift.INVITE_TIME),"reloj inicial")
	await tap(0,JOY_BUTTON_BACK)
	var remaining := first.wait_time
	await frames(14)
	check(GameState.is_notebook_open and remaining==first.wait_time,"la pausa no consume el pedido")
	await tap(0,JOY_BUTTON_B)
	await tap(0)
	check(not first.caller and not note.countdown.visible and not c.is_busy,"el solicitante retira el pedido")
	await tap(1)
	check(second.caller==c and note.title.text.begins_with("P1 ") and note.position.x<640,"P1 recibe su invitación a la izquierda")
	await frames(ceili((Lift.INVITE_TIME-2.)*Engine.physics_ticks_per_second))
	check(note.countdown.text=="2 s" and note.time_left<=2./Lift.INVITE_TIME,"el aviso muestra el tiempo real restante")
	await frames(2*Engine.physics_ticks_per_second)
	check(not second.caller and not note.countdown.visible and not m.is_busy,"el pedido vence sin forzar la ayuda")
	await tap(0)
	await stage(Vector3.ZERO,second.helper_target())
	check(not first.caller and order.lift==second,"alejarse libera la invitación")


func back_out(shelf: Lift) -> void:
	await stage(shelf.helper_target()+Vector3.LEFT*.37,shelf.helper_target()+Vector3.RIGHT*.37)
	await tap(0)
	await tap(1)
	await frames(98)
	var hud := note.get_parent() as HudDesignLayer
	var p := m.get_busy_progress()
	check(shelf.can_back_out() and p>.39 and p<.48,"pueden bajar antes de tomar el premio")
	check(not note.visible and not note.countdown.visible,"sin pedido residual al trepar")
	for id: String in InputRouter.PLAYABLE_IDS:
		check("Left" in hud._belts[id].info.get_node("ControlGlyphs").icons,"cada mando muestra cómo cancelar")
	await tap(0 if shelf.clock else 1)
	check(shelf.returning and m.is_busy and c.is_busy and m.get_busy_progress()<p,"ambos pueden iniciar la bajada sin salto")
	await frames(24)
	check(m.get_busy_progress()==c.get_busy_progress() and c._retarget_animator.overlay.kneel>.9,"el apoyo espera hasta que bajen los pies")
	await frames(60)
	check(not m.is_busy and not c.is_busy and not shelf._rim.visible,"los dos recuperan el control")
	check(not shelf.collected and shelf.prize.visible and shelf.sparkle.visible and m.spare_parts==0 and m.get_pocket_count("alarma")==0,"volver a bajar no gasta el premio")


func swap_roles(shelf: Lift) -> void:
	var top := c if shelf.clock else m
	var base := m if shelf.clock else c
	await stage(shelf.helper_target()+Vector3.LEFT*.37,shelf.helper_target()+Vector3.RIGHT*.37)
	if shelf.clock:
		c.add_pocket_item("bolitas",c.get_free_pocket_slots())
	await tap(1 if shelf.clock else 0)
	await tap(0 if shelf.clock else 1)
	await reach_shelf(shelf)
	check(shelf.climber==top and shelf.supporter==base,"invertir los papeles en la repisa")
	await check_grip(top,base)
	if shelf.clock:
		await frames(59)
		check(shelf.collected and m.get_pocket_count("alarma")==1 and c.get_pocket_count("alarma")==0,"el hermano con lugar guarda el reloj")
		c.pocket_items.clear()
		m.pocket_items.clear()
	else:
		top.cancel_timed_action()
		await frames()
		check(not shelf.collected and not base.is_busy and m.spare_parts==0,"soltar la caja al bajar no la cobra")


func duo(shelf: Lift) -> void:
	var at := shelf.global_position
	await stage(at+Vector3(-.37,0,.83),at+Vector3(.36,0,.735))
	await tap(1)
	check(shelf.caller==c and not m.is_busy and not c.is_busy,"P2 pide caballito sin desplazar a P1")
	check(order.lift_actor==m and "Left" in note.prompt.get_node("ControlGlyphs").icons,"señal y cruceta del otro jugador")
	await tap(0)
	await reach_shelf(shelf)
	check(c.visual_root.position.y>.38 and shelf.supporter==m,"P2 trepa sobre P1")
	check(not shelf.can_back_out() and c.get_busy_progress()==m.get_busy_progress(),"una vez levantada la caja los dos siguen juntos")
	check(get_viewport().get_camera_3d().size<5.6,"la cámara se acerca durante la preparación")
	check(shelf._rim.visible and shelf._rim.light_energy>0.,"el reflejo permite ver la trepada a oscuras")
	check_pose(c,m)
	await tap(0,JOY_BUTTON_BACK)
	var progress := c.get_busy_progress()
	await frames(15)
	check(GameState.is_notebook_open and progress==c.get_busy_progress(),"abrir el cuaderno congela ambos apoyos")
	await tap(0,JOY_BUTTON_B)
	await check_grip(c,m)
	EventBus.power_restored_changed.emit(true)
	await frames(4)
	check(not shelf._rim.visible,"al volver la luz se apaga el reflejo")
	EventBus.power_restored_changed.emit(false)
	await frames(63)
	check(shelf.collected and m.spare_parts==2 and not m.is_busy and not c.is_busy,"las herramientas llegan a Maxi aunque trepe Tino")


func siege_exit(shelf: Lift) -> void:
	shelf.reset_interactable()
	m.pocket_items.clear()
	c.pocket_items.clear()
	await stage(shelf.helper_target()+Vector3.LEFT*.4,shelf.helper_target()+Vector3.RIGHT*.4)
	await tap(0)
	await tap(1)
	await reach_shelf(shelf)
	check(shelf.climber==m and GameState.phase==GameState.PHASE_SIEGE,"se puede colaborar durante la defensa")
	check(get_viewport().get_camera_3d().size>8.,"mantener la visión de la casa en plena defensa")
	EventBus.return_to_menu_requested.emit()
	await frames(8)
	check(not c.is_busy and not m.is_busy and m.visual_root.position.y==0.,"volver al menú a mitad de maniobra libera a la dupla")


func check_pose(top: BaseCharacter,base: BaseCharacter) -> void:
	var feet: Dictionary = top._retarget_animator.overlay.treads
	check(not feet.is_empty(),"apoyo de los pies")
	for twin: BaseCharacter in [top,base]:
		var rig = twin._retarget_animator.overlay
		check(not twin._hand_flashlight.visible and rig.contacts.size()==2,"ambas manos libres y con objetivos")
		for side in ["Left","Right"]:
			if rig.contacts.has(side):
				var ph = rig.hands[side].physics
				check(ph.touching>0 and ph.depth<.003 and absf(ph.gap)<.003,twin.character_id+" "+side+" sostiene sin atravesar")
				if twin==base and feet.has(side):
					var shelf: Lift = top._busy_item
					var shoe := shelf.to_local(feet[side])
					var hand := shelf.to_local(rig.contacts[side].target)
					check(hand.y<.04 and rig.contacts[side].grip=="support","ambas manos apoyadas en el piso")
					check(absf(shoe.x)<.115 and absf(shoe.z-Lift.BACK_Z)<.07 and shoe.y>.38 and shoe.y<.46,"el pie descansa sobre la espalda")


func check_grip(top: BaseCharacter,base: BaseCharacter) -> void:
	var gap := 0.
	var depth := 0.
	var shelf: Lift = top._busy_item
	if not shelf:
		check(false,"mantener la acción hasta alcanzar el premio")
		return
	var tray := AABB(Lift.TRAY_CENTER-Lift.TRAY_SIZE*.5,Lift.TRAY_SIZE)
	var clear := true
	for i in ceili(Lift.DURATION*Engine.physics_ticks_per_second):
		if not shelf.climber or top.get_busy_progress()>=.78:
			break
		await frames(1)
		var box := shelf.prize.transform*shelf.prize.get_aabb()
		clear = clear and not box.intersects(tray)
		for actor: BaseCharacter in [top,base]:
			var rig = actor._retarget_animator.overlay
			for side in ["Left","Right"]:
				var ph = rig.hands[side].physics
				gap = maxf(gap,ph.gap)
				depth = maxf(depth,ph.depth)
	print("Caballito ",top.character_id," separación y penetración máximas (mm) ",gap*1000.," / ",depth*1000.)
	check(shelf.climber==top and top.get_busy_progress()>=.78,"ambos siguen en la bajada")
	check(clear,"sacan el objeto sin atravesar la repisa")
	check(gap<.009 and depth<.005,"mantener las manos en el objeto y en el piso durante la bajada")


func extra_order() -> void:
	var here := Vector3(0,0,2.)
	var parts := m.spare_parts
	var initial := GameState.session_exp
	var reward := 0
	for id in ["bloques","pilas"]:
		await stage(here,here+Vector3.RIGHT*1.2)
		await tap(0)
		await frames(101)
		check(order.step==Request.Step.SEARCH and order.material==id and note.sketch==id,"dibujo de "+id)
		var found := false
		for item in get_tree().get_nodes_in_group("interactables"):
			if item is InteractiveContainer and item.reward_trap_id==id:
				c.global_position = item.to_global(Vector3.BACK*.86) if item.drawer or item.slider else item.global_position
				await frames(6)
				if order.nearby==item:
					found = true
					break
		check(found,"muestra accesible de "+id)
		await tap(1)
		await frames(90)
		check(order.sample==id,"muestra recogida")
		await stage(here,here+Vector3.RIGHT*1.2)
		await tap(1)
		for i in 3*Engine.physics_ticks_per_second:
			if order.step!=Request.Step.HANDOFF:
				break
			await frames(1)
		check(order.step==Request.Step.DONE,"entrega de "+id)
		if id=="bloques":
			reward = GameState.session_exp-initial
		await frames(210)
	check(reward>0 and GameState.session_exp==initial+reward and m.spare_parts==parts+3,"el segundo encargo suma una pieza sin repetir EXP")
	await tap(0)
	check(order.step==Request.Step.DONE and not m.is_hyperfocused,"límite de pedidos por defensa")


func watch() -> void:
	driver.w._spawn_interval = 999.
	EventBus.start_wave_requested.emit()
	var at := Vector3(0,0,2.)
	await stage(at,at+Vector3.RIGHT*1.1)
	m.add_pocket_item("alarma",2)
	m.selected_trap_id = "alarma"
	await tap(0,JOY_BUTTON_A)
	check(m._watch!=null and m._watch.guarding and m.tunnel_vision(),"Tino se pone de campana en montaje de nivel 2")
	if not m._watch: return
	var thief := preload("res://scenes/enemies/thief_novato.tscn").instantiate() as ThiefNovato
	add_child(thief)
	thief.set_physics_process(false)
	thief.state = ThiefNovato.State.PATROL
	thief.global_position = c.global_position+Vector3.RIGHT*.85
	var divider := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(.08,2.,1.)
	shape.shape = slab
	divider.add_child(shape)
	divider.position = c.global_position+Vector3(.43,1.,0.)
	add_child(divider)
	await frames(7)
	check(m._watch.guarding and m.tunnel_vision(),"el aviso no atraviesa una pared")
	divider.queue_free()
	await frames(7)
	check(m._watch.alerted_by=="constantino" and not m.tunnel_vision(),"el aviso de Tino quita la visión túnel")
	var remaining := m._busy_timer
	await frames(12)
	check(remaining-m._busy_timer>.25,"termina el gesto más rápido a partir del aviso")
	m.cancel_timed_action()
	check(not m._watch and m.get_pocket_count("alarma")==2,"interrumpir no gasta provisiones")
	c.global_position = at+Vector3.LEFT*5.5
	await tap(0,JOY_BUTTON_A)
	check(m._watch and not m._watch.guarding and m.tunnel_vision(),"no hay campana a distancia")
	EventBus.tiimo_barked.emit(at+Vector3.BACK*9.,3.)
	check(m.tunnel_vision(),"los ladridos lejanos no cortan la concentración")
	EventBus.tiimo_barked.emit(at+Vector3.BACK,3.)
	check(m._watch and m._watch.alerted_by=="tiimo" and not m.tunnel_vision(),"el ladrido próximo sirve de campana")
	await frames(112)
	check(not m._watch and not m.is_busy and m.get_pocket_count("alarma")==1,"se completó una sola trampa")
