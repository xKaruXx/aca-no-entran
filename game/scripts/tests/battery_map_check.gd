extends Node
## godot --headless --path game --fixed-fps 60 res://scenes/tests/battery_map_check.tscn
const Map := preload("res://scripts/ui/floor_map.gd")
var chart: Map
var house: Node3D
var maxi: BaseCharacter
var tino: BaseCharacter
var dog: TiimoDog
var remote: InteractiveBattery
var drawers := {}
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label," / ",chart.battery_room("maximo")," / ",chart.battery_room("constantino"))


func frames(n := 7) -> void:
	for i in n:
		await get_tree().physics_frame


func stairs(f: int) -> Vector3:
	return house.stairways[f].global_position + Vector3.FORWARD*.65


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode(InputRouter.MODE_1P)
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	GameState.unlocked_act = 6
	GameState.act = 6
	EventBus.start_game_requested.emit()
	await frames(12)
	var director := main.get_node("WaveDirector")
	director.set_process(false)
	house = director.house
	chart = main.get_node("PrototypeHUD/DesignLayer/FloorMap")
	maxi = main.get_node("Characters/Maximo")
	tino = main.get_node("Characters/Constantino")
	dog = main.get_node("Tiimo")
	for item in chart._stock():
		if item is InteractiveBattery:
			remote = item
		else:
			drawers[house.room_at(item.global_position).id] = item
	check(is_instance_valid(remote) and drawers.size()==4,"control, tres mesas de luz y altillo")
	for actor: BaseCharacter in [maxi,tino]:
		actor._set_flashlight_enabled(false)
		actor.set_physics_process(false)
		actor.global_position = stairs(0)
		actor.battery_level = actor._battery_low_threshold
	dog.set_physics_process(false)
	await frames()
	check(chart._cells.is_empty(),"la preparación no muestra pilas")
	GameState.set_phase(GameState.PHASE_SIEGE)
	InputRouter.set_active_character("maximo")
	await frames()
	check(chart.battery_room("maximo")=="living" and chart.battery_room("constantino")=="","1P en el umbral sólo guía a Máximo")
	check(chart.remote_available("maximo") and not chart.remote_available("constantino"),"consejo de Tiimo sólo para el gemelo con aviso")
	maxi.restore_battery(1.)
	await frames()
	check(chart._cells.is_empty(),"al recuperar carga desaparece")
	InputRouter.set_active_character("constantino")
	tino.global_position = stairs(-1)
	await frames()
	check(chart.battery_room("constantino")=="living" and chart._cells.constantino.direction==1,"sótano hacia el living")
	tino.global_position = stairs(2)
	await frames()
	check(chart.battery_room("constantino")=="altillo" and chart._cells.constantino.direction==0,"prioridad del altillo")
	drawers.altillo.is_searched = true
	await frames()
	check(chart.battery_room("constantino") in ["gemelos","padres","estudio"] and chart._cells.constantino.direction==-1,"otro piso más próximo")
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	maxi.battery_level = 0.
	for room: String in ["gemelos","padres","estudio"]:
		var drawer: InteractiveContainer = drawers[room]
		tino.global_position = drawer.to_global(Vector3(0,0,.85))
		await frames()
		check(chart.battery_room("constantino")==room,"selecciona un cajón cercano en "+room)
		drawer._searcher = maxi
		await frames()
		check(chart.battery_room("constantino")!=room,"no señala un cajón reservado en "+room)
		drawer._searcher = null
	await frames()
	check(chart.battery_room("maximo")=="living" and chart.battery_room("constantino")=="estudio","dos destinos independientes")
	check(chart._cell_pins(0,false).size()==1 and chart._cell_pins(1,false)[0].player==1,"un icono por mitad")
	tino.global_position = stairs(0)
	await frames()
	check(chart._cell_pins(0,true).size()==1,"mapa compartido sin repetir el control")
	EventBus.entry_warning.emit(9,6.)
	remote.update_use(maxi,.3)
	check(not chart.remote_available("constantino"),"la reserva silencia el consejo incluso antes de refrescar el mapa")
	await frames()
	check(chart.battery_room("constantino")!="living" and chart.warning_target(house,0)==house.stairways[0],"reserva del control y aviso simultáneo")
	remote.cancel_use(maxi)
	tino.set_captured(stairs(1),28.)
	await frames()
	check(chart._cells.is_empty() and chart.warning_index==9,"el rescate tiene prioridad sin quitar la alerta")
	tino.rescue("maximo")
	tino.global_position = stairs(0)
	await frames()
	check(chart.battery_room("maximo")=="living","retoma después del rescate")
	GameState.tiimo_bond_level = 2
	dog.global_position = stairs(1)
	InputRouter.toggle_tiimo("maximo")
	await frames()
	check(chart.battery_room("tiimo")=="living" and chart._cells.maximo.direction==-1,"Tiimo busca el control aunque haya pilas en la planta alta")
	dog.global_position = remote.global_position+Vector3.BACK*.55
	dog.set_physics_process(true)
	check(dog.play.courier.use(),"Tiimo retira un estuche del control")
	await frames(90)
	check(dog.play.cell_hint()=="DOG_CELL_BRING" and chart.battery_room("tiimo").is_empty(),"con el estuche en la boca no vuelve a mandar a Tiimo al control")
	check(chart.battery_room("constantino")=="living" and remote.has_charge(),"la carga sobrante sigue disponible para el otro jugador")
	maxi.global_position = drawers.gemelos.to_global(Vector3.BACK*.85)
	tino.restore_battery(65.)
	await frames()
	var pin: Dictionary = chart._cell_pins(0,false)[0] if not chart._cell_pins(0,false).is_empty() else {}
	check(pin.get("direction",0)==1 and pin.get("pin")==house.stairways[0].global_position,"al volver señala el descanso hacia el gemelo")
	check(tr("CHAR_MAXIMO") in chart.delivery_caption() and tr("ROOM_GEMELOS") in chart.delivery_caption(),"el aviso identifica hermano y ambiente")
	dog.global_position = stairs(1)
	await frames()
	check(chart._cells.maximo.get("pin")==maxi.global_position and chart._cells.maximo.get("direction")==0,"al llegar al piso señala a Máximo")
	maxi.global_position = stairs(-1)
	await frames()
	check(chart._cell_pins(0,false).is_empty(),"Tiimo con vínculo 2 no puede bajar al sótano")
	GameState.tiimo_bond_level = 3
	await frames()
	check(chart._cells.maximo.get("direction")==-1,"con vínculo 3 puede bajar a entregar")
	maxi.global_position = stairs(0)
	InputRouter.release_tiimo()
	for item in drawers.values():
		item.is_searched = true
	remote._uses_remaining = 0
	await frames()
	check(chart._cell_pins(0,true).is_empty() and chart.battery_room("maximo").is_empty(),"sin repuestos no hay pistas")
	remote.reset_interactable()
	await frames()
	check(chart.battery_room("maximo")=="living","reaparece al reponer")
	GameState.set_notebook_open(true)
	await frames()
	check(chart._cells.is_empty(),"la pausa esconde los destinos")
	GameState.set_notebook_open(false)
	GameState.set_phase(GameState.PHASE_CLEANUP)
	await frames()
	check(chart._cells.is_empty(),"limpieza sin avisos residuales")
	main.queue_free()
	await frames()
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)
