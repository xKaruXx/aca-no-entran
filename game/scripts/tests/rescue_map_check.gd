extends Node
## godot --headless --fixed-fps 60 --path game res://scenes/tests/rescue_map_check.tscn
const Map := preload("res://scripts/ui/floor_map.gd")
var chart: Map
var twins: Array[BaseCharacter]
var house: Node3D
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",InputRouter.coop_mode," ",label)


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	InputRouter.set_coop_mode(InputRouter.MODE_1P)
	GameState.act = 6
	GameState.unlocked_act = 6
	EventBus.start_game_requested.emit()
	for i in 8:
		await get_tree().physics_frame
	var director := main.get_node("WaveDirector")
	director.set_process(false)
	house = director.house
	chart = main.get_node("PrototypeHUD/DesignLayer/FloorMap")
	twins = [main.get_node("Characters/Maximo"),main.get_node("Characters/Constantino")]
	GameState.set_phase(GameState.PHASE_SIEGE)
	check(chart._rescue_hint(house,twins,0,true).is_empty(),"mapa sin capturas")
	trip(0,[-1,0,1,2])
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	trip(1,[2,1,0,-1])
	for large: bool in [true,false]:
		var stairs := Vector2(134,400)
		for side in [-1,1]:
			var player := stairs+Vector2(30*side,-4)
			var badge := chart._beside_stairs(stairs,player,large,true)
			check(player.distance_to(badge)>20. and badge.distance_to(stairs)>=30.,"flecha libre al acercarse a la escalera")
		var chair := stairs+Vector2.UP*12.
		var other := stairs+Vector2.UP*24.
		var lock := chart._clear_position(chair,other,stairs,large)
		check(lock.distance_to(stairs)>=22. and lock.distance_to(other)>19.,"el candado deja espacio al aviso y al gemelo")
	await get_tree().create_timer(.7).timeout
	main.queue_free()
	for i in 5:
		await get_tree().process_frame
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func landing(f: int) -> Vector3:
	return house.stairways[f].global_position+Vector3.FORWARD*.55


func trip(index: int, floors: Array) -> void:
	var captive := twins[index]
	var helper := twins[1-index]
	var destination: int = floors.back()
	captive.set_captured(landing(destination),28.)
	EventBus.entry_warning.emit(9,6.)
	var caption := chart.warning_caption()
	check(not caption.is_empty(),"aviso de entrada activo")
	for f: int in floors:
		# Los objetos de la casa ofrecen puntos de partida repartidos por las plantas.
		for item in house.items.values():
			if house.floor_number(item.global_position)==f:
				helper.global_position = item.global_position
				break
		var small := chart._rescue_hint(house,twins,f,false)
		check(small.get("index")==index and small.get("direction")==signi(destination-f),"identidad y sentido en planta %d"%f)
		if f!=destination:
			check(chart._rescue_hint(house,twins,destination,true).is_empty(),"sin ruta desde el cautivo")
		var coop := InputRouter.coop_mode==InputRouter.MODE_2P_LOCAL
		if coop:
			check(chart._route.is_empty() and chart._from==Vector3.INF,"sin buscar caminos en miniatura en 2P")
			chart.expanded = 1 << (1-index)
		var hint := chart._rescue_hint(house,twins,f,coop) if coop else small
		var goal := landing(f) if f!=destination else captive.global_position
		var route: PackedVector3Array = house.path(helper.global_position,goal)
		check(route.size()>1 and hint.get("path")==route,"camino de la casa al destino correcto en planta %d"%f)
		var start := helper.global_position
		helper.global_position += Vector3.RIGHT*.1
		chart._rescue_hint(house,twins,f,coop)
		check(chart._from==start,"movimientos chicos conservan la ruta")
		helper.global_position = route[route.size()/2]
		chart._rescue_hint(house,twins,f,coop)
		check(chart._from==helper.global_position,"al avanzar actualiza el origen")
		if f!=destination:
			chart.expanded = 0
	check(chart.warning_caption()==caption and chart.warning_target(house,0)==house.stairways[0],"se conserva el aviso concurrente de escalera")
	helper.is_being_carried = true
	check(chart._rescue_hint(house,twins,destination,true).is_empty(),"sin guía si se llevan al otro hermano")
	helper.is_being_carried = false
	captive.rescue(helper.character_id)
	check(chart._route.is_empty() and chart._rescue_hint(house,twins,destination,true).is_empty(),"el rescate limpia el camino y la dirección")
	check(chart.warning_caption()==caption,"el rescate conserva el aviso de entrada")
