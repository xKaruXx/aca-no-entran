extends Node
## godot --headless --path game --fixed-fps 60 res://scenes/tests/dog_courier_check.tscn
const PADS: Array[int] = [9,13]
const AT := Vector3(2,0,20)
var driver := preload("res://scripts/tests/live_defender.gd").new()
var remote: InteractiveBattery
var dog: TiimoDog
var maxi: BaseCharacter
var tino: BaseCharacter
var checks := 0
var errors := 0
var spent := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",message," / ",dog.play.courier.step," / ",dog.play.cell_hint()," / ",dog.global_position)


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func tap(player: int, button := JOY_BUTTON_A) -> void:
	driver._tap(player,button)
	await frames(2)
	driver.release()
	await frames(2)


func wall_at(pos: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var blocker := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.,1.9,.06)
	blocker.shape = shape
	wall.add_child(blocker)
	add_child(wall)
	wall.global_position = pos+Vector3.UP*.95
	return wall


func at_remote() -> void:
	dog.global_position = remote.global_position+Vector3.BACK*1.14
	dog.velocity = Vector3.ZERO
	dog.visual_root.rotation.y = 0.


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter._pad_source = func(): return PADS
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var director := main.get_node("WaveDirector")
	director.set_process(false)
	GameState.act = 6
	GameState.unlocked_act = 6
	EventBus.start_game_requested.emit()
	await frames(12)
	GameState.tiimo_bond_level = 2
	dog = main.get_node("Tiimo")
	maxi = main.get_node("Characters/Maximo")
	tino = main.get_node("Characters/Constantino")
	driver.setup(main,[maxi,tino],false)
	remote = main.find_child("BatteryInteractable",true,false)
	EventBus.interactable_used.connect(func(kind: String,_name: String,_at: Vector3):
		if kind=="battery": spent+=1)
	maxi.global_position = AT
	tino.global_position = AT+Vector3.RIGHT*3.
	await tap(1,JOY_BUTTON_DPAD_DOWN)
	at_remote()
	check(dog.play.active() and not dog.play.cell_source() and dog.play.cell_hint()=="","sin sugerencia con linternas cargadas")
	tino.battery_level = 12.
	tino._set_flashlight_enabled(false)
	var wall := wall_at(remote.global_position+Vector3.BACK*.55)
	await frames(2)
	check(dog.play.cell_source()==remote and dog.play.cell_hint()=="","el control se puede marcar pero no usar a través de un muro")
	await tap(1)
	check(not remote.is_reserved_for(dog),"sin sacar pilas por la pared")
	wall.queue_free()
	await frames(2)
	check(dog.play.cell_hint()=="DOG_CELL_TAKE","A junto al control")
	await tap(1)
	check(dog.play.courier.collecting() and remote._uses_remaining==1 and remote.is_reserved_for(dog),"aparta una sola recarga")
	for i in 72:
		if dog.play.courier.progress() > .24:
			break
		await frames(1)
	var progress := dog.play.courier.progress()
	GameState.set_notebook_open(true)
	await frames(15)
	check(progress>0. and progress<1. and dog.play.courier.progress()==progress,"pausa durante la recogida")
	GameState.set_notebook_open(false)
	await tap(1,JOY_BUTTON_DPAD_DOWN)
	check(not dog.play.active() and not dog.play.courier.pouch and remote._uses_remaining==2 and not spent,"soltar a Tiimo devuelve el estuche")
	await tap(0,JOY_BUTTON_DPAD_DOWN)
	at_remote()
	dog.global_position += Vector3.LEFT*.77
	await tap(0)
	await check_pickup()
	check(dog.play.cell_hint()=="DOG_CELL_BRING" and remote.is_reserved_for(dog) and remote.has_charge(),"P1 puede retomar el pedido y queda una pila para los hermanos")
	check(dog.play.courier.pouch!=null and dog.play.courier.pouch.handle().distance_to(dog.global_position)<.95,"estuche sujeto al hocico")
	var stairs = director.house.stairways[0]
	dog.global_position = stairs.global_position+Vector3.FORWARD*.33
	check(dog.play.cell_hint()=="","el botón A queda para la escalera")
	await tap(0)
	await frames(75)
	check(director.house.floor_number(dog.global_position)==1 and dog.play.courier.pouch!=null and remote.is_reserved_for(dog),"viaje a planta alta con la reserva")
	dog.global_position = Vector3(72.,0.,1.6)
	tino.global_position = Vector3(72.,0.,.5)
	dog.visual_root.rotation.y = 0.
	wall = wall_at(dog.global_position+Vector3.FORWARD*.55)
	await frames(2)
	check(dog.play.cell_hint()=="DOG_CELL_BRING","no ofrecer la entrega al otro lado de la pared")
	wall.queue_free()
	await frames(2)
	tino.begin_timed_action(1.,"Idle","PROMPT_BUSY_ACTION",Callable())
	check(dog.play.cell_hint()=="DOG_CELL_BRING","espera a que el hermano termine lo que está haciendo")
	tino.cancel_timed_action()
	check(dog.play.cell_hint()=="DOG_CELL_GIVE","entrega al otro jugador")
	await tap(0)
	await frames(25)
	check(tino.is_receiving_cell(dog.play.courier.pouch) and not spent and tino.battery_level==12.,"toma el asa antes de acreditar luz")
	tino.global_position += Vector3.RIGHT*2.
	await frames(3)
	check(not tino.is_busy and remote.is_reserved_for(dog) and not spent,"separarse interrumpe sin perder ni gastar la pila")
	tino.global_position = dog.global_position+Vector3.FORWARD*.74
	await tap(0)
	await frames(75)
	check(spent==1 and remote._uses_remaining==1 and not remote.is_reserved_for(dog) and not dog.play.courier.pouch,"una entrega, una sola recarga")
	check(tino.battery_level==12.+remote._restore_amount and not tino.is_flashlight_on,"mantiene apagada la linterna que apagó el jugador")
	await second_trip()
	EventBus.restart_act_requested.emit()
	await frames(6)
	check(not dog.play.active() and not dog.play.courier.pouch and remote._uses_remaining==remote._max_uses,"reinicia sin pedidos ni reservas")
	await other_actions(main)
	EventBus.return_to_menu_requested.emit()
	await frames(12)
	main.queue_free()
	await frames(12)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors!=0))


