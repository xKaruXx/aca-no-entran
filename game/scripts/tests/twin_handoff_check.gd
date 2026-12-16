extends Node
## Entregas del acto 4 con uno y dos mandos. Se ubica a los hermanos en
## cada escenario y se hacen el pedido, la búsqueda y el pase con la cruceta.
const Request := preload("res://scripts/core/twin_request.gd")
const Handoff := preload("res://scripts/world/twin_handoff.gd")
const HERE := Vector3(0,0,2.)
var driver := preload("res://scripts/tests/live_defender.gd").new()
var pads: Array[int] = [9]
var order: Request
var m: BaseCharacter
var c: BaseCharacter
var checks := 0
var errors := 0
var grips := {}
var max_gap := 0.
var max_depth := 0.


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",InputRouter.coop_mode," ",label)


func frames(n := 3) -> void:
	for i in n:
		await get_tree().physics_frame


func tap(player: int, button := JOY_BUTTON_DPAD_LEFT) -> void:
	driver._tap(player,button)
	await frames()
	driver.release()
	await frames()


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = "user://pase_%d.cfg"%Time.get_ticks_usec()
	InputRouter._pad_source = func(): return pads
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	order = get_tree().get_first_node_in_group("twin_request")
	m = main.get_node("Characters/Maximo")
	c = main.get_node("Characters/Constantino")
	for actor: BaseCharacter in [m,c]:
		actor._skeleton.skeleton_updated.connect(record.bind(actor))
	driver.setup(main,[m,c],true)
	for slot in [1,2]:
		check(GameState.select_slot(slot,true),"partida aislada")
		driver.solo = slot==1
		if not driver.solo:
			pads.append(13)
		InputRouter.set_coop_mode(InputRouter.MODE_1P if driver.solo else InputRouter.MODE_2P_LOCAL)
		InputRouter.set_active_character("maximo")
		GameState.unlocked_act = 4
		GameState.act = 4
		EventBus.start_game_requested.emit()
		await frames(12)
		if driver.solo:
			InputRouter.set_partner_mode(InputRouter.PARTNER_STAY)
		await play()
		EventBus.return_to_menu_requested.emit()
		await frames(8)
		check(not m.is_busy and not c.is_busy and order.step==Request.Step.IDLE,"el menú libera a ambos")
	print("Pase, separación y penetración máximas (mm) ",max_gap*1000.," / ",max_depth*1000.)
	check(max_gap<.004 and max_depth<.004,"los dedos ajustan la lata sin despegarse ni atravesarla")
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func together(offset: Vector3) -> void:
	m.global_position = HERE-offset*.5
	c.global_position = HERE+offset*.5
	m.velocity = Vector3.ZERO
	c.velocity = Vector3.ZERO
	await frames(6)


func draw(id: String) -> void:
	await together(Vector3.RIGHT*1.2)
	if driver.solo and not m.is_controlled:
		await tap(1,JOY_BUTTON_LEFT_SHOULDER)
	await tap(0)
	var shown := 0
	var held := 0
	for i in 2*Engine.physics_ticks_per_second:
		if order.step!=Request.Step.DRAWING:
			break
		if m._channel_timer<.36 and m._channel_timer>.04:
			shown += 1
			var left = m._retarget_animator.overlay.hands.Left.physics
			if left.touching>0 and left.gap<.004 and left.depth<.004:
				held += 1
		await frames(1)
	print("Cuaderno en la palma ",held,"/",shown)
	check(shown>0 and held>=.9*shown,"Máximo sostiene el cuaderno mientras lo inclina")
	check(order.step==Request.Step.SEARCH and order.material==id and c.is_controlled,"dibujo de "+id)


func collect(id: String) -> void:
	for item in get_tree().get_nodes_in_group("interactables"):
		if item is InteractiveContainer and item.reward_trap_id==id:
			c.global_position = item.to_global(Vector3.BACK*.86) if item.drawer or item.slider else item.global_position
			c.velocity = Vector3.ZERO
			await frames(6)
			if order.nearby==item:
				await tap(1)
				var seen := false
				for i in 2*Engine.physics_ticks_per_second:
					if not c.is_busy:
						break
					if c.get_busy_progress()>=.54 and not seen:
						seen = true
						check(item._case!=null and item._case.is_visible_in_tree() and item.stash!=null and not item.stash.visible,"sólo aparece la lata al buscar "+id)
					await frames(1)
				check(seen and item._case!=null and not item._case.visible and item.stash!=null and not item.stash.visible,"la lata y las provisiones quedan ocultas al terminar")
				break
	check(order.step==Request.Step.RETURN and order.sample==id,"muestra de "+id)


func balance() -> Array:
	return [m.spare_parts,order.delivered,GameState.session_exp,GameState.used_drawing_bonuses]


func begin(offset: Vector3) -> bool:
	await together(offset)
	var initial := balance()
	await tap(1)
	var started := order.step==Request.Step.HANDOFF and m.is_busy and c.is_busy and m._busy_item is Handoff and m._busy_item==c._busy_item
	check(started,"empiezan juntos a %.2f m"%offset.length())
	check(not order.sample.is_empty() and balance()==initial,"sin premio al iniciar")
	check(not m.is_flashlight_on and not c.is_flashlight_on,"dos manos disponibles sin linternas")
	return started


