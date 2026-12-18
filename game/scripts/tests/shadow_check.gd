extends "res://scripts/tests/pause_check.gd"
## godot --headless --path game --fixed-fps 60 res://scenes/tests/shadow_check.tscn
const Shadow := preload("res://scripts/traps/father_shadow.gd")
var maxi: BaseCharacter
var tino: BaseCharacter
var shadow: Shadow
var armed := 0
var activations := 0


func _ready() -> void:
	await frames(1)
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter._pad_source = func(): return pads
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	waves = main.get_node("WaveDirector")
	waves.set_process(false)
	main.get_node("Tiimo").set_physics_process(false)
	maxi = main.get_node("Characters/Maximo")
	tino = main.get_node("Characters/Constantino")
	GameState.unlocked_act = 6
	EventBus.trap_placed.connect(func(id,_at,_who):
		if id=="sombra": armed += 1)
	EventBus.trap_triggered.connect(func(id,_damage,_key,_at):
		if id=="sombra": activations += 1)
	await _start(5)
	check(not shadow and not get_tree().has_group("shadow_controls"),"sin mecanismo en actos anteriores")
	await _start(6)
	if shadow:
		await _coop()
		await _scare()
		await _solo()
	EventBus.return_to_menu_requested.emit()
	await frames()
	main.queue_free()
	await frames(15)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors != 0))


func _start(act: int) -> void:
	if GameState.phase != GameState.PHASE_MENU:
		EventBus.return_to_menu_requested.emit()
		await frames()
	GameState.act = act
	EventBus.start_game_requested.emit()
	await frames(12)
	shadow = get_tree().get_first_node_in_group("father_shadow")
	if act==6:
		check(shadow and shadow.next_post()==shadow.rack,"inicia con el perchero")
		check(get_tree().get_node_count_in_group("shadow_controls")==2,"un puesto por hermano")


func _coop() -> void:
	tino.global_position = shadow.rack.use_stance()
	await frames()
	check(shadow.rack.get_use_seconds(tino)==0. and not shadow.rack.interact(tino),"Tino no gasta la batería de Máximo")
	tino.global_position = shadow.mic.use_stance()+Vector3.LEFT*.13
	maxi.global_position = shadow.rack.use_stance()+Vector3.RIGHT*.23
	maxi.battery_level = 19.
	await frames()
	check(maxi._find_nearest_interactable()==shadow.rack,"el foco se distingue de la mochila")
	check(not shadow.mic.can_interact(tino),"la ventana sigue disponible hasta preparar el perchero")
	check(shadow.rack.get_use_seconds(maxi)==0. and shadow.rack.get_prompt_text(maxi)==tr("SHADOW_LOW_CELL"),"explica el coste mínimo")
	maxi.battery_level = 100.
	await tap(9,JOY_BUTTON_A)
	await frames(54)
	check(maxi.is_busy and not maxi.is_flashlight_on and maxi.global_position.distance_to(shadow.rack.use_stance())<.08,"Máximo se acerca y suelta la linterna")
	var lever := shadow.rack.grip_position()
	maxi.cancel_timed_action()
	check(lever.distance_to(shadow.rack.grip_position())>.008,"la palanca vuelve al cancelar")
	check(maxi.battery_level>99. and shadow.next_post()==shadow.rack,"no se cobra por interrumpir")
	await frames(16)
	await tap(9,JOY_BUTTON_A)
	await frames(120)
	check(shadow.next_post()==shadow.mic and maxi.battery_level<=80. and maxi.battery_level>78.,"una sola carga para el montaje")
	check(not shadow.rack.can_interact(maxi) and shadow.mic.get_use_seconds(maxi)==0.,"roles sin repetición")
	check(tino._find_nearest_interactable()==shadow.mic,"el walkie se distingue de la ventana")
	await tap(13,JOY_BUTTON_A)
	await frames(35)
	check(tino.is_busy and not tino.is_flashlight_on,"Tino acerca las manos al micrófono")
	tino.cancel_timed_action()
	await frames(20)
	check(not armed and shadow.next_post()==shadow.mic,"cancelar la grabación conserva el primer paso")
	await tap(13,JOY_BUTTON_A)
	await frames(103)
	check(armed==1 and shadow.stage==Shadow.Stage.READY and not shadow.next_post(),"grabación única")
	tino.global_position = Vector3(5.,0.,4.)
	maxi.global_position = Vector3(-6.,0.,4.)
	check(not shadow.art.visible,"la tela deja libre la ventana hasta el susto")


