extends Node
## Ensayo aislado del cuaderno. No escribe la partida ni comparte los puntos de las pruebas de campaña.
const State := ThiefNovato.State
var errors := 0
var checks := 0
var alerts: Array[String] = []
var noises := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",message)
		errors += 1


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode("2p_local")
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var director := main.get_node("WaveDirector")
	director.set_process(false)
	EventBus.start_game_requested.emit()
	for i in 6:
		await get_tree().physics_frame
	var dog: TiimoDog = main.get_node("Tiimo")
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	var rookie: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	main.get_node("EnemiesContainer").add_child(rookie)
	for actor in [dog,m,c,rookie]:
		actor.set_physics_process(false)
	GameState.set_phase(GameState.PHASE_SIEGE)
	EventBus.approach_heard.connect(func(place): alerts.append(place))
	EventBus.decoy_noise_emitted.connect(func(_at,_range,_owner): noises+=1)
	_guard(dog,rookie,m,c)
	await _scout(dog,rookie,m,director.get("house").gateways[0])
	dog._cues.stop()
	main.queue_free()
	for i in 12:
		await get_tree().physics_frame
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors!=0))


func _guard(dog: TiimoDog, thief: ThiefNovato, m: BaseCharacter, c: BaseCharacter) -> void:
	var book := ProgressionManager
	book.restore_notebook({},book.exp_point_thresholds.back(),6)
	var base := dog._command_bark_radius
	dog.global_position = Vector3(-4.8,0,-2.1)
	thief.global_position = dog.global_position+Vector3.RIGHT*base*1.1
	thief.state = State.PATROL
	dog._emit_bark(base)
	check(thief.state==State.PATROL,"fuera del alcance normal")
	check(book.unlock_branch_tier("tiimo","a",1),"aprender Ladrido aturdidor")
	check(is_equal_approx(dog._alert_radius,dog._base_alert_radius),"A1 no aumenta el ladrido automático")
	dog._emit_bark(dog._command_bark_radius)
	check(thief.state==State.INVESTIGATE,"A1 llega un 10% más lejos")
	var hold := thief._investigate_wait
	check(book.unlock_branch_tier("tiimo","a",2),"aprender Presa firme")
	dog._emit_bark(dog._command_bark_radius)
	check(is_equal_approx(thief._investigate_wait,hold*1.3),"A2 alarga la distracción")
	check(not thief.consume_ambush("maximo"),"ladrar no fabrica una emboscada de hermanos")
	check(book.upgrade_attribute("tiimo","mordida"),"subir Mordida")
	dog._emit_bark(dog._command_bark_radius)
	check(is_equal_approx(thief._investigate_wait,hold*1.4),"Mordida añade un 10% del tiempo base")
	EventBus.decoy_noise_emitted.emit(dog.global_position,dog._command_bark_radius,"constantino")
	check(is_equal_approx(thief._investigate_wait,hold),"el señuelo de Constantino no hereda la mejora")
	check(book.upgrade_attribute("tiimo","olfato"),"subir Olfato")
	check(is_equal_approx(dog._alert_radius,dog._base_alert_radius*1.12) and is_equal_approx(dog._command_bark_radius,base*1.2*1.12),"Olfato mejora los dos radios")
	check(book.upgrade_attribute("tiimo","vinculo"),"subir Vínculo")
	var biscuit := int(ConfigLoader.get_tiimo_config().biscuit_bond_gain)
	EventBus.tiimo_lured.emit(dog.global_position,biscuit,"biscuit")
	check(GameState.tiimo_bond_points==roundi(biscuit*1.15),"Vínculo aplica un 15% por galletita")
	GameState.tiimo_bond_level = 2
	m.global_position = dog.global_position+Vector3.RIGHT*3.7
	c.global_position = dog.global_position+Vector3.RIGHT*6.
	m.fear_level = 40.
	c.fear_level = 40.
	dog._watch(.25)
	check(m.fear_level==40.,"el vínculo 2 por sí solo no da aura")
	check(book.unlock_branch_tier("tiimo","a",3),"aprender Furia de guardián")
	dog._watch(.25)
	check(m.fear_level<40. and c.fear_level==40.,"A3 calma sólo a quien está cerca")
	EventBus.tiimo_bribed_by_fiambre.emit(Vector3.ZERO,6.)
	check(dog._fiambre_distract_timer==0.,"A3 ignora el fiambre con vínculo 2")
	check(book.is_branch_tier3_locked("tiimo","b"),"no puede combinar las dos maestrías")
	var snapshot := book.notebook_data()
	book.restore_notebook(snapshot,book.exp_point_thresholds.back(),6)
	check(is_equal_approx(dog._command_bark_radius,base*1.2*1.12),"la recarga conserva el efecto sin multiplicarlo")


