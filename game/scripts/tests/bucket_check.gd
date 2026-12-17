extends "res://scripts/tests/pause_check.gd"
## Dos mandos virtuales y una partida solo con teclado. La animación de
## entrada se hace completa con el código de la puerta y del ladrón.
const Bucket := preload("res://scripts/traps/water_bucket.gd")
var maxi: BaseCharacter
var tino: BaseCharacter
var bucket: Bucket
var door: InteractiveEntry
var hits := 0
var splash_damage := 0.
var ambushes := 0


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter._pad_source = func(): return pads
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	hud = main.get_node("PrototypeHUD/DesignLayer")
	waves = main.get_node("WaveDirector")
	waves.set_process(false)
	main.get_node("Tiimo").set_physics_process(false)
	maxi = main.get_node("Characters/Maximo")
	tino = main.get_node("Characters/Constantino")
	GameState.unlocked_act = 6
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	EventBus.trap_triggered.connect(func(id,damage,_effect,_at):
		if id == "balde":
			hits += 1
			splash_damage = damage)
	EventBus.onomatopoeia_requested.connect(func(key,_at,_color):
		if key == "ONOM_TWIN_AMBUSH":
			ambushes += 1)
	await _act(1)
	check(not bucket,"el tutorial sigue sin polea")
	await _act(2)
	if bucket:
		await _automatic()
	await _act(3)
	if bucket:
		await _manual()
	InputRouter.set_coop_mode(InputRouter.MODE_1P)
	await _act(6)
	if bucket:
		await _miss()
	EventBus.return_to_menu_requested.emit()
	await frames(10)
	main.queue_free()
	await frames(10)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors != 0))


func _act(n: int) -> void:
	if GameState.phase != GameState.PHASE_MENU:
		EventBus.return_to_menu_requested.emit()
		await frames()
	GameState.act = n
	EventBus.start_game_requested.emit()
	await frames(8)
	bucket = get_tree().get_first_node_in_group("bucket_controls")
	if n > 1:
		door = waves.house.gateways[2]
		check(bucket != null and bucket.get_parent() == door and bucket.stage == Bucket.Stage.REST,"balde nuevo en el lavadero %d"%n)


func _intruder() -> ThiefNovato:
	var t: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	waves._enemies_container.add_child(t)
	t.house = waves.house
	t.loot = waves.house.items[2]
	t.global_position = door.get_outside_position()
	t.setup_entry(door,[],t.loot.global_position,28.)
	return t


func _automatic() -> void:
	maxi.global_position = bucket.to_global(Vector3(.19,0.,.94))
	tino.global_position = door.to_global(Vector3(.9,0.,1.32))
	await frames()
	check(not GameState.learn_bucket_control() and not bucket.can_choose_manual(),"el libro exige el taller")
	check(maxi._find_nearest_interactable() == bucket and "[Z]" not in bucket.get_prompt_text(maxi),"el tirador usa sólo A antes de aprender")
	await tap(9,JOY_BUTTON_A)
	await frames(41)
	check(maxi.is_busy and not bucket.can_interact(tino) and bucket._raised > 0.,"no se puede tirar dos veces a la vez")
	check(not maxi.is_flashlight_on and maxi.global_position.distance_to(bucket.use_stance()) < .105,"apoya ambas manos con la linterna apagada")
	maxi.cancel_timed_action()
	await frames(50)
	check(bucket._raised == 0. and bucket.stage == Bucket.Stage.REST and bucket.can_interact(tino),"se puede reintentar si lo interrumpen")
	maxi.global_position = door.to_global(Vector3(-.5,0.,2.4))
	tino.global_position = bucket.to_global(Vector3(.05,0.,.785))
	await frames()
	await tap(13,JOY_BUTTON_A)
	var count := {"Left":0,"Right":0}
	var near := {"Left":0,"Right":0}
	for i in 95:
		await frames(1)
		var overlay := tino._retarget_animator.overlay
		for side in overlay.contacts:
			if overlay.contacts[side].weight > .95:
				count[side] += 1
				var fingers = overlay.hands[side].physics
				if fingers.touching > 0 and fingers.depth < .004:
					near[side] += 1
	for side in count:
		check(count[side] > 30 and near[side] >= count[side]*.85,"dedos en contacto con el tirador o apoyo "+side)
	check(bucket.stage == Bucket.Stage.ARMED and not bucket.manual,"P2 arma automático con A")
	check(not bucket.can_interact(maxi),"no se gasta durante la preparación")
	tino.global_position = Vector3(0,0,1)
	maxi.global_position = Vector3(1,0,2)
	GameState.set_phase(GameState.PHASE_SIEGE)
	var thief := _intruder()
	var before := thief.current_moral
	var started := false
	for i in 600:
		await frames(1)
		if bucket.stage == Bucket.Stage.POURING and not started:
			started = true
			check(thief._crossing and hits == 0,"vuelca durante el cruce sin detener al pasajero")
			GameState.set_notebook_open(true)
			var frozen := bucket._elapsed
			await frames(15)
			check(frozen == bucket._elapsed and hits == 0,"el cuaderno pausa la caída")
			GameState.set_notebook_open(false)
		if bucket.stage == Bucket.Stage.EMPTY:
			break
	check(started and bucket._hit and hits == 1 and splash_damage == 38.,"un solo chorro alcanza al novato")
	check(bucket._art._impact.is_finite() and not bucket.has_water(),"agua desviada en el gorro y sin marca de reserva")
	check(thief.current_moral < before and not thief._crossing and door._passenger == null,"entra y deja libre la puerta")
	check(GameState.twin_exp.constantino > 0 and ambushes == 0,"se acredita a quien izó el balde")
	door.reset_interactable()
	check(not bucket.can_interact(tino) and bucket.stage == Bucket.Stage.EMPTY,"cerrar la puerta no repone el agua")


