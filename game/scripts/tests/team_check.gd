extends Node
var errors := 0
var checks := 0
var hits := 0
var sounds := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",message)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	await frames(1)
	GameState.progress_file = ""
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode("2p_local")
	InputRouter.joypad_deadzone = 2.
	GameState.act = 6
	GameState.unlocked_act = 6
	EventBus.start_game_requested.emit()
	await frames(12)
	var w = main.get_node("WaveDirector")
	var a: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	var chests := get_tree().get_nodes_in_group("team_chests")
	check(chests.size()==4,"baúles en garage, depósito y altillos")
	var box = chests[0]
	var origin: Vector3 = box.global_position
	for twin: BaseCharacter in [a,c]:
		twin.pocket_items.clear()
		twin.global_position = origin+Vector3(-.31 if twin==a else .31,0,-.85)
	await frames(6)
	check(a._find_nearest_interactable()==box and c._find_nearest_interactable()==box,"alcance del baúl")
	a._handle_interact_action()
	await frames(3)
	check(box.caller==a and not a.is_busy and not c.is_busy,"primero invita")
	c._handle_interact_action()
	await frames(60)
	check(a.is_busy and c.is_busy and a._busy_item==box,"levantan juntos")
	for twin: BaseCharacter in [a,c]:
		check(not twin._hand_flashlight.visible,"linterna guardada")
		var rig = twin._retarget_animator.overlay
		check(rig.contacts.Left.target.x>rig.contacts.Right.target.x,"brazos sin cruzar "+twin.character_id)
		for side in ["Left","Right"]:
			var hand = twin._retarget_animator.overlay.hands[side]
			check(hand.physics.touching>=2 and hand.physics.gap<.009 and hand.physics.depth<.005,"dedos en el tirador "+twin.character_id+side+" "+str(hand.physics.gap))
	var worst_gap := 0.
	var worst_depth := 0.
	for i in 48:
		await frames(1)
		for twin: BaseCharacter in [a,c]:
			for side in ["Left","Right"]:
				var physics = twin._retarget_animator.overlay.hands[side].physics
				worst_gap = maxf(worst_gap,physics.gap)
				worst_depth = maxf(worst_depth,physics.depth)
	print("Tirador en movimiento, separación y penetración (mm) ",worst_gap*1000.," / ",worst_depth*1000.)
	check(worst_gap<.009 and worst_depth<.005,"mantienen las cuatro manos durante el esfuerzo")
	await frames(54)
	check(box.moved and not a.is_busy and not c.is_busy and box.global_position.distance_to(origin)>1.3,"terminan de mover")
	check(w.house.solids[box.slot].has_point(Vector2(box.global_position.x,box.global_position.z)),"nueva huella de navegación")
	check(a.pocket_items.size()==1 and c.pocket_items.size()==1,"reparten provisiones")
	a._handle_interact_action()
	c._handle_interact_action()
	await frames(30)
	check(a.is_busy and c.is_busy,"segundo intento")
	a.cancel_timed_action()
	await frames(3)
	check(not c.is_busy and box.helpers.is_empty(),"interrupción libera a ambos")
	a._handle_interact_action()
	c._handle_interact_action()
	await frames(158)
	check(origin.distance_to(box.global_position)<.01 and a.pocket_items.size()==1,"devuelven sin duplicar")
	w._spawn_interval = 999.
	EventBus.start_wave_requested.emit()
	await frames(4)
	var at := Vector3(4,0,-2.82)
	EventBus.trap_triggered.connect(func(id,_damage,_label,_point):
		if id=="alarma": hits+=1)
	EventBus.decoy_noise_emitted.connect(func(where,_radius,_who):
		if where.distance_to(at)<.1: sounds+=1)
	w.place_pocket_trap("alarma",at,"constantino")
	var toys := preload("res://scripts/traps/loose_pieces.gd").new()
	w.house.add_child(toys)
	toys.add_to_group("loose_toys")
	var piece := RigidBody3D.new()
	piece.collision_layer = toys.DEBRIS
	var ball := CollisionShape3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = .035
	piece.add_child(ball)
	toys.add_child(piece)
	piece.global_position = at+Vector3(.19,.036,0)
	await frames(5)
	check(hits==0,"una pieza quieta no dispara la alarma")
	piece.linear_velocity = Vector3.LEFT*2.
	await frames(14)
	check(hits==1 and sounds==1,"cadena de impacto real sin doble cobro")
	GameState.set_phase(GameState.PHASE_VICTORY)
	await frames(4)
	var hud = main.get_node("PrototypeHUD")
	var comic = hud._reunion
	check(comic!=null and not hud._results_overlay.visible,"epílogo antes del puntaje")
	comic._advance()
	GameState.final_rank = "C"
	check(comic.stage.actors.size()==2,"regresan los padres")
	comic._advance()
	check(comic.stage.dog!=null and comic.stage.actors.size()==2,"Tiimo y los gemelos")
	comic._advance()
	await frames(5)
	check(not GameState.in_prologue and hud._results_overlay.visible,"volver al puntaje")
	# Liberar los reproductores de la escena antes de cerrar el mezclador.
	main.queue_free()
	await frames(8)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors!=0))