func interrupt(actor: BaseCharacter, offset: Vector3) -> void:
	var initial := balance()
	if not await begin(offset):
		return
	var pass_item := c._busy_item as Handoff
	var time := order.seconds
	await frames(roundi(Handoff.DURATION*.44*Engine.physics_ticks_per_second))
	if actor==m:
		await tap(1,JOY_BUTTON_BACK)
		var progress := c.get_busy_progress()
		var at := pass_item.parcel.global_transform
		await frames(20)
		check(GameState.is_notebook_open and c.get_busy_progress()==progress and m.get_busy_progress()==progress,"el cuaderno congela el pase")
		check(pass_item.parcel.is_visible_in_tree() and pass_item.parcel.global_transform==at,"la lata permanece en su sitio durante la pausa")
		await tap(1,JOY_BUTTON_B)
		check(not GameState.is_notebook_open and c.get_busy_progress()>progress,"ambos reanudan el gesto")
	check(order.seconds==time and c.get_busy_progress()>0.,"la animación no gasta el tiempo de búsqueda")
	actor.cancel_timed_action()
	await frames(6)
	check(not pass_item.parcel.is_visible_in_tree(),"no queda la lata flotando al cancelar")
	check(not m.is_busy and not c.is_busy and not m._busy_item and not c._busy_item,"interrumpir a "+actor.character_id+" libera a los dos")
	check(order.step==Request.Step.RETURN and order.sample==order.material and balance()==initial,"se conserva la muestra para reintentar")
	check(order.seconds<time,"se reanuda el plazo de entrega")


# Medir con los huesos ya corregidos. En el instante del pase, las dos
# derechas se afirman en extremos opuestos de una misma lata.
func record(actor: BaseCharacter) -> void:
	if order.step!=Request.Step.HANDOFF or not order.handoff.parcel.is_visible_in_tree():
		return
	var progress := actor.get_busy_progress()
	if progress<.49 or progress>.57:
		return
	var rig := actor._retarget_animator.overlay as HumanoidOverlayModifier
	if not rig.contacts.has("Right") or not rig.contacts.Right.has("solid"):
		return
	var contact := rig.hands.Right.physics
	max_gap = maxf(max_gap,contact.gap)
	max_depth = maxf(max_depth,contact.depth)
	if contact.touching>0:
		var frame := Engine.get_physics_frames()
		grips[frame] = int(grips.get(frame,0)) | (1 if actor==c else 2)


func finish(offset: Vector3) -> void:
	var sample := order.sample
	var initial := balance()
	if not await begin(offset):
		return
	var pass_item := c._busy_item as Handoff
	var time := order.seconds
	var intact := true
	grips.clear()
	for i in 3*Engine.physics_ticks_per_second:
		if order.step!=Request.Step.HANDOFF:
			break
		intact = intact and order.sample==sample and order.seconds==time and balance()==initial
		await frames(1)
	check(intact,"muestra, tiempo, piezas y EXP intactos hasta terminar")
	check(grips.values().count(3)>=2,"Máximo toca la muestra antes de que Tino la suelte")
	check(not m.is_busy and not c.is_busy and order.sample.is_empty() and not pass_item.parcel.is_visible_in_tree(),"la muestra se entrega una sola vez")


func low_obstacle() -> void:
	await together(Vector3.RIGHT*1.5)
	check(order.together,"sin muebles se ofrece el pase")
	var counter := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var top := BoxShape3D.new()
	top.size = Vector3(.32,.12,1.1)
	shape.shape = top
	counter.add_child(shape)
	counter.position = HERE+Vector3.UP*.68
	add_child(counter)
	await frames(4)
	await tap(1)
	check(not order.together and order.step==Request.Step.RETURN and not m.is_busy and not c.is_busy,"no atravesar una mesa para pasar la muestra")
	counter.queue_free()
	await frames(4)
	check(order.together and order.sample=="bloques","la muestra sigue disponible tras despejar el camino")


func play() -> void:
	var xp := GameState.session_exp
	await draw("bloques")
	await collect("bloques")
	await together(Vector3.RIGHT*(Request.REACH+.2))
	await tap(1)
	check(order.step==Request.Step.RETURN and not c.is_busy,"no se entrega a distancia")
	await low_obstacle()
	await interrupt(m,Vector3.RIGHT*2.1)
	await interrupt(c,Vector3.LEFT*.65)
	await finish(Vector3.LEFT*2.1)
	var paid := balance()
	check(order.step==Request.Step.DONE and m.spare_parts==2 and order.delivered==1 and GameState.session_exp>xp,"dos piezas y EXP al completar")
	await tap(1)
	check(balance()==paid,"la cruceta no duplica el premio")
	await frames(ceili(order.message_time*Engine.physics_ticks_per_second)+2)
	await draw("pilas")
	await collect("bloques")
	await finish(Vector3.RIGHT*.65)
	check(order.step==Request.Step.SEARCH and order.message=="TWINS_MISS" and balance()==paid,"un error permite buscar otra muestra")
	await frames(6)
	check(m._face.talking(),"Maxi reacciona al error")
	await frames(78)
	check(c._face.talking() and not m._face.talking(),"Tino le contesta sin pisar su frase")
	await collect("pilas")
	await finish(Vector3(1.,0,.6))
	check(order.step==Request.Step.DONE and order.delivered==2 and m.spare_parts==3 and GameState.session_exp==paid[2],"segundo pase sin duplicar la EXP")
