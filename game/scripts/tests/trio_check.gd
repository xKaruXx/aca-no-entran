extends Node
## godot --headless --path game --max-fps 60 res://scenes/tests/trio_check.tscn
const CENTER := Vector3(2,0,20)
var checks := 0
var errors := 0
var rewards: Array[String] = []
var notices: Array[String] = []
var director: Node
var dog: TiimoDog
var c: BaseCharacter
var net: TrapBase
var thief: ThiefNovato


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label)


func wait_frames(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func scenario(placer: String) -> void:
	GameState.set_phase(GameState.PHASE_PREP)
	if thief:
		thief.queue_free()
	if net:
		net.queue_free()
	await wait_frames(2)
	check(director.place_pocket_trap("red",CENTER,placer),"red en patio")
	net = director._traps_container.get_child(0)
	net.notice_chance = 0.
	dog.global_position = CENTER+Vector3.BACK*1.6
	dog.velocity = Vector3.ZERO
	c.global_position = CENTER+Vector3.RIGHT*3.
	c._ability1_cd = 0.
	thief = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	thief.enemy_id = "chorro_novato"
	director._enemies_container.add_child(thief)
	thief.global_position = CENTER+Vector3.LEFT*3.8
	thief.setup_route(Vector3.ZERO, [], Vector3.ZERO, 1.)
	thief.visual_root.rotation.y = PI*.5
	thief.flashlight_remaining = 0.
	thief.house = director.house
	thief.loot = director.house.items[0]
	rewards.clear()
	notices.clear()
	GameState.set_phase(GameState.PHASE_SIEGE)
	await wait_frames(4)


func wait_for_net() -> void:
	for i in 180:
		if thief._net:
			break
		await get_tree().physics_frame
	check(thief._toy_reaction=="red" and net._charges_left==1,"el ladrón pisa la red y gasta una carga")


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode("2p_local")
	InputRouter.joypad_deadzone = 2.
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	director = main.get_node("WaveDirector")
	director.set_process(false)
	GameState.act = 5
	GameState.unlocked_act = 5
	EventBus.start_game_requested.emit()
	await wait_frames(6)
	GameState.add_tiimo_bond(GameState.tiimo_bond_threshold)
	dog = main.get_node("Tiimo")
	c = main.get_node("Characters/Constantino")
	EventBus.exp_changed.connect(func(_total:int, _amount:int, key:String): rewards.append(key))
	EventBus.onomatopoeia_requested.connect(func(key:String, _at:Vector3, _color:Color): notices.append(key))

	var busy: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	director._enemies_container.add_child(busy)
	busy.setup_route(Vector3.ZERO, [], Vector3.ZERO, 1.)
	busy.global_position = CENTER+Vector3.BACK*3.4
	busy.state = ThiefNovato.State.BREACHING
	busy.set_physics_process(false)
	await scenario("maximo")
	check(dog._marked==thief and notices.count("ONOM_TIIMO_SCENT")==1,"olfato marca al que puede seguir Chamuyo aunque haya otro más cerca forzando la puerta")
	busy.queue_free()
	var remaining := dog._scent_left
	GameState.set_notebook_open(true)
	await wait_frames(12)
	check(dog._marked==thief and dog._scent_left==remaining,"el cuaderno no consume la oportunidad de Chamuyo")
	GameState.set_notebook_open(false)
	var start := dog.global_position
	var moral := thief.current_moral
	Input.action_press("p2_ability_1")
	await wait_frames(3)
	Input.action_release("p2_ability_1")
	check(dog._chamuyo_frame>=0 and thief.state==ThiefNovato.State.INVESTIGATE,"Chamuyo real del segundo jugador")
	await wait_for_net()
	check(start.distance_to(dog.global_position)>1. and dog.global_position.distance_to(thief.global_position)<1.05,"Tiimo corre al encuentro")
	check(is_equal_approx(moral-thief.current_moral,76.),"doble daño de moral")
	check(rewards.count("combo_trio")==1 and not rewards.has("twin_ambush") and notices.count("ONOM_FULL_TEAM")==1,"un premio del equipo sin duplicar el del dúo")
	check(dog._grip_left>2.9 and thief._state_timer>7.9 and thief._state_timer<=8.,"Muerde-Tobillos y red simultáneos")
	await wait_frames(185)
	check(dog._grip_left==0. and thief._state_timer>4.7 and thief._state_timer<5.,"el agarre dura 3 s dentro de los 8 s de la red")

	await scenario("maximo")
	EventBus.decoy_noise_emitted.emit(c.global_position,10.,"constantino")
	await wait_for_net()
	check(not rewards.has("combo_trio") and rewards.count("twin_ambush")==2,"reloj o radio sólo premia al dúo")

	await scenario("maximo")
	EventBus.decoy_noise_emitted.emit(c.global_position+Vector3.RIGHT,10.,"constantino")
	c._trigger_ability_1()
	check(dog._chamuyo_frame<0 and thief.state==ThiefNovato.State.INVESTIGATE,"si el reloj suena primero en el mismo cuadro no cuenta como Chamuyo")
	await wait_for_net()
	check(not rewards.has("combo_trio"),"sin premio de trío al seguir el reloj")

	await scenario("maximo")
	c._trigger_ability_1()
	check(dog._chamuyo_frame>=0 and not dog.try_grip_at_net(thief,net),"sin agarre a distancia")
	var wall := StaticBody3D.new()
	var blocker := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.06,1.,1.5)
	blocker.shape = box
	wall.add_child(blocker)
	add_child(wall)
	wall.global_position = CENTER+Vector3(-.29,.5,0)
	await wait_for_net()
	check(not rewards.has("combo_trio") and dog.global_position.distance_to(thief.global_position)<1.05,"sin agarre a través de una pared")
	wall.queue_free()

	await scenario("maximo")
	thief._assigned_entry = director.house.gateways[0]
	thief._has_loot = true
	thief._sack_lift = 1.
	thief.loot.hide()
	thief._bag = preload("res://scripts/world/home_furniture.gd").spawn(thief.visual_root,"Bolsa")
	c._trigger_ability_1()
	await wait_for_net()
	check(rewards.count("combo_trio")==1 and not thief._has_loot and thief.loot.visible,"Tiimo recupera la bolsa antes de que se cierre la red")

	await scenario("constantino")
	check(not dog._marked,"red de otro personaje")
	await scenario("maximo")
	EventBus.decoy_noise_emitted.emit(c.global_position,10.,"constantino")
	await wait_frames(1)
	EventBus.practiced.emit("lure")
	check(dog._chamuyo_frame<0,"sin validar un ruido anterior")
	EventBus.tiimo_command_requested.emit("constantino")
	check(not dog._marked and dog._has_move_target,"la orden manual tiene prioridad")

	main.queue_free()
	await wait_frames(6)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)