func _manual() -> void:
	var bookstand := get_tree().get_first_node_in_group("workshop_manual") as Node3D
	maxi.global_position = bookstand.to_global(Vector3(0.,0.,.47))
	tino.global_position = bucket.use_stance()
	await frames(16)
	check(not bucket.can_choose_manual(),"entrar al acto 3 no reemplaza la lectura")
	check(maxi._find_nearest_interactable() == bookstand and tino._find_nearest_interactable() == bucket,"P1 en el garaje y P2 en el lavadero")
	await tap(9,JOY_BUTTON_A)
	await frames(274)
	check(GameState.knows_bucket_control and "[Z]" in bucket.get_prompt_text(tino),"la lectura habilita la opción de P2 sin reiniciar")
	var glyphs := hud._cards.constantino.status.get_node("ControlGlyphs") as Control
	check(glyphs.icons == ["A","X"],"P2 ve ambos botones de Xbox")
	check(not hud._belts.constantino.info.visible and hud._belts.maximo.info.visible,"se oculta sólo el cambio de trampa del jugador junto al tirador")
	await tap(13,JOY_BUTTON_X)
	check(tino.is_busy and bucket._user == tino and bucket._choose_manual,"P2 puede empezar en manual")
	tino.cancel_timed_action()
	tino.global_position = bookstand.to_global(Vector3(0.,0.,.47))
	maxi.global_position = bucket.use_stance()
	await frames(12)
	check(hud._belts.constantino.info.visible and not hud._belts.maximo.info.visible,"X vuelve a elegir trampa al alejarse")
	await tap(9,JOY_BUTTON_X)
	await frames(115)
	check(bucket.manual and bucket.stage == Bucket.Stage.ARMED and not bucket.can_interact(maxi),"X prepara sin vaciarlo")
	GameState.set_phase(GameState.PHASE_SIEGE)
	var thief := _intruder()
	for i in 560:
		await frames(1)
		if door.is_open and not thief._crossing:
			break
	check(door.is_open and bucket.stage == Bucket.Stage.ARMED,"el cruce no dispara el modo manual")
	# Aislar el reparto de experiencia del siguiente cambio de ruta.
	thief.set_physics_process(false)
	thief.state = ThiefNovato.State.PATROL
	thief._on_decoy_noise_emitted(door.get_inside_position(),4.,"constantino")
	check(thief.state == ThiefNovato.State.INVESTIGATE and maxi._find_nearest_interactable() == bucket,"señuelo de Tino y tirador de Maxi")
	await tap(9,JOY_BUTTON_A)
	await frames(130)
	check(hits == 2 and bucket._hit and ambushes == 1,"A suelta el agua y paga una sola emboscada")
	check(GameState.twin_exp.maximo > 0 and GameState.twin_exp.constantino > 0,"premio para ambos hermanos")


func _miss() -> void:
	maxi.global_position = bucket.use_stance()
	await frames()
	check(bucket.can_choose_manual(),"mantiene el aprendizaje entre actos")
	await tap(-1,KEY_Z)
	await frames(114)
	check(bucket.manual,"Z arma en solitario")
	GameState.set_phase(GameState.PHASE_SIEGE)
	var before := GameState.twin_exp.duplicate()
	await tap(-1,KEY_E)
	await frames(130)
	check(not bucket._hit and bucket.stage == Bucket.Stage.EMPTY and hits == 2,"E gasta el agua si se anticipa demasiado")
	check(not bucket._art._impact.is_finite(),"sin un ladrón debajo el chorro llega al piso")
	check(GameState.twin_exp == before,"sin puntos por fallar")
