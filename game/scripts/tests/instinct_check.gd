extends Node
## godot --headless --path game --max-fps 60 res://scenes/tests/instinct_check.tscn
const THIEF := preload("res://scenes/enemies/thief_novato.tscn")
const State := ThiefNovato.State

var checks := 0
var errors := 0
var noises := 0
var warnings: Array[String] = []
var barks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label)


func _enemy(parent: Node, id: String, at: Vector3) -> ThiefNovato:
	var actor: ThiefNovato = THIEF.instantiate()
	actor.enemy_id = id
	parent.add_child(actor)
	actor.global_position = at
	actor.state = State.PATROL
	actor.visual_root.rotation.y = 0.
	actor.set_physics_process(false)
	return actor


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode("2p_local")
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var director := main.get_node("WaveDirector")
	director.set_process(false)
	GameState.act = 6
	GameState.unlocked_act = 6
	EventBus.start_game_requested.emit()
	for i in 6:
		await get_tree().physics_frame
	var dog: TiimoDog = main.get_node("Tiimo")
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	for actor in [dog,m,c]:
		actor.set_physics_process(false)
	_navigation(director.get("house"),m,c,dog)
	GameState.set_phase(GameState.PHASE_SIEGE)
	var holder := main.get_node("EnemiesContainer")
	_backyard_passage(holder,director.get("house"))
	var rookie := _enemy(holder,"chorro_novato",Vector3(-2.,0.,0.))
	var brain := _enemy(holder,"chorro_cerebro",Vector3(-2.,0.,2.))
	_memory(rookie,brain)
	await _hearing(rookie,m)
	_taunt(rookie,brain,c)
	_dog(dog,m,c,rookie,brain)
	_steps(rookie,m,c)
	_detail(rookie,m,c)
	await _entry_cloud(holder,director.get("house"))
	await _escape_at_wall(holder,director.get("house"),m,c)
	await _front_thresholds(holder,director.get("house"),m,c)
	await _guard_bark(dog,m,rookie,brain,director.get("house").items[0])
	dog.set_physics_process(false)
	await _gallery_contact(holder,director.get("house"),m,c)
	# Liberar la partida y sus voces antes de cerrar el motor de sonido.
	main.queue_free()
	for i in 6:
		await get_tree().process_frame
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func _navigation(house: Node3D, m: BaseCharacter, c: BaseCharacter, dog: TiimoDog) -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1
	query.exclude = [m.get_rid(),c.get_rid(),dog.get_rid()]
	var space := house.get_world_3d().direct_space_state
	check(house.items.size()==11,"once botines disponibles para probar el rescate")
	for index in house.items:
		var anchor: Vector3 = house.items[index].global_position
		var room: Dictionary = house.room_at(anchor)
		var stairs: Vector3 = house.stairways[int(room.floor)].global_position+Vector3.FORWARD*.55
		var route: PackedVector3Array = house.path(stairs,anchor)
		var clear := not route.is_empty()
		query.shape = m.collision_shape.shape
		for p in route:
			query.transform = Transform3D(Basis(),p+Vector3.UP*.02)*m.collision_shape.transform
			if not space.intersect_shape(query,1).is_empty():
				clear = false
				break
		check(clear,"camino al botín %s sin atravesar marcos"%index)
		for twin: BaseCharacter in [m,c]:
			var seat := twin.seat_position(house.capture_origin(anchor,twin))
			query.shape = twin.collision_shape.shape
			query.transform = Transform3D(Basis(),seat+Vector3.UP*.02)*twin.collision_shape.transform
			check(space.intersect_shape(query,1).is_empty() and house.room_at(seat)==room,
				"asiento libre para %s junto al botín %s"%[twin.character_id,index])


