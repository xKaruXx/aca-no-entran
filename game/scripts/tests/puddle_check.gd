extends "res://scripts/tests/pause_check.gd"
## godot --headless --path game --fixed-fps 60 res://scenes/tests/puddle_check.tscn
const State := ThiefNovato.State
const Pool := preload("res://scripts/traps/rain_puddle.gd")
var storm
var maxi: BaseCharacter
var tino: BaseCharacter
var placed: Array[String] = []
var hits := 0


func _ready() -> void:
	await get_tree().process_frame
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
	GameState.act = 6
	GameState.unlocked_act = 6
	EventBus.trap_placed.connect(func(id, _at, who):
		if id == "chispa": placed.append(who))
	EventBus.trap_triggered.connect(func(id, damage, key, _at):
		if id == "chispa":
			hits += 1
			check(damage == 36. and key == "ONOM_ZAP", "aviso y daño de la descarga"))
	EventBus.start_game_requested.emit()
	await frames(8)
	storm = get_tree().get_first_node_in_group("night_storm")
	check(storm != null, "tormenta en el acto final")
	if storm:
		GameState.set_phase(GameState.PHASE_SIEGE)
		maxi._set_flashlight_enabled(false)
		tino._set_flashlight_enabled(false)
		await _dry_and_exit()
		await _window()
		await _evaporation()
		await _door()
	EventBus.return_to_menu_requested.emit()
	await frames()
	main.queue_free()
	await frames(10)
	print("CHECKS ", checks, " ERRORS ", errors)
	get_tree().quit(int(errors != 0))


func _enter(index: int) -> ThiefNovato:
	var entry: InteractiveEntry = waves.house.gateways[index]
	var t: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	waves._enemies_container.add_child(t)
	t.house = waves.house
	t.loot = waves.house.items[index]
	t.global_position = entry.get_outside_position()
	t.setup_entry(entry, [], Vector3.ZERO, 28.)
	var before := get_tree().get_node_count_in_group("rain_puddles")
	var crossed := false
	for i in 480:
		await frames(1)
		if t._crossing:
			if not crossed:
				check(get_tree().get_node_count_in_group("rain_puddles") == before, "sin agua antes de pisar adentro")
			crossed = true
		elif crossed:
			break
	check(crossed and t.state == State.PATROL and not entry._passenger, "cruce completo " + entry.entry_id)
	# Aislar el uso por los dos mandos de la persecución posterior al cruce.
	t.set_physics_process(false)
	t.global_position = Vector3(6., 0., 4.)
	return t


func _dry_and_exit() -> void:
	storm.next_change = storm.elapsed
	await frames(100)
	check(not storm.raining and storm.rainfall == 0. and not storm.tracks.raining, "escampa y se dejan de mojar las botas")
	var t := await _enter(0)
	check(not get_tree().has_group("rain_puddles"), "entrar en seco")
	storm.next_change = storm.elapsed
	await frames(100)
	storm.next_change = INF
	check(storm.raining and storm.rainfall == 1. and storm.tracks.raining, "vuelve la lluvia")
	t.global_position = t._assigned_entry.get_inside_position()
	t._enter_fleeing()
	t._start_passage(t._assigned_entry.get_outside_position())
	t.set_physics_process(true)
	await frames(58)
	check(not is_instance_valid(t) and not get_tree().has_group("rain_puddles"), "salir con lluvia no deja charco")