func _scout(dog: TiimoDog, thief: ThiefNovato, m: BaseCharacter, entry: InteractiveEntry) -> void:
	var book := ProgressionManager
	book.restore_notebook({},book.exp_point_thresholds.back(),6)
	dog._on_restart_act_requested()
	check(is_equal_approx(dog._command_bark_radius,dog._base_command_bark_radius),"se limpia la rama anterior")
	thief.global_position = entry.global_position+Vector3.FORWARD*4.
	thief.setup_entry(entry,[],Vector3.ZERO,15.)
	dog.global_position = entry.global_position+Vector3.BACK*4.
	dog._watch(.2)
	check(alerts.is_empty(),"a ocho metros no detecta el acceso sin Oído canino")
	check(book.unlock_branch_tier("tiimo","b",1),"aprender Oído canino")
	var previous_noises := noises
	dog._watch(.2)
	dog._watch(.2)
	check(alerts.size()==1 and tr(thief._display_name_key) in alerts[0],"B1 identifica al ladrón una vez antes del ingreso")
	check(noises==previous_noises and thief.state==State.BREACHING,"aviso anticipado sin revelar a nadie")
	check(book.unlock_branch_tier("tiimo","b",2),"aprender Correo turbo")
	var speed := dog._walk_speed
	dog.global_position = Vector3(-4.4,0,-2.2)
	dog.visual_root.rotation.y = -PI*.5
	m.global_position = Vector3(.6,0,-2.2)
	EventBus.tiimo_command_requested.emit("maximo")
	dog.set_physics_process(true)
	var fastest := 0.
	for i in 56:
		await get_tree().physics_frame
		fastest = maxf(fastest,Vector2(dog.velocity.x,dog.velocity.z).length())
	dog.set_physics_process(false)
	check(fastest>speed*1.08 and dog._walk_speed==speed,"B2 acelera la respuesta al llamado sin cambiar el paseo")
	check(book.unlock_branch_tier("tiimo","b",3),"aprender Tropiezo inocente")
	dog.global_position = Vector3(-.8,0,-2.25)
	thief.global_position = dog.global_position+Vector3.BACK*.55
	thief.visual_root.rotation.y = 0.
	dog._try_feint()
	check(thief.state==State.BREACHING,"no tropieza al forzar una puerta")
	thief.state = State.PATROL
	thief._crossing = true
	dog._try_feint()
	check(thief.state==State.PATROL,"no interrumpe el paso por un acceso")
	thief._crossing = false
	thief._has_loot = true
	dog._try_feint()
	check(thief.state==State.PATROL,"no elimina el botín")
	thief._has_loot = false
	thief.visual_root.rotation.y = PI
	dog._try_feint()
	check(thief.state==State.PATROL,"debe pasar por delante")
	thief.visual_root.rotation.y = 0.
	var morale := thief.current_moral
	previous_noises = noises
	dog._try_feint()
	check(thief.state==State.TRAPPED_BLOCKED and dog._feint_cd>0. and dog._feint_hop>0.,"B3 frena al ladrón y mueve a Tiimo")
	check(thief.current_moral==morale and noises==previous_noises,"finta silenciosa y sin daño")
	check(dog._feint_cd>thief._state_timer and thief._state_timer<1.,"no encadena el tropiezo")
	GameState.set_phase(GameState.PHASE_CLEANUP)
	check(dog._feint_cd==0. and dog._heard_outside.is_empty(),"la ronda siguiente empieza sin avisos pendientes")