func _memory(rookie: ThiefNovato, brain: ThiefNovato) -> void:
	var p := rookie.global_position
	var first := rookie.notice_chance("bolitas",p,.36)
	check(is_equal_approx(first,.36),"sin información previa")
	rookie.apply_trap_hit("bolitas",ConfigLoader.get_trap_config("bolitas"),p)
	var learned := rookie.notice_chance("bolitas",p,.36)
	check(learned>first,"recuerda dónde se cayó")
	check(rookie.notice_chance("bolitas",p+Vector3.RIGHT*2.,.36)==first,"recuerdo localizado")
	check(rookie.notice_chance("bloques",p,.36)<learned,"memoria por tipo")
	check(rookie.notice_chance("bolitas",p,.06)<first,"camuflaje de Máximo")
	check(rookie.notice_chance("bolitas",p,.0432)<first,"oscuridad")
	check(rookie.notice_chance("bolitas",p,0.)==0.,"sin inmunidad a una trampa invisible")
	var where := Vector3(-2.,0.,1.)
	var old := brain.notice_chance("bolitas",where,.36)
	brain.visual_root.rotation.y = PI
	EventBus.trap_triggered.emit("bolitas",20.,"ONOM_SLIP",where)
	check(brain.notice_chance("bolitas",where,.36)==old,"no aprende de espaldas")
	brain.visual_root.rotation.y = 0.
	EventBus.trap_triggered.emit("bolitas",20.,"ONOM_SLIP",where)
	var saw := brain.notice_chance("bolitas",where,.36)
	check(saw>old,"aprende al ver el accidente")
	brain._instinct.remember("bolitas",where)
	check(brain.notice_chance("bolitas",where,.36)>saw,"la experiencia propia pesa más")
	brain._instinct.advance(.5,brain.global_position,Vector3.FORWARD,1.,false)
	check(brain._instinct.walk_factor()<.95,"se detiene a mirar el suelo")
	rookie._instinct.advance(.5,p,Vector3.FORWARD,.15,false)
	brain._instinct.advance(.5,p,Vector3.FORWARD,.15,false)
	check(rookie._instinct.fear>brain._instinct.fear,"el novato se asusta más")
	rookie._instinct.advance(60.,p,Vector3.FORWARD,1.,false)
	check(rookie.notice_chance("bolitas",p,.36)==first,"olvida el sitio")
	rookie._process_trapped(5.)


func _hearing(t: ThiefNovato, m: BaseCharacter) -> void:
	# Fuera de la casa no interfieren muebles del escenario con esta pared.
	t.global_position = Vector3(-2.,0.,-22.)
	var source := t.global_position+Vector3.RIGHT*3.
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	wall.add_child(shape)
	wall.position = t.position+Vector3(1.5,.8,0.)
	add_child(wall)
	await get_tree().physics_frame
	t.hear_ambient(source,4.)
	check(t.state==State.PATROL,"una pared amortigua el ruido")
	var cloud := GasCloud.new()
	cloud.setup(3.5,3.,20.,2.)
	cloud.position = source
	add_child(cloud)
	var morale := t.current_moral
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(t.current_moral==morale and cloud._hit_thieves.is_empty(),"una pared frena la nube")
	cloud.queue_free()
	wall.queue_free()
	await get_tree().physics_frame
	GameState.set_notebook_open(true)
	t.hear_ambient(source,4.)
	check(t.state==State.PATROL,"pausa táctica")
	GameState.set_notebook_open(false)
	t.hear_ambient(source,4.)
	check(t.state==State.INVESTIGATE and t._investigate_target==source,"investiga el origen")
	check(not t.consume_ambush("maximo"),"el ambiente no regala combos")
	t._on_decoy_noise_emitted(source+Vector3.LEFT,4.,"constantino")
	t.hear_ambient(source,4.)
	check(t._investigate_target!=source and t.consume_ambush("maximo"),"el señuelo tiene prioridad")
	t.state = State.PATROL
	t._ambient_cd = 0.
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.,.2,5.)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position = t.position+Vector3.DOWN*.1
	add_child(floor_body)
	m.global_position = t.global_position+Vector3.RIGHT*2.
	for quiet in [true,false]:
		await get_tree().physics_frame
		m.is_sneaking = quiet
		m.velocity = Vector3(4.,-1.,0.)
		m.move_and_slide()
		t._listen_in = 0.
		t._process_patrol_or_enter(1./60.)
		check(t.state==(State.PATROL if quiet else State.INVESTIGATE),"pasos fuera de la vista, sigilo %s"%quiet)
	m.velocity = Vector3.ZERO
	m.global_position = t.global_position+Vector3.FORWARD*1.8
	check(t._scan_for_twins(.016),"ve al gemelo")
	var seen := m.global_position
	m.global_position = t.global_position+Vector3.BACK*1.8
	t._process_chase(.016)
	check(t._last_seen==seen and t.velocity.z<0.,"busca donde lo vio, sin seguirlo a ciegas")
	EventBus.power_restored_changed.emit(true)
	check(not t._scan_for_twins(.016),"la luz no permite ver hacia atrás")
	m.global_position = t.global_position+Vector3.FORWARD*4.
	t.flashlight_remaining = 0.
	check(t._scan_for_twins(.016),"al volver la luz recupera la vista frontal sin pilas")
	EventBus.power_restored_changed.emit(false)
	check(not t._scan_for_twins(.016),"en el corte se reduce el alcance sin pilas")
	floor_body.queue_free()
	t.state = State.PATROL
	t._target_twin = null
	t.global_position = Vector3(-2.,0.,0.)


