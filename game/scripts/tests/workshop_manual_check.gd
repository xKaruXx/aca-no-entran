extends Node
## godot --headless --path game --fixed-fps 60 res://scenes/tests/workshop_manual_check.tscn
const Manual := preload("res://scripts/world/workshop_manual.gd")
var manual: Manual
var maxi: BaseCharacter
var tino: BaseCharacter
var checks := 0
var errors := 0
var learned := 0
var revealed := 0
var samples := {"Left":0,"Right":0}
var touches := {"Left":0,"Right":0}
var camera: Camera3D
var output := ""


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",message)


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func tap(action: String) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)
	await frames(2)


func shot(label: String, at: Vector3, offset: Vector3) -> void:
	camera.global_position = at+offset
	camera.look_at(at,Vector3.UP)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output.path_join(label+".png"))


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	InputRouter.joypad_deadzone = 2.
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var director := main.get_node("WaveDirector")
	director.set_process(false)
	maxi = main.get_node("Characters/Maximo")
	tino = main.get_node("Characters/Constantino")
	GameState.unlocked_act = 3
	GameState.act = 2
	EventBus.start_game_requested.emit()
	await frames(8)
	check(not get_tree().get_first_node_in_group("workshop_manual"),"el libro espera a que se abra el garaje")
	EventBus.return_to_menu_requested.emit()
	await frames(6)
	GameState.act = 3
	EventBus.start_game_requested.emit()
	await frames(8)
	manual = get_tree().get_first_node_in_group("workshop_manual")
	check(is_instance_valid(manual),"instalado a partir del acto 3")
	if manual:
		if DisplayServer.get_name()!="headless" and not OS.get_environment("ANE_DEMO").is_empty():
			output = OS.get_environment("ANE_DEMO")
			camera = get_viewport().get_camera_3d()
			camera.get_parent().set_physics_process(false)
			camera.set_perspective(42.,.01,45.)
			camera.set_cull_mask_value(2,false)
			main.get_node("PrototypeHUD").hide()
			EventBus.power_restored_changed.emit(true)
			var fill := DirectionalLight3D.new()
			fill.rotation_degrees = Vector3(-48.,-51.,0.)
			fill.light_energy = .42
			add_child(fill)
			await shot("01-tapa",manual.book.to_global(Vector3(.09,.008,0)),Vector3(-.14,.38,.225))
		await read()
	main.queue_free()
	await frames(6)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors!=0))


func read() -> void:
	EventBus.interactable_used.connect(func(id: String,_name: String,_at: Vector3):
		if id=="workshop_manual": learned+=1)
	EventBus.route_reveal_requested.connect(func(_seconds: float): revealed+=1)
	maxi.global_position = manual.to_global(Vector3(-.48,0,.91))
	tino.global_position = manual.to_global(Vector3(.72,0,.96))
	await frames(4)
	check(maxi._find_nearest_interactable()==manual and not manual.can_interact(tino),"sólo Máximo puede leer frente al banco")
	check(not manual.interact(tino) and not GameState.knows_bucket_control,"Constantino no desbloquea la polea")
	var rest := manual.book.transform
	await tap("interact")
	await frames(74)
	check(maxi.is_hyperfocused and not maxi.is_flashlight_on and not maxi._notebook_prop.visible,"manos libres sin duplicar el cuaderno")
	check(manual.progress>.2 and manual.book.position.z>.15 and not GameState.knows_bucket_control,"retira el manual sin dar premio anticipado")
	await tap("move_left")
	await frames(26)
	check(not maxi.is_hyperfocused and not manual.reader and manual.book.transform.is_equal_approx(rest),"moverse deja el libro en el banco")
	check(not learned and not GameState.knows_bucket_control,"interrupción sin aprendizaje")
	var base := maxi._base_sketch_duration
	maxi._base_sketch_duration = base*.35
	await tap("interact")
	await frames(74)
	check(manual.progress>.4 and maxi.is_hyperfocused,"Pulso firme acorta el tiempo sin interrumpir el paso atrás")
	await tap("interact")
	await frames(30)
	check(not maxi.is_hyperfocused and not maxi.is_busy and not learned,"segunda pulsación cancela sin colocar una trampa")
	maxi._base_sketch_duration = base
	await tap("interact")
	await frames(82)
	GameState.set_notebook_open(true)
	var paused := manual.progress
	await frames(24)
	check(paused>.25 and manual.progress==paused,"abrir el cuaderno pausa la lectura")
	GameState.set_notebook_open(false)
	maxi.set_being_grabbed(null)
	await frames(26)
	check(maxi.is_being_carried and not manual.reader and not learned,"si lo agarran la lectura no termina en segundo plano")
	maxi.release_from_carry(maxi.global_position,1.)
	await frames(34)
	GameState.set_phase(GameState.PHASE_SIEGE)
	await tap("interact")
	var opened := 0.
	var page_height := 0.
	for i in 290:
		await get_tree().physics_frame
		if not maxi.is_hyperfocused:
			break
		opened = maxf(opened,manual.book.cover.rotation.z)
		if manual.book.leaves[0].visible:
			page_height = maxf(page_height,manual.book.leaves[0].mesh.get_aabb().size.y)
		if camera and i in [44,53,89,117,142,176,221,228]:
			var details := i in [117,142,176]
			var focus := manual.page_center() if details else maxi.visual_root.to_global(Vector3(0,.84,-.10))
			var offset := Vector3(.46,.49,.19) if details else Vector3(-.79,.39,-.10)
			await shot("lectura-%03d"%i,focus,offset)
		var overlay := maxi._retarget_animator.overlay
		for side in overlay.contacts:
			var grab: Dictionary = overlay.contacts[side]
			if grab.get("weight",0.)<.95:
				continue
			samples[side]+=1
			var fingers = overlay.hands[side].physics
			if fingers.touching>0 and fingers.depth<.004:
				touches[side]+=1
	print("MANUAL CONTACTS ",touches," / ",samples)
	for side: String in samples:
		check(samples[side]>80 and touches[side]>samples[side]*.92,"contacto de los dedos "+side)
	check(opened>3. and page_height>.14,"abre la tapa y curva las hojas en el aire")
	check(learned==1 and GameState.knows_bucket_control and not revealed and maxi._ability1_cd<=0.,"aprende la polea sin revelar rutas ni gastar la habilidad")
	check(not manual.can_interact(maxi) and not manual.interact(maxi),"no se aprende dos veces")
	check(not manual._spark.visible and manual.book.transform.is_equal_approx(rest),"tapa cerrada y sin brillo una vez aprendido")
