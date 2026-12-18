extends "res://scripts/tests/pause_check.gd"
## godot --headless --path game --fixed-fps 60 res://scenes/tests/hose_check.tscn
const Hose := preload("res://scripts/traps/soap_hose.gd")
const State := ThiefNovato.State
var maxi: BaseCharacter
var tino: BaseCharacter
var hose: Hose
var gate: InteractiveEntry
var jets := 0
var slips := 0
var placed := 0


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
		if id == "manguera":
			placed += 1)
	EventBus.trap_triggered.connect(func(id,damage,_key,_at):
		if id == "manguera":
			jets += 1
			check(damage == Hose.BLAST.moral_damage,"daño del chorro")
		if id == "detergente":
			slips += 1)
	await _start(2)
	check(not hose,"sin manguera en los actos anteriores")
	await _start(3)
	if hose:
		await _team()
		await _blast()
		await _solo()
	EventBus.return_to_menu_requested.emit()
	await frames()
	main.queue_free()
	await frames(24)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors != 0))


func _start(n: int) -> void:
	if GameState.phase != GameState.PHASE_MENU:
		EventBus.return_to_menu_requested.emit()
		await frames()
	GameState.act = n
	EventBus.start_game_requested.emit()
	await frames(10)
	hose = get_tree().get_first_node_in_group("soap_hose")
	if n >= 3:
		gate = waves.house.gateways[5]
		check(hose and hose.get_parent() == gate,"una sola manguera en la galería")
		check(get_tree().get_node_count_in_group("hose_controls") == 2,"dos puestos en el mismo nivel")


func _team() -> void:
	var manual: Node3D = get_tree().get_first_node_in_group("workshop_manual")
	maxi.global_position = manual.to_global(Vector3(0.,0.,.47))
	tino.global_position = hose.nozzle.use_stance()
	await frames(12)
	check(not hose.next_post() and not hose.nozzle.get_use_seconds(tino),"requiere el manual del garaje")
	check(tino._find_nearest_interactable() == hose.nozzle and maxi._find_nearest_interactable() == manual,"foco independiente en ambos mandos")
	await tap(9,JOY_BUTTON_A)
	await frames(274)
	check(hose.next_post() == hose.nozzle and "[E]" in hose.nozzle.get_prompt_text(tino),"el manual habilita el puesto de Tino")
	check(hose.nozzle.get_use_seconds(maxi) == 0. and hose.tap.get_use_seconds(maxi) == 0.,"sin jabón y sin atar no se arma")
	maxi.global_position = hose.tap.use_stance()
	await frames()
	await tap(13,JOY_BUTTON_A)
	await frames(42)
	check(tino.is_busy and not tino.is_flashlight_on and not hose.nozzle.can_interact(maxi),"manos ocupadas y reserva")
	check(hose._progress > .4 and tino.get_pocket_count("detergente") == 1,"jabón intacto al empezar")
	tino.cancel_timed_action()
	await frames(25)
	check(hose._progress == 0. and hose.stage == Hose.Stage.LOOSE and tino.get_pocket_count("detergente") == 1,"cancelar sin gastar")
	await tap(13,JOY_BUTTON_A)
	await frames(94)
	check(hose.next_post() == hose.tap and tino.get_pocket_count("detergente") == 0,"una dosis al completar la lanza")
	check(hose.tap.get_use_seconds(tino) == 0. and maxi._find_nearest_interactable() == hose.tap,"le toca a otro hermano")
	await frames(42)
	check(not maxi.is_busy and not placed,"en cooperativo P1 decide cuándo abrir")
	await tap(9,JOY_BUTTON_A)
	await frames(36)
	maxi.cancel_timed_action()
	await frames(28)
	check(hose.stage == Hose.Stage.TIED and not placed,"cancelar la canilla conserva el jabón cargado")
	await tap(9,JOY_BUTTON_A)
	await frames(102)
	check(placed == 1 and hose.stage == Hose.Stage.ARMED and not hose.next_post(),"lista una sola vez y se retira la pista del mapa")
	check(not hose.tap.can_interact(maxi) and not hose.nozzle.can_interact(tino),"no bloquea otras interacciones")


func _intruder(kind: String) -> ThiefNovato:
	var thief: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	thief.enemy_id = kind
	waves._enemies_container.add_child(thief)
	thief.house = waves.house
	thief.loot = waves.house.items[5]
	thief.global_position = gate.get_outside_position()
	thief.setup_entry(gate,[],thief.loot.global_position,28.)
	return thief