func _entry_cloud(holder: Node, house: Node3D) -> void:
	var entry: InteractiveEntry = house.gateways[0]
	var t := _enemy(holder,"chorro_novato",entry.get_outside_position())
	t.house = house
	t.loot = entry
	t.setup_entry(entry,[],Vector3.ZERO,28.)
	t.set_physics_process(true)
	var before := GameState.routed_thieves
	var morale := t.current_moral
	t.apply_sound_confusion(15.,3.)
	check(t.state==State.BREACHING and t.current_moral==morale,"el ruido no interrumpe la apertura")
	var cloud := GasCloud.new()
	cloud.setup(2.5,5.,25.,1.8)
	cloud.position = entry.get_inside_position()
	add_child(cloud)
	var tested := false
	for frame in 360:
		await get_tree().physics_frame
		if not is_instance_valid(t) or t.state==State.TRAPPED_STUN:
			break
		if t._crossing and not tested:
			tested = true
			t.apply_sound_confusion(15.,3.)
			check(t.state==State.BREACHING and t.current_moral==morale,"el cruce sigue hasta el interior")
	check(tested and is_instance_valid(t) and not t._crossing,"cruza la puerta")
	if not is_instance_valid(t):
		return
	check(GameState.routed_thieves==before and not t._routed_emitted,"entrar no equivale a huir")
	check(t.state==State.TRAPPED_STUN and t.current_moral==morale-25.,"la nube hace efecto adentro una sola vez")
	t.apply_sound_confusion(15.,3.)
	check(t.current_moral==morale-40. and t._toy_reaction=="ruido","el sonido funciona bajo techo")
	t.queue_free()
	cloud.queue_free()


func _escape_at_wall(holder: Node, house: Node3D, m: BaseCharacter, c: BaseCharacter) -> void:
	# El impulso sin obstáculos termina en la calle (z = -6.19).
	var t := _enemy(holder,"chorro_novato",Vector3(-.2,0.,-4.74))
	t.house = house
	t.loot = house.items[0]
	m.global_position = Vector3(-.2,0.,-5.48)
	t.set_physics_process(true)
	for i in 72:
		await get_tree().physics_frame
		if t.state==State.GRABBING_TWIN and t._qte_cursor>=.45:
			break
	check(m.is_in_escape_qte,"el gemelo tiene una oportunidad de escapar junto a la pared")
	Input.action_press("interact")
	await get_tree().physics_frame
	Input.action_release("interact")
	await get_tree().physics_frame
	check(m.is_grab_immune() and not m.is_being_carried and t.state==State.TRAPPED_STUN,"escape a tiempo")
	check(house.room_at(m.global_position).get("id")=="living" and m.global_position.z> -5.6,"la caída no cruza el muro")
	t.set_physics_process(false)
	t.global_position = Vector3(-.2,0.,-5.22)
	t.visual_root.rotation.y = PI*.5
	t._begin_grab_twin(c)
	t._begin_carrying_twin()
	t.apply_sound_confusion(15.,3.)
	check(not c.is_being_carried and c.is_grab_immune() and c.global_position.z> -5.6,"liberación lateral sin atravesar muros")
	t.queue_free()


