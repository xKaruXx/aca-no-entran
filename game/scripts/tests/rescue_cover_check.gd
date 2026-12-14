extends Node
## godot --headless --path game --max-fps 60 res://scenes/tests/rescue_cover_check.tscn
const AT := Vector3(2,0,20)
var checks := 0
var errors := 0
var rewards: Array[String] = []
var covers := 0
var barks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label)


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func call_dog() -> void:
	Input.action_press("tiimo_command")
	await frames(2)
	Input.action_release("tiimo_command")
	await frames(25)


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode("2p_local")
	InputRouter.joypad_deadzone = 2.
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var director := main.get_node("WaveDirector")
	director.set_process(false)
	GameState.act = 3
	GameState.unlocked_act = 3
	EventBus.start_game_requested.emit()
	await frames(6)
	var dog: TiimoDog = main.get_node("Tiimo")
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	m.global_position = AT
	dog.global_position = AT+Vector3.LEFT*.5
	dog.velocity = Vector3.ZERO
	GameState.set_phase(GameState.PHASE_SIEGE)
	c.set_captured(AT+Vector3.RIGHT*.12,28.)
	EventBus.exp_changed.connect(func(_total:int, _amount:int, key:String): rewards.append(key))
	EventBus.onomatopoeia_requested.connect(func(key:String, _at:Vector3, _color:Color):
		if key=="ONOM_TIIMO_COVER": covers+=1)
	EventBus.tiimo_barked.connect(func(_at:Vector3, _radius:float): barks+=1)
	GameState.tiimo_bond_level = 1
	await call_dog()
	check(barks==1 and dog._cover_left==0.,"con vínculo 1 sólo ladra")
	GameState.tiimo_bond_level = 2
	await call_dog()
	check(barks==1 and dog._cover_left>0. and c.is_captured,"vigila en silencio sin abrir las cuerdas")

	var thief: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	director._enemies_container.add_child(thief)
	thief.setup_route(Vector3.ZERO,[],Vector3.ZERO,1.)
	thief.global_position = AT+Vector3.LEFT*1.42
	thief.visual_root.rotation.y = PI*.5
	var wall := StaticBody3D.new()
	var blocker := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(.08,1.9,2.)
	blocker.shape = shape
	wall.add_child(blocker)
	add_child(wall)
	wall.global_position = AT+Vector3(-.96,.95,0)
	await frames(4)
	check(not dog._marked and not covers,"sin intercepción antes de empezar a desatar")
	m._handle_interact_action()
	await frames(10)
	check(m._rescue_target==c and not covers and dog._marked==thief,"detecta al guardia pero el muro impide el contacto")
	m.cancel_timed_action()
	await frames(2)
	check(not dog._marked and c.is_captured and rewards.is_empty(),"interrumpir el rescate no otorga premios")
	wall.queue_free()
	thief.global_position = AT+Vector3.LEFT*4.6
	dog.global_position = AT+Vector3.LEFT*.52
	dog.velocity = Vector3.ZERO
	await call_dog()
	var moral := thief.current_moral
	var start := dog.global_position
	thief.house = director.house
	thief.loot = director.house.items[0]
	thief.visual_root.rotation.y = -PI*.5
	Input.action_press("interact")
	await frames(2)
	Input.action_release("interact")
	check(m._rescue_target==c and not covers,"comienza el desatado real sin inmovilizar a distancia")
	for i in 100:
		if covers: break
		await get_tree().physics_frame
	check(covers==1 and dog._grip_left>2.9 and thief._toy_reaction=="tiimo","Tiimo frena al guardia")
	check(dog.global_position.distance_to(start)>.3 and dog._within_reach(thief),"se acercó a pie hasta el tobillo")
	check(m.is_busy and c.is_captured and rewards.is_empty() and thief.current_moral==moral,"el agarre no da EXP ni daño ni completa el rescate")
	await frames(103)
	check(not c.is_captured and not m.is_busy and rewards==["twin_rescued"],"sólo el hermano termina y cobra el rescate")
	await frames(81)
	check(covers==1 and dog._grip_left==0. and thief._toy_reaction!="tiimo","el guardia vuelve a moverse a los tres segundos")
	GameState.set_phase(GameState.PHASE_PREP)
	thief.queue_free()
	await frames(2)
	GameState.set_phase(GameState.PHASE_SIEGE)
	m.set_captured(AT+Vector3.RIGHT*.55,28.)
	c.global_position = AT+Vector3.RIGHT*.72
	dog.global_position = AT+Vector3.LEFT*.5
	dog.velocity = Vector3.ZERO
	EventBus.tiimo_command_requested.emit("maximo")
	await frames(26)
	check(dog._caller==m and dog._cover_left==0.,"las órdenes individuales mantienen su destinatario")
	await call_dog()
	check(dog._cover_left>0. and dog._caller==c and m.is_captured,"la misma tecla cubre a Constantino cuando Máximo está atado")
	main.queue_free()
	await frames(8)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)
