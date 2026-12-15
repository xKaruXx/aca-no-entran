extends Node
## Acto 5, con el mapa y las escaleras reales. ANE_ARRIVAL_LIVE=1 espera
## la preparación completa y los dos primeros ingresos del director a 1x.
var checks := 0
var errors := 0
var floor_map
var director
var notices: Array[Dictionary] = []


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",note)
		errors += 1


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	director = main.get_node("WaveDirector")
	floor_map = main.get_node("PrototypeHUD/DesignLayer/FloorMap")
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	GameState.unlocked_act = 5
	GameState.act = 5
	EventBus.start_game_requested.emit()
	await get_tree().process_frame
	check(Engine.time_scale == 1. and GameState.phase == GameState.PHASE_PREP,"preparación a velocidad normal")
	check(floor_map.warning_index == -1 and floor_map.warning_target(director.house,0) == null,"mapa sin aviso inicial")
	if OS.get_environment("ANE_ARRIVAL_LIVE") == "1":
		await live_check()
	else:
		await unit_check()
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func unit_check() -> void:
	# Aislar el mapa de las oleadas. Los avisos usan el tiempo real de _process.
	director.set_process(false)
	var house = director.house
	var vent := 9 # Respiradero del taller.
	var upper := 7 # Ventana alta.
	EventBus.entry_warning.emit(vent,6.)
	check(floor_map.warning_index == -1,"no mostrar avisos durante la preparación")
	GameState.set_phase(GameState.PHASE_SIEGE)
	EventBus.entry_warning.emit(10,4.)
	check(floor_map.warning_index == -1,"se ignora el acceso al altillo del acto 6")
	EventBus.entry_warning.emit(vent,6.)
	check(floor_map.warning_index == vent and is_equal_approx(floor_map.warning_left,6.),"aviso previo del respiradero")
	var caption: String = floor_map.warning_caption()
	var choice: String = floor_map.cover_player
	check(choice in ["P1","P2"] and caption.begins_with(choice),"sugiere un único puesto de cobertura")
	var recommended: BaseCharacter = floor_map.get_parent()._find_twin("maximo" if choice=="P1" else "constantino")
	recommended.is_being_carried = true
	check(floor_map._choose_cover(house)!=choice,"evita asignar el aviso al cautivo")
	recommended.is_being_carried = false
	check(tr("FLOOR_BASEMENT") in caption and tr("ENTRY_TALLER") in caption and "6 s" in caption,"el aviso identifica planta, acceso y segundos")
	check(floor_map.warning_target(house,-1) == house.gateways[vent],"en el sótano marca el acceso preciso")
	for floor_num in [0,1]:
		check(floor_map.warning_target(house,floor_num) == house.stairways[floor_num],"marca la escalera de la planta %d" % floor_num)
	check(floor_map.warning_target(house,2) == null,"el altillo sigue cerrado")
	EventBus.approach_heard.emit("Tiimo")
	EventBus.decoy_noise_emitted.emit(Vector3.ZERO,8.,"tiimo")
	EventBus.tiimo_barked.emit(Vector3.ZERO,8.)
	await get_tree().create_timer(.25).timeout
	check(floor_map.warning_index == vent and floor_map.warning_left < 6.,"los ruidos de Tiimo conservan el aviso")
	var banner: String = floor_map.get_parent()._banner_objective.text
	check(tr("ENTRY_TALLER") in banner and tr("FLOOR_BASEMENT") in banner,"el aviso tiene prioridad en pantalla sobre el ruido de Tiimo")
	EventBus.notebook_toggle_requested.emit()
	var frozen: float = floor_map.warning_left
	await get_tree().create_timer(.45).timeout
	check(GameState.is_notebook_open and is_equal_approx(floor_map.warning_left,frozen),"pausar congela el aviso")
	EventBus.notebook_toggle_requested.emit()
	await get_tree().create_timer(.25).timeout
	check(not GameState.is_notebook_open and floor_map.warning_left < frozen,"cerrar el cuaderno reanuda el aviso")
	EventBus.entry_warning.emit(vent,0.)
	check(floor_map.warning_index == vent and absf(floor_map.warning_left-3.) < .6,"al llegar queda visible unos tres segundos")
	check(not floor_map.warning_incoming and tr("ENTRY_TALLER") in floor_map.warning_caption(),"al llegar se retira la cuenta regresiva")
	await get_tree().create_timer(3.7).timeout
	check(floor_map.warning_index == -1 and floor_map.warning_target(house,-1) == null and floor_map.warning_caption().is_empty(),"al expirar se borra")
	EventBus.entry_warning.emit(upper,4.)
	check(floor_map.warning_target(house,1) == house.gateways[upper] and floor_map.warning_target(house,-1) == house.stairways[-1],"desde el sótano hacia la ventana alta")
	GameState.set_phase(GameState.PHASE_CLEANUP)
	await get_tree().process_frame
	check(floor_map.warning_index == -1 and floor_map.warning_target(house,1) == null,"limpieza cancela el aviso")
	GameState.set_phase(GameState.PHASE_SIEGE)
	EventBus.entry_warning.emit(vent,5.)
	check(floor_map.warning_index == vent,"hay un aviso activo antes de salir")
	EventBus.return_to_menu_requested.emit()
	await get_tree().process_frame
	check(GameState.phase == GameState.PHASE_MENU and floor_map.warning_index == -1,"volver al menú limpia la ubicación")


func record_notice(index: int, seconds: float) -> void:
	notices.append({"index":index,"seconds":seconds,"at":Time.get_ticks_msec()})
	print("AVISO ",index," faltan ",seconds," s")
	check(floor_map.warning_index == index,"el aviso del director llega al mapa")
	check(floor_map.warning_target(director.house,0) == director.house.gateways[index],"acceso del frente señalado en planta baja")


func live_check() -> void:
	EventBus.entry_warning.connect(record_notice)
	var started := Time.get_ticks_msec()
	var prep: float = director._prep_remaining
	var deadline := started + ceili((prep + 45.) * 1000.)
	while director._spawned_count < 2 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	check(director._spawned_count == 2 and GameState.phase == GameState.PHASE_SIEGE,"dos ingresos sin adelantar la oleada")
	var route: Array = GameState.plan.waves[GameState.act-1]
	var first := int(route[0])
	var second := int(route[1])
	var arrival := -1
	var warning := -1
	var remaining := 0.
	for event in notices:
		if event.index == first and event.seconds == 0.:
			arrival = event.at
		if event.index == second and event.seconds > 0.:
			warning = event.at
			remaining = event.seconds
	check(arrival >= started + (prep-.25)*1000.,"primer ingreso al agotarse la preparación")
	check(arrival > 0 and warning > arrival,"el segundo ingreso se anuncia antes de llegar")
	var reached: Dictionary = notices.back() if not notices.is_empty() else {}
	check(reached.get("index",-1) == second and reached.get("seconds",-1.) == 0.,"al llegar se confirma el mismo acceso")
	check(remaining > 0. and (int(reached.get("at",0))-warning)*.001 >= remaining-.25,"transcurrió el tiempo anunciado")
	var matched := false
	for thief in get_tree().get_nodes_in_group("enemies"):
		if thief._assigned_entry == director.house.gateways[second]:
			matched = true
	check(matched,"el segundo ladrón usa el acceso anunciado")
