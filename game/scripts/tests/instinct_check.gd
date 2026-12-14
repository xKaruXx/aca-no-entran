extends Node
## Godot --headless --path game --fixed-fps 60 res://scenes/tests/instinct_check.tscn
const THIEF := preload("res://scenes/enemies/thief_novato.tscn")
const State := ThiefNovato.State
const Cues := preload("res://scripts/enemies/house_cues.gd")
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
	EventBus.start_game_requested.emit()
	for i in 6:
		await get_tree().physics_frame
	var dog: TiimoDog = main.get_node("Tiimo")
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	for actor in [dog,m,c]:
		actor.set_physics_process(false)
	GameState.set_phase(GameState.PHASE_SIEGE)
	var holder := main.get_node("EnemiesContainer")
	var rookie := _enemy(holder,"chorro_novato",Vector3(-2.,0.,0.))
	var brain := _enemy(holder,"chorro_cerebro",Vector3(-2.,0.,2.))
	_memory(rookie,brain)
	await _hearing(rookie,m)
	_taunt(rookie,brain,c)
	_dog(dog,m,c,rookie,brain)
	_steps(rookie,m,c)
	_detail(rookie,m,c)
	rookie._cues.stop()
	dog._cues.stop()
	for i in 2:
		await get_tree().process_frame
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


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
	floor_body.queue_free()
	t.state = State.PATROL
	t._target_twin = null
	t.global_position = Vector3(-2.,0.,0.)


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
	check(t._cues.stream!=null and t._cues.stream.stereo,"paso estéreo")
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
	var sample := Cues._sample(Cues.STEP,-2)
	var left := 0
	var right := 0
	for i in sample.data.size()/4:
		left += absi(sample.data.decode_s16(i*4))
		right += absi(sample.data.decode_s16(i*4+2))
	check(left>right and right>0,"orientación de pasos")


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
