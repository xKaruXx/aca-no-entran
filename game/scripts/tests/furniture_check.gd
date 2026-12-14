extends Node
## Prueba de búsqueda real desde el lado de cada tirador en el acto completo.
var errors := 0
var checks := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",message)
		errors += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	GameState.unlocked_act = 6
	InputRouter.set_coop_mode("2p_local")
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	GameState.act = 6
	EventBus.start_game_requested.emit()
	await frames(6)
	EventBus.power_restored_changed.emit(true)
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	var radio: InteractiveRadio = main.find_child("RadioInteractable",true,false)
	m.global_position = Vector3(-5.94,0,-.54)
	await frames(5)
	m._handle_interact_action()
	await frames(30)
	check(radio.dial.rotation.z < -.1 and not radio.can_interact(c),"sintonización reservada")
	m.cancel_timed_action()
	await frames(22)
	check(absf(radio.dial.rotation.z)<.01 and radio.can_interact(c),"cancelar sin gastar el señuelo")
	m._handle_interact_action()
	await frames(64)
	check(radio._active_remaining>0 and not radio.can_interact(c),"radio encendida")
	var count := 0
	for item in get_tree().get_nodes_in_group("interactables"):
		if not item is InteractiveContainer or not item.drawer: continue
		var actor := m if count%2==0 else c
		var other := c if actor==m else m
		var id := str(item.get_parent().get_path())
		count += 1
		actor.pocket_items.clear()
		actor._set_flashlight_enabled(false)
		actor.battery_level = 100.
		actor.global_position = item.to_global(Vector3(.15,0,.91))
		other.global_position = item.to_global(Vector3(-.81,0,.96))
		if item.reward_trap_id == InteractiveContainer.BATTERY:
			check(not item.can_interact(actor),"no gastar pilas con carga completa "+id)
		actor.battery_level = 40.
		other.battery_level = 40.
		var rest: Vector3 = item.lid.position
		await frames(4)
		check(actor._find_nearest_interactable()==item,"alcanzable "+id)
		actor._handle_interact_action()
		await frames(43)
		check(item.lid.position.distance_to(rest)>.20 and item.stash.visible,"extracción "+id)
		check(not item.can_interact(other),"un solo usuario "+id)
		actor.cancel_timed_action()
		await frames(23)
		check(item.lid.position.is_equal_approx(rest) and not item.stash.visible and item.can_interact(other),"cerrar sin perder premio "+id)
		actor._handle_interact_action()
		await frames(90)
		check(item.is_searched and not item.can_interact(other) and item.lid.position.is_equal_approx(rest),"cierre y uso único "+id)
		if item.reward_trap_id==InteractiveContainer.BATTERY:
			check(is_equal_approx(actor.battery_level,60.),"carga de pilas "+id)
		else:
			check(actor.get_pocket_count(item.reward_trap_id)==item.reward_amount,"contenido "+id)
	check(count==10,"diez cajones móviles")
	EventBus.return_to_menu_requested.emit()
	await frames(5)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(errors)