func _front_thresholds(holder: Node, house: Node3D, m: BaseCharacter, c: BaseCharacter) -> void:
	# La prueba con la nube dejó abierta la puerta. Un segundo novato
	# abre el ventanal para comprobar ambos accesos con las hojas retiradas.
	var window: InteractiveEntry = house.gateways[1]
	var t := _enemy(holder,"chorro_novato",window.get_outside_position())
	t.house = house
	t.loot = house.items[1]
	t.setup_entry(window,[],t.loot.global_position,28.)
	t.set_physics_process(true)
	for frame in 360:
		await get_tree().physics_frame
		if t.state!=State.BREACHING:
			break
	check(window.is_open and t.state==State.PATROL,"el ladrón cruza el ventanal")
	t.queue_free()
	var players := [m,c]
	for i in 2:
		var twin: BaseCharacter = players[i]
		var entry: InteractiveEntry = house.gateways[i]
		twin.global_position = entry.get_inside_position()
		twin.velocity = Vector3.ZERO
		twin.set_physics_process(true)
	var keys := ["move_up","move_right","p2_move_up","p2_move_right"]
	for key in keys:
		Input.action_press(key)
	for frame in 42:
		await get_tree().physics_frame
	for key in keys:
		Input.action_release(key)
	for i in 2:
		var twin: BaseCharacter = players[i]
		var entry: InteractiveEntry = house.gateways[i]
		var z := twin.global_position.z
		check(entry.is_open and z < -5.4 and z > -5.7,"el gemelo llega al umbral sin salir a la calle "+entry.entry_id)
		check(entry.can_interact(twin),"puede volver a cerrar "+entry.entry_id)
		var ray := PhysicsRayQueryParameters3D.create(entry.get_inside_position()+Vector3.UP,
			entry.get_outside_position()+Vector3.UP,1,[twin.get_rid()])
		check(house.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"vista libre por "+entry.entry_id)


func _guard_bark(dog: TiimoDog, m: BaseCharacter, first: ThiefNovato, second: ThiefNovato, loot: Node3D) -> void:
	# Ambos están embolsando. Sólo uno está al alcance del primer ladrido.
	dog.global_position = m.global_position+Vector3.BACK*.5
	for t: ThiefNovato in [first,second]:
		t.state = State.PATROL
		t.loot = loot
		t._stealing = .5
	first.global_position = dog.global_position+Vector3.RIGHT*2.
	second.global_position = dog.global_position+Vector3.RIGHT*9.
	dog._emit_bark(5.,true)
	check(first.state==State.INVESTIGATE and second.state==State.PATROL,"la guardia distrae al ladrón cercano")
	var hold := first._investigate_wait
	first.state = State.PATROL
	second.global_position = dog.global_position+Vector3.RIGHT*3.
	dog._emit_bark(5.,true)
	check(first._packing() and second.state==State.INVESTIGATE,"cada ladrón aprende a ignorar la guardia por separado")
	EventBus.tiimo_command_requested.emit(m.character_id)
	dog.set_physics_process(true)
	for frame in 60:
		await get_tree().physics_frame
		if first.state==State.INVESTIGATE:
			break
	check(first.state==State.INVESTIGATE and is_equal_approx(hold,first._investigate_wait),"la orden manual sigue distrayendo con las mismas mejoras")
	check(not first.consume_ambush("maximo"),"la orden no crea un combo de los gemelos")


func _backyard_passage(holder: Node, house: Node3D) -> void:
	# La cuadrícula permitía ir por detrás de los bancos, pero allí se
	# encajaba la cápsula de 84 cm entre el respaldo y la pared del patio.
	var west := Vector3(8.05,.02,24.42)
	var east := Vector3(16.3,.02,24.42)
	var t := _enemy(holder,"chorro_fuerte",west)
	for origin: Vector3 in [west,east]:
		var goal := east if origin==west else west
		var route: PackedVector3Array = house.path(origin,goal)
		var straight := not route.is_empty()
		for point in route:
			if absf(point.z-origin.z)>.15:
				straight = false
				break
		check(straight and not t.test_move(Transform3D(Basis(),origin),goal-origin),
			"el Grandote puede pasar detrás de los dos bancos desde x=%s"%origin.x)
	t.queue_free()


