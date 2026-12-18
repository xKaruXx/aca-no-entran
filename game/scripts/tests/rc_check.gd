extends Node
## Prueba de integración. Los botones y el movimiento pasan por InputRouter.
const Pilot := preload("res://scripts/tests/live_defender.gd")
const Station := preload("res://scripts/traps/rc_station.gd")
var errors := 0
var checks := 0
var main: Node
var w: Node
var m: BaseCharacter
var c: BaseCharacter
var pilot := Pilot.new()
var station: Station
var hud: Control
var directory := OS.get_environment("ANE_DEMO")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label," ",GameState.phase," ",m.global_position," ",c.global_position)


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func shot(id: String) -> void:
	if directory.is_empty() or DisplayServer.get_name()=="headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(id+".png"))


func tap(p: int, button: JoyButton) -> void:
	pilot._tap(p,button)
	await frames(3)
	pilot.release()
	await frames(2)


func level(act: int, solo: bool) -> void:
	InputRouter.set_coop_mode("1p" if solo else "2p_local")
	InputRouter.set_active_character("maximo")
	InputRouter.set_partner_mode(InputRouter.PARTNER_STAY)
	GameState.act = act
	EventBus.start_game_requested.emit()
	await frames(8)
	station = get_tree().get_first_node_in_group("rc_station")
	pilot.solo = solo


func _ready() -> void:
	await frames(1)
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter._pad_source = func() -> Array[int]: return [9,13]
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	w = main.get_node("WaveDirector")
	w.set_process(false)
	m = main.get_node("Characters/Maximo")
	c = main.get_node("Characters/Constantino")
	hud = main.get_node("PrototypeHUD/DesignLayer")
	pilot.setup(main,[m,c],false)
	GameState.unlocked_act = 6
	await level(4,false)
	check(station==null,"no aparece antes del sótano")
	await level(5,false)
	check(w.house.items.has(9),"conserva el auto de colección")
	await team()
	await level(6,true)
	await alone()
	await level(6,false)
	check(station and not station.armed and station.charge==Station.RUNTIME and station.car.shots==3,"reinicio completo")
	pilot.release()
	main.queue_free()
	await frames(5)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors>0))


func walk(player: int, at: Vector3) -> void:
	var elapsed := 0
	var twin := m if player==0 else c
	for i in 990:
		if twin.global_position.distance_to(at)<.29:
			break
		if i%4==0:
			pilot._walk(player,at,.2)
		await get_tree().physics_frame
		elapsed += 1
	pilot.release()
	await frames(14)
	print("Hall ",player," ",elapsed/60.," s ",twin.global_position)
	check(twin._find_nearest_interactable()==station,"llegada al control %d"%player)


func team() -> void:
	var car := station.car
	var rig := main.get_node("CameraRig")
	await walk(0,station.use_stance())
	check(station.get_use_seconds(c)==0.,"Tino no prepara el circuito")
	m.battery_level = 12.
	check(station.get_use_seconds(m)==0.,"no gasta la última carga")
	m.battery_level = 60.
	m._set_flashlight_enabled(false)
	await tap(0,JOY_BUTTON_A)
	await frames(44)
	await shot("montaje")
	m.cancel_timed_action()
	check(not station.armed and m.battery_level==60.,"interrumpir no descuenta")
	await tap(0,JOY_BUTTON_A)
	await frames(115)
	check(station.armed and m.battery_level==45.,"una sola carga al completar")
	check(station.get_use_seconds(m)==0.,"Máximo no maneja")
	await walk(1,station.use_stance())
	await tap(1,JOY_BUTTON_A)
	await frames(54)
	check(c.global_position.distance_to(m.global_position)>.53,"no superponer hermanos")
	await shot("emisora")
	m.global_position = Vector3(13.,0.,1.)
	await frames(5)
	check(station.driving() and c.is_busy and not c.is_flashlight_on,"mando del segundo puesto")
	if not station.driving():
		return
	check(rig._split and rig._focus_for(c)==car.global_position and rig._focus_for(m)==m.global_position,"cámara por puesto")
	check(hud._rc_bar.visible and "[B]" in hud._rc_bar.text and "[A]" in hud._rc_bar.text and "[Y]" in hud._rc_bar.text,"glifos del mando")
	var spot := c.global_position
	var park := car.global_position
	pilot._move(1,Vector3.FORWARD)
	await frames(36)
	pilot.release()
	await frames(15)
	print("Auto ",park," -> ", car.global_position,"  ",hud._rc_bar.text)
	check(car.global_position.z < park.z-1.3 and c.global_position.distance_to(spot)<.12,"movimiento del vehículo y conductor quieto")
	await shot("equipo")
	var before := car.global_position
	var remaining := station.charge
	GameState.set_notebook_open(true)
	pilot._move(1,Vector3.FORWARD)
	await frames(10)
	pilot.release()
	check(car.global_position==before and station.charge==remaining,"pausa del mando")
	GameState.set_notebook_open(false)
	await tap(1,JOY_BUTTON_BACK)
	check(GameState.is_notebook_open,"pausa desde el mando de Tino")
	await tap(1,JOY_BUTTON_B)
	check(station.driving() and not GameState.is_notebook_open,"cerrar el cuaderno con B mantiene el auto")
	await tap(0,JOY_BUTTON_B)
	check(station.driving(),"P1 no suelta el control de P2")
	await tap(1,JOY_BUTTON_B)
	await frames(29)
	check(not station.driving() and not c.is_busy and station.charge>0.,"estaciona y devuelve el puesto")
	await tap(1,JOY_BUTTON_A)
	await frames(54)
	check(station.driving() and car.global_position==before and station.charge<remaining,"retoma sin teletransportar el auto")
	GameState.set_phase(GameState.PHASE_SIEGE)
	await shots()
	c.set_being_grabbed(m)
	check(not station.driving() and c.is_in_escape_qte,"captura recupera el botón de escape")
	c.escape_from_grab(spot,1.)
	await frames(4)