func check_pickup() -> void:
	var delivery := dog.play.courier
	var samples := 0
	var anchor := Vector3.ZERO
	var slide := 0.
	var gap := 0.
	var height := 0.
	var heel: int = dog._bone_indices["1_Left_Limb_3"]
	for i in 130:
		await frames(1)
		if delivery.pouch and delivery.progress() >= .45 and delivery.progress() <= .56:
			var foot := dog._skeleton.to_global(dog._skeleton.get_bone_global_pose(heel).origin)
			var mouth := delivery.pouch._muzzle(dog).origin
			if samples == 0:
				anchor = foot
			slide = maxf(slide, foot.distance_to(anchor))
			gap = maxf(gap, delivery.pouch.handle().distance_to(mouth))
			height = maxf(height, mouth.y - remote.global_position.y)
			samples += 1
		elif delivery.pouch and not delivery.working():
			break
	check(samples >= 4 and height > .44, "se alza hasta la mesa desde el costado")
	check(slide < .006 and gap < .008, "apoyo de patas y contacto del hocico con el asa")


func second_trip() -> void:
	maxi.battery_level = 10.
	maxi._set_flashlight_enabled(true)
	at_remote()
	await tap(0)
	await frames(76)
	check(remote._uses_remaining==0 and not remote.can_interact(tino) and not remote._glow.visible,"la última pila en viaje no se puede tomar de nuevo")
	dog.global_position = maxi.global_position+Vector3.BACK*.77
	dog.visual_root.rotation.y = 0.
	check(dog.play.cell_hint()=="DOG_CELL_GIVE","se puede ayudar al gemelo que prestó el mando")
	await tap(0)
	await frames(18)
	check(maxi.is_receiving_cell(dog.play.courier.pouch) and not maxi.is_flashlight_on,"apaga la linterna al usar las manos")
	await tap(0,JOY_BUTTON_DPAD_DOWN)
	check(not maxi.is_busy and maxi.is_flashlight_on and remote._uses_remaining==1 and spent==1,"volver al gemelo durante la entrega devuelve la carga y restaura la luz")
	InputRouter.set_coop_mode(InputRouter.MODE_1P)
	InputRouter.set_active_character("maximo")
	InputRouter.set_partner_mode(InputRouter.PARTNER_STAY)
	await tap(0,JOY_BUTTON_DPAD_DOWN)
	at_remote()
	await tap(0)
	await frames(76)
	dog.global_position = maxi.global_position+Vector3.BACK*.77
	dog.visual_root.rotation.y = 0.
	await tap(0)
	await frames(88)
	check(spent==2 and maxi.battery_level>60. and maxi.is_flashlight_on and not maxi.is_busy,"entrega completa al propio hermano en solitario")
	check(not remote.has_charge() and not remote.is_reserved_for(dog) and not dog.play.cell_source(),"stock agotado sin reservas huérfanas")


