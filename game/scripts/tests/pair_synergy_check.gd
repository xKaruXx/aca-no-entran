extends Node
## Dos pruebas de integración en el patio del acto 3. La partida y el saldo
## son temporales. Se usan los controles y tiempos habituales de cada modo.
const CENTER := Vector3(3.5,0.,20.)
var director
var m: BaseCharacter
var c: BaseCharacter
var errors := 0
var checks := 0
var labels: Array[String] = []


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",InputRouter.coop_mode," ",label)
		errors += 1


func frames(n := 3) -> void:
	for i in n:
		await get_tree().physics_frame


func press(action: String) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)
	await frames(2)


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	GameState.unlocked_act = 3
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	director = main.get_node("WaveDirector")
	director.set_process(false)
	main.get_node("Tiimo").set_physics_process(false)
	m = main.get_node("Characters/Maximo")
	c = main.get_node("Characters/Constantino")
	EventBus.onomatopoeia_requested.connect(func(key,_p,_color): labels.append(key))
	check(Engine.time_scale == 1.,"velocidad normal")
	for mode in [InputRouter.MODE_1P,InputRouter.MODE_2P_LOCAL]:
		GameState.act = 3
		InputRouter.set_coop_mode(mode)
		EventBus.start_game_requested.emit()
		InputRouter.set_partner_mode(InputRouter.PARTNER_STAY)
		InputRouter.set_active_character("constantino")
		GameState.set_phase(GameState.PHASE_SIEGE)
		await frames(8)
		await assembly_check(mode == InputRouter.MODE_1P)
		await gas_check(mode == InputRouter.MODE_1P)
		EventBus.return_to_menu_requested.emit()
		await frames()
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var block := StaticBody3D.new()
	var solid := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	solid.shape = box
	block.position = at+Vector3.UP
	block.add_child(solid)
	add_child(block)
	return block


func assembly_check(solo: bool) -> void:
	var action := "interact" if solo else "p2_interact"
	c.global_position = CENTER
	m.global_position = CENTER+Vector3.BACK*2.6
	c.visual_root.rotation.y = 0.
	m.visual_root.rotation.y = 0.
	m._set_flashlight_enabled(true)
	await frames(7)
	var item := c.selected_trap_id
	var stock := c.get_pocket_count(item)
	var base := c.trap_place_seconds(item)
	await press(action)
	check(c._assembly != null and c._lit_work > 0.,"el haz de Máximo llega a las manos de Constantino")
	if not c._assembly:
		return
	var block := wall(CENTER+Vector3.BACK,Vector3(2.,2.,.12))
	await frames(2)
	var work := c._lit_work
	await frames(3)
	check(is_equal_approx(work,c._lit_work),"la pared bloquea el haz")
	block.queue_free()
	m.visual_root.rotation.y = PI
	await frames()
	check(not c._has_assembly_light(),"apuntar en sentido contrario cancela la ayuda")
	m.visual_root.rotation.y = 0.
	m._set_flashlight_enabled(false)
	await frames()
	check(not c._has_assembly_light(),"la linterna apagada no ayuda")
	c.cancel_timed_action()
	check(c.get_pocket_count(item)==stock and c._lit_work == 0. and GameState.twin_exp.maximo == 0,"interrumpir no gasta ni premia")
	m._set_flashlight_enabled(true)
	m.global_position = CENTER+Vector3.LEFT*10.
	m.visual_root.rotation.y = -PI*.5
	await frames(3)
	await press(action)
	check(not c._has_assembly_light(),"fuera del alcance del haz")
	c.cancel_timed_action()
	m.global_position = CENTER+Vector3.BACK*2.6
	m.visual_root.rotation.y = 0.
	if solo:
		m.visual_root.rotation.y = .75
		InputRouter.set_partner_mode(InputRouter.PARTNER_FOLLOW)
	await frames(3)
	labels.clear()
	var start := Engine.get_physics_frames()
	await press(action)
	while c.is_busy and Engine.get_physics_frames()-start < 140:
		await frames(1)
	var elapsed := float(Engine.get_physics_frames()-start)/Engine.physics_ticks_per_second
	print(InputRouter.coop_mode," armado ",elapsed," s / ",base," s")
	check(elapsed >= base*.78 and elapsed < base*.93,"menos tiempo sólo por trabajo iluminado")
	check(labels.count("ONOM_LIGHT_BUILD")==1,"una sola indicación visible")
	check(c.get_pocket_count(item)==stock-1 and GameState.twin_exp.maximo>0 and GameState.twin_exp.constantino>0,"un consumible y crédito para ambos")
	InputRouter.set_partner_mode(InputRouter.PARTNER_STAY)