func _enemy(at: Vector3) -> ThiefNovato:
	var thief: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	waves._enemies_container.add_child(thief)
	thief.house = waves.house
	thief.loot = waves.house.items[1]
	thief.global_position = at
	thief.setup_entry(waves.house.gateways[1],[],thief.loot.global_position,28.)
	thief.current_moral = 100.
	thief.state = ThiefNovato.State.PATROL
	thief.set_physics_process(false)
	return thief


func _scare() -> void:
	var first := _enemy(Vector3(2.33,0.,-4.62))
	await frames()
	check(not activations,"no se dispara durante la preparación")
	GameState.set_phase(GameState.PHASE_SIEGE)
	first._crossing = true
	var other := _enemy(Vector3(72.,0.,-4.1))
	var outside := _enemy(Vector3(2.5,0.,-7.))
	var back := _enemy(Vector3(3.1,0.,2.))
	await frames()
	check(not activations,"sin disparo al cruzar ni desde otro piso o la calle")
	var before := GameState.twin_exp.duplicate()
	var initial := GameState.session_exp
	if AudioServer.get_driver_name()=="Dummy":
		OS.set_environment("ANE_TEST_AUDIO","1")
	first._crossing = false
	await frames(35)
	check(activations==1 and shadow.art.visible and first.current_moral==74.,"primer ladrón y proyección")
	check(other.current_moral==100. and outside.current_moral==100. and back.current_moral==100.,"sólo el frente de planta baja")
	var clock := shadow.elapsed
	GameState.set_notebook_open(true)
	await frames(15)
	check(shadow.elapsed==clock and shadow._playback.stream_paused,"el cuaderno congela la proyección y el sonido")
	GameState.set_notebook_open(false)
	var second := _enemy(Vector3(-4.7,0.,-4.26))
	await frames(20)
	check(shadow.hint() == tr("SHADOW_SCORE") % 2,"el aviso confirma el total para quienes estén en otro piso")
	check(second.current_moral==74. and first.current_moral==74.,"ladrón de la puerta y de la ventana una vez cada uno")
	check(not shadow._playback.stream_paused,"se reanuda el sonido del walkie")
	var dx: int = GameState.twin_exp.maximo - before.maximo
	var dy: int = GameState.twin_exp.constantino - before.constantino
	check(activations==1 and dx>0 and absi(dx-dy)<=1 and dx+dy==GameState.session_exp-initial,"un premio repartido entre los dos")
	await frames(128)
	var late := _enemy(Vector3(2.2,0.,-4.32))
	await frames(70)
	check(not shadow._playback.playing,"la voz se detiene al recogerse la tela")
	check(late.current_moral==100. and shadow.stage==Shadow.Stage.SPENT and not shadow.art.visible,"cierre sin reactivar")
	OS.unset_environment("ANE_TEST_AUDIO")
	for enemy in [first,second,other,outside,back,late]:
		enemy.queue_free()
	await frames()


func _solo() -> void:
	pads.resize(1)
	InputRouter.set_coop_mode(InputRouter.MODE_1P)
	await _start(6)
	InputRouter.set_active_character("maximo")
	maxi.global_position = shadow.rack.use_stance()
	await frames(6)
	await tap(-1,KEY_E)
	await frames(126)
	check(InputRouter.active_character_id=="constantino" and shadow.next_post()==shadow.mic,"relevo automático en preparación")
	tino.global_position = shadow.mic.use_stance()
	await frames(8)
	await tap(-1,KEY_E)
	await frames(100)
	check(armed==2 and shadow.stage==Shadow.Stage.READY,"armado completo también en solitario con teclado")
