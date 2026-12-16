extends Node
## godot --headless --path game --fixed-fps 60 res://scenes/tests/comic_feats_check.tscn
const PATIO := Vector3(3.5,0,20.)
const ROOKIE := "chorro_novato"
const BOSS := "chorro_jefe"
var checks := 0
var errors := 0
var notices: Array[String] = []
var director: Node
var maxi: BaseCharacter
var tino: BaseCharacter


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ", label)


func frames(n := 3) -> void:
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = "user://comic_feats_%d.cfg" % Time.get_ticks_usec()
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	director = main.get_node("WaveDirector")
	director.set_process(false)
	main.get_node("Tiimo").set_physics_process(false)
	maxi = main.get_node("Characters/Maximo")
	tino = main.get_node("Characters/Constantino")
	GameState.unlocked_act = 6
	GameState.act = 6
	EventBus.start_game_requested.emit()
	await frames(10)
	GameState.set_phase(GameState.PHASE_SIEGE)
	GameState.album.unlocked.connect(func(id: String): notices.append(id))
	await delivery()
	await wind(false,3)
	await wind(true,2)
	await wind(true,3)
	await taunt()
	main.queue_free()
	await frames(6)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func delivery() -> void:
	var street = get_tree().get_first_node_in_group("neighborhood")
	maxi.global_position = Vector3(2.5,0,-4.8)
	for kind: String in ["neighbor","delivery"]:
		street._surprise = kind
		street._run_event()
		var guest = street.visitor
		guest.set_process(false)
		guest._process(guest.RING+.1)
		Input.action_press("peek")
		await frames()
		check(not guest.identified and not GameState.album.has("delivery"),"el timbre solo no identifica la visita")
		Input.action_release("peek")
		guest._process(guest.WAIT-guest.elapsed+.2)
		await frames()
		check(not GameState.album.has("delivery"),"sin mirar no cuenta la visita")
		Input.action_press("peek")
		await frames(5)
		check(guest.identified and GameState.album.has("delivery")== (kind=="delivery"),"identificación desde el ventanal de "+kind)
		Input.action_release("peek")
		guest._process(guest.END)
		await frames()
	check(notices.count("delivery")==1,"una sola figurita por repartidor")


func enemy(kind: String, at: Vector3) -> ThiefNovato:
	var thief: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	thief.enemy_id = kind
	director._enemies_container.add_child(thief)
	thief.set_physics_process(false)
	thief.global_position = at
	thief.state = ThiefNovato.State.PATROL
	return thief


func wind(fan: bool, fleeing: int) -> void:
	tino.global_position = PATIO
	tino._ability2_cd = 0.
	if fan:
		check(director.place_pocket_trap("harina",PATIO+Vector3.RIGHT*.95,"maximo"),"ventilador colocado")
	var thieves: Array[ThiefNovato] = []
	for i in 3:
		var side := [-1.5,-4.1,4.3] if fan else [-1.5,-.7,1.7]
		var thief := enemy(ROOKIE,PATIO+Vector3.RIGHT*float(side[i]))
		if i<fleeing:
			thief.current_moral = 5.
		thieves.append(thief)
	await frames()
	Input.action_press("p2_ability_2")
	await frames()
	Input.action_release("p2_ability_2")
	await frames(110)
	var cloud: GasCloud = get_tree().get_first_node_in_group("gas_clouds")
	check(cloud and cloud._fan_room.has_area()==fan,"sólo el ventilador activo impulsa la nube")
	check(thieves.filter(func(t): return t.is_fleeing()).size()==fleeing,"retiradas reales por la nube")
	check(GameState.album.has("wind")== (fan and fleeing==3),"no sumar impactos entre nubes ni contar aturdidos")
	if cloud:
		cloud.queue_free()
	for thief in thieves:
		thief.queue_free()
	for trap in get_tree().get_nodes_in_group("floor_traps"):
		trap.queue_free()
	await frames()


func taunt() -> void:
	check(notices.count("wind")==1,"una sola recompensa por triple retirada")
	var rookie := enemy(ROOKIE,PATIO+Vector3.RIGHT*2.)
	rookie.taunt_window_remaining = 2.
	rookie.apply_taunt_hit(rookie.max_moral*2.,1.,1.,tino)
	check(rookie.is_fleeing() and not GameState.album.has("taunt"),"el novato no es el Jefe")
	var boss := enemy(BOSS,PATIO+Vector3.LEFT*3.)
	check(not boss.apply_taunt_hit(25.,1.2,4.,tino) and not GameState.album.has("taunt"),"sin ventana de remate")
	boss.apply_trap_hit("alarma",ConfigLoader.get_trap_config("alarma"),PATIO)
	tino._trigger_ability_1()
	check(boss.taunted_this_hit and not GameState.album.has("taunt"),"la burla inicia el desafío sin premiarlo")
	rookie.state = ThiefNovato.State.PATROL
	rookie._begin_grab_twin(tino)
	check(tino.is_being_carried,"lo agarró otro ladrón")
	rookie._drop_carried_twin(true,"trapped")
	boss.apply_environmental_moral_damage(boss.max_moral)
	check(not GameState.album.has("taunt"),"liberarse después del agarre no es salir ileso")
	boss.queue_free()
	rookie.queue_free()
	await frames()
	tino.global_position = PATIO
	tino._ability1_cd = 0.
	boss = enemy(BOSS,PATIO+Vector3.LEFT*3.)
	boss.apply_trap_hit("alarma",ConfigLoader.get_trap_config("alarma"),PATIO)
	Input.action_press("p2_ability_1")
	await frames()
	Input.action_release("p2_ability_1")
	check(boss.taunted_this_hit and not GameState.album.has("taunt"),"remate de Constantino con el control de P2")
	# Separar ambos vencimientos. El Jefe sigue buscando a Constantino
	# aunque ya se haya calmado, sin llegar a tocarlo en esta prueba.
	boss._lose_sight_seconds = 12.
	boss._chase_speed = .02
	boss.set_physics_process(true)
	await frames(60)
	check(not GameState.album.has("taunt"),"no se adelanta mientras dure la furia")
	await frames(ceili(boss._enrage_timer*Engine.physics_ticks_per_second)+15)
	check(boss.state==ThiefNovato.State.CHASE and boss._enrage_timer==0. and not GameState.album.has("taunt"),"la persecución sigue activa sin furia")
	tino.global_position = director.house.stairways[1].global_position+Vector3.FORWARD*.8
	await frames(6)
	check(GameState.album.has("taunt") and notices.count("taunt")==1,"perdió de vista a Constantino y acabó la furia")