func rookie(at: Vector3) -> ThiefNovato:
	var thief: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	director.get_node("../EnemiesContainer").add_child(thief)
	thief.set_physics_process(false)
	thief.global_position = at
	thief.state = ThiefNovato.State.PATROL
	return thief


func no_boost(at: Vector3, author: String, note: String) -> void:
	var gas := GasCloud.new()
	gas.setup(2.5,5.,25.,1.8,author)
	gas.position = at
	add_child(gas)
	await frames()
	check(not gas._fan_room.has_area(),note)
	gas.queue_free()


func gas_check(solo: bool) -> void:
	InputRouter.set_active_character("maximo")
	m.global_position = CENTER+Vector3(.95,0.,.9)
	m.visual_root.rotation.y = 0.
	c.global_position = CENTER
	await frames(6)
	m.selected_trap_id = "harina"
	var stock := m.get_pocket_count("harina")
	await press("interact")
	await frames(125)
	var fan: TrapBase
	for trap: TrapBase in get_tree().get_nodes_in_group("floor_traps"):
		if trap.trap_id=="harina":
			fan = trap
	check(fan!=null and stock>0 and m.get_pocket_count("harina")==stock-1,"armado del ventilador a pilas")
	if not fan:
		return
	InputRouter.set_active_character("constantino")
	var barrier := wall(CENTER+Vector3.RIGHT*.48,Vector3(.08,2.,1.))
	await frames()
	await no_boost(CENTER,"constantino","pared entre nube y ventilador")
	barrier.queue_free()
	await no_boost(CENTER,"maximo","no se activa con el gas de Máximo")
	await no_boost(CENTER+Vector3.LEFT*2.,"constantino","sólo funciona junto al ventilador")
	await frames()
	check(fan._fan_available,"los intentos fallidos conservan la pila")
	var close := rookie(CENTER+Vector3.LEFT*1.5)
	var far := rookie(CENTER+Vector3.RIGHT*4.3)
	var second := rookie(CENTER+Vector3.LEFT*4.1)
	var out := rookie(CENTER+Vector3.RIGHT*7.5)
	var blocked := rookie(CENTER+Vector3.BACK*3.5)
	# El segmento cruza el umbral abierto de la cocina en (4.5,16).
	var next_room := rookie(CENTER+Vector3(1.25,0.,-5.))
	var block := wall(CENTER+Vector3.BACK*1.7,Vector3(2.,2.,.1))
	await frames()
	var morale := far.current_moral
	var charges := c.fart_charges
	var support: int = GameState.twin_exp.maximo
	var own: int = GameState.twin_exp.constantino
	labels.clear()
	await press("ability_2" if solo else "p2_ability_2")
	var gas: GasCloud = get_tree().get_first_node_in_group("gas_clouds")
	check(gas!=null and c.fart_charges==charges-1,"Constantino gasta una carga")
	if not gas:
		return
	check(not fan._fan_available and fan._charges_left>0 and fan._scatter.toy.ringing>0.,"usa el impulso de pilas y conserva la harina")
	check(labels.count("ONOM_FAN_GAS")==1 and not gas._drift.is_empty(),"aviso y expansión visibles")
	check(close.current_moral < morale and far.current_moral == morale,"el viento necesita tiempo para alcanzar al segundo ladrón")
	check(GameState.twin_exp.constantino>own and GameState.twin_exp.maximo==support,"el impacto cercano sólo premia a Constantino")
	own = GameState.twin_exp.constantino
	await frames(105)
	check(far.current_moral< morale and second.current_moral<morale and far.current_moral>close.current_moral,"alcanza a varios con fuerza atenuada")
	check(gas._clear_path(next_room.global_position,.84) and not gas._clear_path(blocked.global_position,.84),"la salida de la cocina está libre y la pared del patio corta el paso")
	check(blocked.current_moral==morale and out.current_moral==morale and next_room.current_moral==morale,"no atraviesa paredes ni otras habitaciones ni excede su alcance")
	check(GameState.twin_exp.maximo>support and GameState.twin_exp.constantino==own,"premia la asistencia sin repetir el premio de la nube")
	check(gas._hit_thieves.size()==3,"un impacto por ladrón")
	block.queue_free()
	await no_boost(CENTER,"constantino","un solo impulso por montaje")
