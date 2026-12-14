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
		w._approaches = route
		for i in range(w._spawned_count,w._thieves_to_spawn):
			w._spawn_next_thief()
		var initial_exp := GameState.session_exp
		GameState.total_thieves = 30
		for i in 1900:
			await get_tree().physics_frame
			if GameState.stolen == 7:
				break
		print("Accesos ",route," · salieron ",GameState.stolen)
		if GameState.stolen != 7 or GameState.session_exp != initial_exp or ProgressionManager.streak_count != 0:
			for enemy in w._enemies_container.get_children():
				print("FAIL ",enemy.name," en ",enemy.global_position)
			errors += 1
	print("CHECKS 2 ERRORS ",errors)
	get_tree().quit(errors)