func _window() -> void:
	var first := await _enter(1)
	var pool := get_tree().get_first_node_in_group("rain_puddles") as Pool
	check(pool != null, "el ventanal deja agua")
	if not pool:
		return
	check(pool.global_position.is_equal_approx(first._assigned_entry.get_inside_position()), "charco tras el alféizar")
	pool.remaining = 5.
	var next := await _enter(1)
	check(get_tree().get_node_count_in_group("rain_puddles") == 1 and pool.remaining > Pool.LIFE - .1, "el mismo acceso renueva un solo charco")
	maxi.global_position = pool.global_position + Vector3(-.46, 0., .46)
	tino.global_position = pool.global_position + Vector3(.46, 0., .46)
	maxi.battery_level = Pool.COST - 1.
	tino.battery_level = Pool.COST
	await frames()
	check(maxi._find_nearest_interactable() == pool and tino._find_nearest_interactable() == pool, "ambos mandos encuentran el charco")
	await tap(pads[0], JOY_BUTTON_A)
	check(not maxi.is_busy and not pool._user and not pool.armed and maxi.battery_level == Pool.COST - 1., "sin carga no reserva ni gasta")
	maxi.battery_level = 55.
	check(pool.get_use_seconds(maxi) > pool.get_use_seconds(tino), "Tino arma más rápido")
	await tap(pads[0], JOY_BUTTON_A)
	check(maxi.is_busy and pool._user == maxi and pool.charge > 0., "P1 inicia el montaje")
	pool.update_use(tino, 1.)
	check(not pool.can_interact(tino) and not pool.interact(tino) and pool._user == maxi, "P2 no puede apropiarse de la reserva")
	var left := pool.remaining
	var progress := pool.charge
	GameState.set_notebook_open(true)
	await frames(20)
	check(pool.remaining == left and pool.charge == progress, "el cuaderno congela montaje y evaporación")
	GameState.set_notebook_open(false)
	maxi.cancel_timed_action()
	check(pool.charge == 0. and pool.can_interact(tino) and maxi.battery_level == 55. and placed.is_empty(), "cancelar libera la pila sin gasto")
	await tap(pads[1], JOY_BUTTON_A)
	await frames(44)
	check(pool.armed and placed == ["constantino"] and tino.battery_level == 0. and not tino.is_flashlight_on, "sólo P2 gasta la última carga")
	check(not pool.can_interact(maxi) and not pool.interact(tino), "no se repite el cobro")
	maxi.global_position = Vector3(-1., 0., 1.)
	tino.global_position = Vector3(1., 0., 1.)
	first.global_position = pool.global_position + Vector3.LEFT * .31
	next.global_position = pool.global_position + Vector3.RIGHT * .31
	var before := first.current_moral + next.current_moral
	await frames(2)
	check(hits == 1 and before - first.current_moral - next.current_moral == 36., "dos ladrones pisan a la vez y recibe el golpe sólo uno")
	var victim := first if first.state == State.TRAPPED_BLOCKED else next
	check(victim._toy_reaction == "chispa" and is_equal_approx(victim._state_timer, 1.8), "aturdimiento eléctrico")
	var origin := victim._model_root.position
	victim.set_physics_process(true)
	await frames(12)
	check(victim._shock and victim._shock.visible and victim._model_root.position.y > origin.y, "destello y salto del ladrón")
	var timer := victim._state_timer
	var spent := pool.spent
	GameState.set_notebook_open(true)
	await frames(18)
	check(timer == victim._state_timer and spent == pool.spent, "pausa durante la descarga")
	GameState.set_notebook_open(false)
	await frames(86)
	check(hits == 1 and not is_instance_valid(pool) and victim.state == State.TRAPPED_BLOCKED, "el charco se consume antes de recuperarse")
	await frames(12)
	check(victim._toy_reaction.is_empty() and not victim._shock and victim._model_root.position.is_equal_approx(origin), "fin de la descarga sin efecto residual")
	victim.set_physics_process(false)
	await _retreat(first, next)


func _retreat(exhausted: ThiefNovato, laden: ThiefNovato) -> void:
	# Probar las dos causas de retirada sin depender del orden de las pisadas.
	exhausted.current_moral = 12.
	laden.global_position = laden.loot.global_position + Vector3.BACK * .60
	laden._stealing = laden.PACK_SECONDS
	laden._seek_loot(1. / 60.)
	check(laden._has_loot and not laden.loot.visible, "bolsa levantada antes del golpe")
	for t in [exhausted, laden]:
		t.apply_trap_hit("chispa", Pool.HIT, t.global_position)
		t.set_physics_process(true)
	check(exhausted.current_moral == 0. and not laden._has_loot and laden.loot.visible, "sin moral o sin botín")
	await frames(85)
	check(exhausted.state == State.TRAPPED_BLOCKED and laden.state == State.TRAPPED_BLOCKED, "primero terminan el gesto")
	await frames(26)
	check(exhausted.state == State.FLEEING and laden.state == State.FLEEING, "ambos se retiran tras la descarga")
	exhausted.queue_free()
	laden.queue_free()


func _evaporation() -> void:
	await _enter(1)
	var pool := get_tree().get_first_node_in_group("rain_puddles") as Pool
	check(pool != null, "otra pisada puede volver a mojar el ventanal")
	if pool:
		pool.remaining = .25
		check(not pool.can_interact(maxi), "sin tiempo para terminar el montaje")
		await frames(20)
		check(not is_instance_valid(pool) and hits == 1, "se evapora sin disparar")


func _door() -> void:
	await _enter(0)
	var pool := get_tree().get_first_node_in_group("rain_puddles") as Pool
	check(pool != null, "la puerta también deja agua")
	if not pool:
		return
	maxi.global_position = pool.global_position + Vector3.BACK * .57
	await frames()
	await tap(pads[0], JOY_BUTTON_A)
	await frames(66)
	check(pool.armed and placed == ["constantino", "maximo"] and maxi.battery_level == 55. - Pool.COST, "P1 arma el segundo charco")
	EventBus.restart_act_requested.emit()
	await frames(8)
	check(not is_instance_valid(pool) and not is_instance_valid(storm) and not get_tree().has_group("rain_puddles"), "el reinicio limpia la trampa armada")