func _blast() -> void:
	maxi.global_position = Vector3(-3,0,2)
	tino.global_position = Vector3(-4,0,2)
	waves._begin_siege()
	check(waves._approaches[3] == 5 and waves._wave_roster[3] == "chorro_fuerte","debut del Grandote por el portón lateral")
	for burglar in waves._enemies_container.get_children():
		burglar.queue_free()
	await frames()
	var before := GameState.twin_exp.duplicate()
	var exp_before := GameState.session_exp
	var big := _intruder("chorro_fuerte")
	var crossed := false
	var early := false
	for i in 540:
		await frames(1)
		if big._crossing:
			crossed = true
			early = early or jets > 0
		if jets:
			break
	check(crossed and not early and jets == 1,"cruza la puerta y sólo entonces sale el agua")
	if jets == 0:
		return
	check(big.state == State.TRAPPED_SLIP and big._wet_coat and big._slide_velocity.dot(gate.global_basis.x) > 2.,"ropa empapada y empuje lateral")
	var dx: int = GameState.twin_exp.maximo-before.maximo
	var dy: int = GameState.twin_exp.constantino-before.constantino
	check(dx > 0 and absi(dx-dy) <= 1 and dx+dy == GameState.session_exp-exp_before,"un premio compartido")
	await frames(14)
	GameState.set_notebook_open(true)
	var clock := hose.elapsed
	await frames(28)
	check(hose.elapsed == clock,"la pausa congela el chorro")
	GameState.set_notebook_open(false)
	await frames(47)
	check(hose.bins._elapsed > 0. and hose.bins._bins[0].tilt > .05,"el impulso vuelca el primer tacho")
	var tilt: float = hose.bins._bins[0].tilt
	GameState.set_notebook_open(true)
	await frames(12)
	check(hose.bins._bins[0].tilt == tilt,"la tapa y el tacho esperan al cerrar el cuaderno")
	GameState.set_notebook_open(false)
	await frames(43)
	var p := gate.to_local(big.global_position)
	check(p.x > 1.7 and p.x < 2.52 and p.z > .15 and p.y >= -.06,"derrape hacia el costado sin salir de la galería")
	var second := _intruder("chorro_novato")
	for i in 390:
		await frames(1)
		if slips:
			break
	check(slips == 1 and jets == 1 and second.state == State.TRAPPED_SLIP,"un segundo ladrón pisa espuma sin otro chorro")
	check(GameState.twin_exp.maximo == before.maximo+dx and GameState.twin_exp.constantino == before.constantino+dy,"no duplica el premio")
	second.global_position = gate.get_inside_position()
	second.state = State.PATROL
	second.set_physics_process(false)
	await frames(12)
	check(slips == 1,"un solo resbalón por ladrón")
	big.queue_free()
	second.queue_free()
	hose.elapsed = Hose.DURATION-.06
	await frames(8)
	check(not hose.spray and hose.stage == Hose.Stage.SPENT,"la espuma se seca sin rearmar la trampa")


func _solo() -> void:
	pads.resize(1)
	InputRouter.set_coop_mode(InputRouter.MODE_1P)
	await _start(6)
	check(hose.stage == Hose.Stage.LOOSE and hose.next_post() == hose.nozzle,"el manual se conserva entre actos")
	InputRouter.set_partner_mode(InputRouter.PARTNER_FOLLOW)
	if InputRouter.active_character_id != "constantino":
		await tap(9,JOY_BUTTON_LEFT_SHOULDER)
	tino.global_position = hose.nozzle.use_stance()
	maxi.global_position = hose.to_global(Vector3(-.24,0.,2.8))
	await frames(8)
	check(tino.is_controlled and not maxi.is_controlled,"LB controla al hermano con detergente")
	await tap(-1,KEY_E)
	await frames(275)
	check(hose.stage == Hose.Stage.ARMED and placed == 2 and not maxi.is_busy,"en Seguir el compañero se acerca y abre la canilla con las manos")
	EventBus.restart_act_requested.emit()
	await frames(15)
	hose = get_tree().get_first_node_in_group("soap_hose")
	check(hose.stage == Hose.Stage.LOOSE and not hose.spray and tino.get_pocket_count("detergente") == 1,"reinicio limpio con una sola dosis")
