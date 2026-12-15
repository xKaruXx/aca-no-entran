extends Node
## Simula los dos grupos de accesos posibles del acto final sin defensa.
## Se amplía sólo el umbral de derrota para comprobar también la última retirada.
func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	GameState.unlocked_act = 6
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var w = main.get_node("WaveDirector")
	main.get_node("Tiimo").set_physics_process(false)
	var errors := 0
	for route in [[1,0,2,4,7,9,10],[1,0,3,5,6,8,10]]:
		GameState.act = 6
		EventBus.start_game_requested.emit()
		await get_tree().physics_frame
		for twin in get_tree().get_nodes_in_group("twins"):
			twin.is_hidden = true
			twin.set_physics_process(false)
			twin.global_position = Vector3(0,0,6)
		EventBus.start_wave_requested.emit()
		var street = main.find_child("Neighborhood",true,false)
		street._car_at = INF
		street._flash_at = INF
		street._event_at = INF
		w._approaches = route
		for i in range(w._spawned_count,w._thieves_to_spawn):
			w._spawn_next_thief()
		var initial_exp := GameState.session_exp
		# La derrota depende tanto de la mitad de la banda como del máximo
		# de la dificultad. Aislar ambos límites sólo durante este recorrido.
		var difficulty := ConfigLoader.get_difficulty(GameState.selected_difficulty)
		var limit: int = difficulty.max_lost_loot
		var total := GameState.total_thieves
		GameState.total_thieves = 2 * (route.size() + 1)
		difficulty.max_lost_loot = route.size() + 1
		for i in 1900:
			await get_tree().physics_frame
			if GameState.stolen == route.size():
				break
		difficulty.max_lost_loot = limit
		GameState.total_thieves = total
		print("Accesos ",route," · salieron ",GameState.stolen)
		var exits := GameState.stolen_entries.duplicate()
		exits.sort()
		var expected: Array = route.duplicate()
		expected.sort()
		if exits != expected or GameState.stolen != route.size() or GameState.session_exp != initial_exp or ProgressionManager.streak_count != 0:
			print("FAIL salidas ", exits, " esperadas ", expected)
			for enemy in w._enemies_container.get_children():
				print("FAIL ",enemy.name," en ",enemy.global_position)
			errors += 1
	print("CHECKS 2 ERRORS ",errors)
	get_tree().quit(errors)