func _gallery_contact(holder: Node, house: Node3D, m: BaseCharacter, c: BaseCharacter) -> void:
	# En la galería, el radio del Grandote lo deja justo entre el gemelo
	# que acaba de escapar y la esquina del mueble, a un paso del nodo (10,14).
	var t := _enemy(holder,"chorro_fuerte",Vector3(8.5,0.,13.9))
	t.house = house
	t.loot = house.items[5]
	t.setup_entry(house.gateways[5],[],t.loot.global_position,28.)
	t.state = State.PATROL
	t.visual_root.rotation.y = -PI*.5
	m.escape_from_grab(Vector3(10.151,0.,14.4),t._escape_immunity_seconds)
	c.global_position = Vector3(9.1,0.,15.6)
	t.set_physics_process(true)
	var protected := true
	var contact := false
	for frame in 300:
		await get_tree().physics_frame
		for i in t.get_slide_collision_count():
			if t.get_slide_collision(i).get_collider()==m:
				contact = true
		if m.is_grab_immune() and t.state in [State.CHASE,State.GRABBING_TWIN]:
			protected = false
		if t.state == State.GRABBING_TWIN:
			break
	check(contact and protected,"el roce en la galería respeta la inmunidad tras escapar")
	check(t.state==State.GRABBING_TWIN and m.is_in_escape_qte,"al terminar la inmunidad mira al gemelo que le impide avanzar")
	t.queue_free()


func _taunt(t: ThiefNovato, brain: ThiefNovato, c: BaseCharacter) -> void:
	c.global_position = Vector3(-2.,0.,-2.)
	for actor: ThiefNovato in [t,brain]:
		actor.current_moral = actor.max_moral
		actor.apply_trap_hit("bloques",ConfigLoader.get_trap_config("bloques"),actor.global_position)
		var before := actor.notice_chance("bloques",actor.global_position,.36)
		check(actor.apply_taunt_hit(1.,1.2,4.,c),"burla durante el tropiezo")
		check(not actor.apply_taunt_hit(1.,1.2,4.,c),"una vez por accidente")
		check(actor.notice_chance("bloques",actor.global_position,.36)<before,"la rabia distrae")
		check(actor.state==State.TRAPPED_BLOCKED,"mantiene la animación")
		actor._process_trapped(actor._state_timer+.01)
		check(actor.state==State.CHASE and actor._target_twin==c,"persigue al responsable al recuperarse")
		actor.state = State.PATROL
	check(brain._enrage_timer<t._enrage_timer,"el cerebro se controla antes")


func _dog(dog: TiimoDog, m: BaseCharacter, c: BaseCharacter, t: ThiefNovato, brain: ThiefNovato) -> void:
	EventBus.approach_heard.connect(func(room: String): warnings.append(room))
	EventBus.decoy_noise_emitted.connect(func(_at: Vector3,_radius: float,_id: String): noises += 1)
	EventBus.tiimo_barked.connect(func(_at: Vector3,_radius: float): barks += 1)
	brain.state = State.FLEEING
	dog.global_position = Vector3(-4.,0.,0.)
	m.global_position = dog.global_position+Vector3.FORWARD
	c.global_position = Vector3(5.,0.,0.)
	m.is_hidden = true
	m.fear_level = 25.
	c.fear_level = 25.
	GameState.tiimo_bond_level = 0
	dog._watch(.2)
	check(warnings.is_empty() and noises==1 and barks==1,"el celoso ladra sin avisar la sala")
	GameState.tiimo_bond_level = 1
	dog._bark_cd = 0.
	dog._watch(.2)
	check(warnings.size()==1 and warnings[0]=="Living" and dog._watch_left==0.,"la tregua avisa dónde")
	GameState.tiimo_bond_level = 2
	dog._bark_cd = 0.
	dog._watch(.2)
	check(noises==2 and barks==3,"no delata al gemelo escondido")
	check(dog._watch_left>0. and dog._watch_post==t.global_position,"recuerda el último acceso")
	dog._watch(.2)
	check(barks==3,"un solo ladrido por aviso")
	dog._on_tiimo_bribed_by_fiambre(Vector3.ZERO,6.)
	check(dog._fiambre_distract_timer>0. and dog._fiambre_distract_timer<6.,"nivel dos reconoce el fiambre antes")
	GameState.tiimo_bond_level = 3
	dog._on_restart_act_requested()
	dog.global_position = m.global_position+Vector3.BACK
	dog._on_tiimo_bribed_by_fiambre(Vector3.ZERO,6.)
	check(dog._fiambre_distract_timer==0.,"mejor amigo resiste el soborno")
	dog._watch(.25)
	check(m.fear_level<25. and c.fear_level==25.,"aura de coraje de proximidad")
	dog._on_tiimo_command_requested("maximo")
	check(dog._pending_bark_on_arrival and dog._watch_left==0.,"una orden interrumpe la guardia")
	m.is_hidden = false