func enemy(at: Vector3) -> ThiefNovato:
	var t: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	w._enemies_container.add_child(t)
	t.house = w.house
	t.loot = w.house.items[2]
	t.global_position = at
	t.setup_entry(w.house.gateways[2],[],t.loot.global_position,28.)
	t.state = ThiefNovato.State.PATROL
	t.current_moral = 100.
	t.set_physics_process(false)
	return t


func shots() -> void:
	var car := station.car
	var thief := enemy(Vector3(-4.3,0.,9.66))
	car.global_position = Vector3(-2.16,.015,9.66)
	car.global_rotation.y = PI*.5
	await frames(3)
	await tap(1,JOY_BUTTON_A)
	await frames(14)
	check(car.shots==2 and thief.current_moral==100.,"el muro del hall detiene el chorro")
	await tap(1,JOY_BUTTON_A)
	check(car.shots==2,"la recarga impide fuego continuo")
	car.global_rotation.y = 0.
	car.global_position = Vector3(-2.16,.015,10.42)
	thief.global_position = Vector3(-2.16,0.,7.77)
	await frames(138)
	check(thief.can_rc_foam(),"blanco en la casa")
	await tap(1,JOY_BUTTON_Y)
	check(thief.state==ThiefNovato.State.INVESTIGATE and car.horn_cd>0.,"sigue la bocina")
	var first := car.horn_cd
	await tap(1,JOY_BUTTON_Y)
	check(car.horn_cd<first,"respeta el intervalo")
	var xp: int = GameState.twin_exp.constantino
	await tap(1,JOY_BUTTON_A)
	await frames(4)
	await shot("chorro")
	await frames(7)
	print("Disparo ",car._origin," -> ",car._end," meta ",car._face_at(thief)," moral ",thief.current_moral)
	check(car.shots==1 and thief.current_moral==80. and GameState.twin_exp.constantino>xp,"impacto y recompensa")
	xp = GameState.twin_exp.constantino
	await frames(140)
	thief.state = ThiefNovato.State.PATROL
	await tap(1,JOY_BUTTON_A)
	await frames(14)
	check(car.shots==0 and thief.current_moral==60. and GameState.twin_exp.constantino==xp,"última carga sin repetir el premio")
	thief.queue_free()


func alone() -> void:
	check(not station.armed and not station.driving(),"el siguiente acto arranca apagado")
	m.global_position = station.use_stance()
	c.global_position = m.global_position+Vector3.FORWARD*.64
	await frames(5)
	await tap(0,JOY_BUTTON_A)
	await frames(110)
	check(InputRouter.active_character_id=="constantino","relevo de 1P durante preparación")
	await tap(0,JOY_BUTTON_A)
	await frames(58)
	check(station.driving() and not hud.get_node("SkillsPanel").visible,"mando de Tino en solitario")
	InputRouter.set_active_character("maximo")
	await frames(4)
	check(not station.driving(),"cambio de gemelo")
	InputRouter.set_active_character("constantino")
	InputRouter._pad_source = func() -> Array[int]: return []
	Input.action_press("interact")
	await frames(3)
	Input.action_release("interact")
	await frames(49)
	check(station.driving() and "[E]" in hud._rc_bar.text and "[Shift]" in hud._rc_bar.text,"teclado de 1P")
	await shot("teclado")
	station.car.global_position = Vector3(-2.15,.015,9.67)
	Input.action_press("move_left")
	Input.action_press("move_up")
	await frames(60)
	Input.action_release("move_left")
	Input.action_release("move_up")
	check(station.car.global_position.x> -2.85 and station.car.global_position.x< -2.35,"choque con pared")
	Input.action_press("sneak")
	await frames(4)
	Input.action_release("sneak")
	await frames(25)
	check(not station.driving() and not c.is_busy,"volver con tecla")
	station.charge = .8
	Input.action_press("interact")
	await frames(3)
	Input.action_release("interact")
	await frames(57)
	check(station.driving(),"última carga")
	await frames(70)
	check(not station.driving() and not c.is_busy and station.charge==0. and not station.can_interact(c),"agotamiento devuelve el mando")
	InputRouter._pad_source = func() -> Array[int]: return [9,13]
