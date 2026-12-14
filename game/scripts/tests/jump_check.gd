extends Node
## Recorrido con controles simulados y colisiones reales en el acto seis.
var errors := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",label)
		errors += 1


func wait_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func tap(action: String) -> void:
	Input.action_press(action)
	await wait_frames(3)
	Input.action_release(action)
	await wait_frames(3)


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	GameState.unlocked_act = 6
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var w = main.get_node("WaveDirector")
	var m = main.get_node("Characters/Maximo")
	var c = main.get_node("Characters/Constantino")
	ConfigLoader.game_config["tutorial"]["enabled"] = false
	InputRouter.set_coop_mode("2p_local")
	InputRouter.joypad_deadzone = 2.
	main.get_node("Tiimo").set_physics_process(false)
	GameState.act = 6
	EventBus.start_game_requested.emit()
	var hud = main.get_node("PrototypeHUD")
	var camera = main.get_node("CameraRig")
	var max_start := Vector3(-3.85,0,-2.55)
	var con_start := Vector3(-1.9,0,-2.55)
	m.global_position = max_start
	c.global_position = con_start
	await wait_frames(9)
	check(not ProgressionManager.learn_jump("maximo"),"no se aprende sin puntos")
	await tap("jump")
	check(not m.jump.flight and m.global_position.y<.02,"salto bloqueado")
	GameState.add_raw_exp(360,"test")
	for twin in [m,c]:
		var cid: String = twin.character_id
		var shortcut := "toggle_notebook" if twin == m else "p2_toggle_notebook"
		await tap(shortcut)
		check(GameState.is_notebook_open and hud._nb_selected_char==cid, "abrir cuaderno "+cid)
		check(get_viewport().gui_get_focus_owner()==hud._nb_char_buttons[cid],"foco inicial en "+cid)
		var btn: Button = hud.find_child("LearnJump",true,false)
		check(btn!=null and not btn.disabled,"compra disponible "+cid)
		btn.pressed.emit()
		await wait_frames(2)
		check(ProgressionManager.knows_jump(cid) and ProgressionManager.get_spent_points(cid)==1,"gasto único "+cid)
		check(not ProgressionManager.learn_jump(cid),"no se puede duplicar")
		await tap(shortcut)
		check(not GameState.is_notebook_open,"volver al juego")
	check(not ProgressionManager.learn_jump("tiimo"),"habilidad de los gemelos")
	check(m.jump.cooldown == 0., "se puede saltar de inmediato al aprender")
	for id in ["move_down","move_left","p2_move_down","p2_move_left"]:
		Input.action_press(id)
	await wait_frames(6)
	Input.action_press("jump")
	Input.action_press("p2_jump")
	await wait_frames(4)
	check(m.jump.bend>.4 and c.jump.bend>.4,"anticipación")
	Input.action_release("jump")
	Input.action_release("p2_jump")
	await wait_frames(12)
	check(m.jump.flight and c.jump.flight and m.global_position.y>.4,"dos despegues")
	var paused: Vector3 = m.global_position
	var impulse: Vector3 = m.velocity
	GameState.set_notebook_open(true)
	await wait_frames(10)
	check(m.global_position==paused and m.velocity==impulse,"cuaderno congela el vuelo")
	GameState.set_notebook_open(false)
	await tap("jump")
	check(m.velocity.y<impulse.y,"sin salto doble")
	check(m.global_position.y>.68 and m.global_position.y<.86,"supera la mesa ratona")
	check(absf(camera.global_position.y)<.01,"cámara sin vaivén")
	await wait_frames(13)
	for id in ["move_down","move_left","p2_move_down","p2_move_left"]:
		Input.action_release(id)
	await wait_frames(14)
	check(m.jump.recovery>0. and m.is_on_floor() and c.is_on_floor(),"amortiguan el aterrizaje")
	check(m.global_position.z>.2 and c.global_position.z>.2,"cruce completo")
	await wait_frames(35)
	m.is_carrying_chair = true
	await tap("jump")
	check(not m.jump.flight and not m.jump.windup,"no salta cargado")
	m.is_carrying_chair = false
	m.global_position = Vector3(-4.5,0,-4.52)
	await wait_frames(5)
	Input.action_press("move_up")
	Input.action_press("move_right")
	await tap("jump")
	await wait_frames(45)
	check(m.global_position.z>-6.,"la puerta cerrada bloquea el salto")
	Input.action_release("move_up")
	Input.action_release("move_right")
	var ball := get_tree().get_first_node_in_group("yard_ball")
	var origin: Vector3 = ball.global_position
	m.global_position = Vector3(origin.x,0,origin.z-1.)
	c.global_position = Vector3(origin.x+2,0,origin.z-1.)
	m.velocity = Vector3.ZERO
	await wait_frames(4)
	Input.action_press("move_left")
	Input.action_press("move_down")
	await wait_frames(20)
	Input.action_release("move_left")
	Input.action_release("move_down")
	check(ball.rolling and ball.global_position.z>origin.z+.25,"el pie impulsa la pelota")
	var stopped: Vector3 = ball.global_position
	GameState.set_notebook_open(true)
	await wait_frames(14)
	check(stopped==ball.global_position,"pelota en pausa")
	GameState.set_notebook_open(false)
	var stretched := false
	var anchored := true
	for i in 76:
		await wait_frames(1)
		if ball.net.active and Array(ball.net.depth).max()>.045:
			stretched = true
		anchored = anchored and ball.goal.scale == Vector3.ONE and ball.net.depth[0] == 0.
	check(stretched,"la red absorbe la pelota")
	check(anchored,"postes y bordes fijos")
	await wait_frames(165)
	check(not ball.rolling and not ball.net.active and Array(ball.net.depth).max()==0.,"reposo de la red y la pelota")
	await tap("jump")
	await wait_frames(9)
	check(m.jump.flight,"reinicio desde vuelo")
	EventBus.restart_act_requested.emit()
	await wait_frames(6)
	check(not m.jump.flight and not m.jump.windup and m.global_position.y<.1,"reinicio sin impulso")
	check(ProgressionManager.knows_jump("maximo"),"conserva la mejora en la sesión")
	check(get_tree().get_nodes_in_group("yard_ball").size()==1,"una sola pelota al reintentar")
	EventBus.return_to_menu_requested.emit()
	await wait_frames(5)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(errors)