func _steps(t: ThiefNovato, m: BaseCharacter, c: BaseCharacter) -> void:
	t.global_position = m.global_position+Vector3.RIGHT*2.
	c.global_position = Vector3(5.,0.,3.)
	t._cues.step(t,.21,3.,1.,false,false)
	check(t._cues.stream!=null and t._cues.bus==Sfx.direction(Vector3.RIGHT*2.),"paso hacia el lado del ladrón")
	t._cues.step(t,.29,3.,1.,false,false)
	check(t._cues.foot==0,"un solo paso por apoyo")
	t._cues.step(t,.51,3.,1.,true,false)
	check(t._cues.foot==1 and t._cues.pitch_scale<1.,"cambio de pie y timbre grave")
	InputRouter.set_coop_mode("1p")
	InputRouter.active_character_id = "maximo"
	m.is_hyperfocused = true
	t._cues.stream = null
	t._cues.step(t,.01,3.,1.,false,false)
	check(t._cues.stream==null,"el hiperfoco amortigua los pasos lejanos")
	t.global_position = m.global_position+Vector3.RIGHT
	t._cues.step(t,.51,3.,1.,false,false)
	check(t._cues.stream!=null,"se oye el último paso durante el hiperfoco")
	m.is_hyperfocused = false
	var camera := get_viewport().get_camera_3d()
	var right := camera.global_basis.x if camera else Vector3.RIGHT
	for side in [-1.,1.]:
		var route := AudioServer.get_bus_index(Sfx.direction(right*side*4.))
		var pan := AudioServer.get_bus_effect(route,0) as AudioEffectPanner
		check(pan != null and pan.pan*side>.3 and absf(pan.pan)<1.,"orientación estéreo de pasos")


func _detail(t: ThiefNovato, m: BaseCharacter, c: BaseCharacter) -> void:
	InputRouter.set_coop_mode("2p_local")
	t.state = State.PATROL
	t.global_position = Vector3(144.,0.,3.)
	t.flashlight_remaining = 12.
	var overlay := t._retarget_animator.overlay
	check(t._needs_detail(),"sin aviso de visibilidad conserva la pose completa")
	t._in_view = VisibleOnScreenNotifier3D.new()
	t.add_child(t._in_view)
	check(not t._needs_detail(),"otra planta fuera de ambas cámaras")
	var distance := t.sight_distance()
	t._update_thief_skeleton_anim(.016,false)
	t._update_vision_cone(false)
	check(not overlay.active and not t.vision_cone_mesh.visible,"evita gestos y malla fuera de cuadro")
	check(t.sight_distance()==distance and t.torch_lit(),"conserva la detección y la luz")
	t.state = State.TRAPPED_BLOCKED
	t._update_thief_skeleton_anim(.016,false)
	check(overlay.active,"las interacciones fuera de cuadro continúan")
	t.state = State.PATROL
	t._update_thief_skeleton_anim(.016,false)
	c.global_position = t.global_position+Vector3.RIGHT*2.
	t._update_thief_skeleton_anim(.016,t._needs_detail())
	t._update_vision_cone(t._needs_detail())
	check(overlay.active and t.vision_cone_mesh.visible,"segundo gemelo al cambiar de piso")
	c.global_position = Vector3.ZERO
	m.global_position = t.global_position+Vector3.LEFT*2.
	check(t._needs_detail(),"primer gemelo al cambiar de piso")