func other_actions(main: Node) -> void:
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	GameState.tiimo_bond_level = 2
	await tap(0,JOY_BUTTON_DPAD_DOWN)
	tino._branch_a = 3
	tino.global_position = AT+Vector3.RIGHT*3.
	maxi.global_position = AT
	dog.global_position = tino.global_position+Vector3.LEFT*.64
	await tap(0)
	maxi.battery_level = 12.
	maxi._set_flashlight_enabled(false)
	at_remote()
	check(dog.play._carrying and not dog.play.cell_source(),"no lleva dos objetos en la boca")
	await tap(0)
	check(not dog.play._carrying and dog.play.cell_hint()=="","suelta el walkie y conserva su prioridad junto a la mesa")
	await tap(0)
	check(dog.play._carrying and not remote.is_reserved_for(dog),"recupera el walkie sin gastar pilas")
	dog.global_position = AT
	await tap(0)
	at_remote()
	tino.battery_level = 30.
	remote.update_use(tino,.4)
	check(not dog.play.cell_source(),"no aparta la pieza que otro está levantando")
	remote.cancel_use(tino)
	await tap(0)
	await frames(75)
	check(remote.is_reserved_for(dog) and remote.interact(tino) and remote._uses_remaining==0,"P2 usa la otra recarga durante el viaje")
	for side: Vector3 in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK,Vector3.ZERO]:
		dog.global_position = maxi.global_position+side*1.35
		dog.visual_root.rotation.y = atan2(side.x,side.z)+PI
		await tap(0)
		await frames(50)
		var distance := dog.global_position.distance_to(maxi.global_position)
		check(maxi.is_receiving_cell(dog.play.courier.pouch) and absf(distance-.60)<.05,"alcanza la mano desde %s a %.3f m"%[side,distance])
		maxi.cancel_timed_action()
		await frames(2)
	check(spent==3 and remote.is_reserved_for(dog),"los reintentos no duplican la entrega")
	GameState.set_phase(GameState.PHASE_SIEGE)
	var thief: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	main.get_node("EnemiesContainer").add_child(thief)
	thief.set_physics_process(false)
	thief.state = ThiefNovato.State.PATROL
	dog.visual_root.rotation.y = 0.
	thief.global_position = dog.global_position+Vector3.FORWARD*.57
	await tap(0,JOY_BUTTON_RIGHT_SHOULDER)
	await frames(6)
	check(dog._grip_left>0. and not dog.play.courier.pouch and remote._uses_remaining==1 and spent==3,"morder devuelve sólo la pila del estuche")
