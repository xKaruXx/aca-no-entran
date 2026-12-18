extends Node
var errors := 0
var checks := 0
var dog: TiimoDog
var m: BaseCharacter
var c: BaseCharacter
var w: Node
var cam: Camera3D
var out := OS.get_environment("ANE_DEMO")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label," ",dog.global_position)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func shot(id: String) -> void:
	if out.is_empty() or DisplayServer.get_name()=="headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("tiimo-"+id+".png"))


func _ready() -> void:
	await frames(1)
	GameState.progress_file = ""
	var saved := ConfigFile.new()
	saved.set_value("campaign","unlocked",5)
	saved.set_value("campaign","tutorial_enabled",false)
	GameState._restore_campaign(saved)
	InputRouter._pad_source = func() -> Array[int]: return [9,13]
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	w = main.get_node("WaveDirector")
	w.set_process(false)
	m = main.get_node("Characters/Maximo")
	c = main.get_node("Characters/Constantino")
	dog = main.get_node("Tiimo")
	GameState.set_difficulty("banda_del_barrio")
	for mode in ["2p_local","1p"]:
		InputRouter.set_coop_mode(mode)
		GameState.act = 5
		EventBus.start_game_requested.emit()
		await frames(5)
		await visit(mode)
		EventBus.start_game_requested.emit()
		await frames(5)
		await walk_from_living(mode,main)
	GameState.act = 6
	GameState.unlocked_act = 6
	EventBus.start_game_requested.emit()
	await frames(3)
	check(not is_instance_valid(dog.courage),"no hereda el encuentro")
	main.queue_free()
	await frames(5)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors>0))


func walk_from_living(mode: String, main: Node) -> void:
	var solo := mode=="1p"
	InputRouter.set_partner_mode(InputRouter.PARTNER_FOLLOW)
	InputRouter.set_active_character("maximo")
	var driver := preload("res://scripts/tests/live_defender.gd").new()
	driver.setup(main,[m,c],solo)
	var story = dog.courage
	var spot: Vector3 = story.global_position
	var steps := 0
	for i in 1380:
		if story.complete:
			break
		if i%5==0:
			driver._walk(0,spot+Vector3(-.68,0,-.30),.24)
			if not solo:
				driver._walk(1,spot+Vector3(1.32,0,-.50),.24)
		await get_tree().physics_frame
		steps += 1
	driver.release()
	print("Recorrido ",mode," ",steps/60.," s ",m.global_position," ",c.global_position," ",dog.global_position)
	check(story.complete,"encuentro a pie desde el living "+mode)


func visit(mode: String) -> void:
	var story = dog.courage
	if not is_instance_valid(story):
		check(false,"falta el guante")
		return
	check(not story.complete and GameState.tiimo_bond_level==3,"empieza de nuevo")
	var spot: Vector3 = story.global_position
	m.global_position = spot+Vector3(-.86,0,-.36)
	c.global_position = Vector3(2.,0.,0.)
	await frames(3)
	check(not story.together,"falta un hermano")
	c.global_position = spot+Vector3(1.12,0,-.6)
	InputRouter.toggle_tiimo("maximo")
	await frames(8)
	check(dog.play.active() and not story.together and story.elapsed==0.,"no le quita el control de Tiimo al jugador")
	InputRouter.release_tiimo()
	for i in 650:
		await get_tree().physics_frame
		if story.elapsed > .4:
			break
	print("Llegada ",mode," ",dog.global_position," ",story.elapsed," ",story.hint)
	check(story.timid>.75,"llega caminando y pliega las orejas")
	if story.elapsed==0.:
		return
	var first: float = story.elapsed
	GameState.is_notebook_open = true
	await frames(20)
	check(story.elapsed==first,"pausa")
	GameState.is_notebook_open = false
	var here := c.global_position
	c.global_position = Vector3(4.,0.,0.)
	await frames(3)
	check(story.elapsed==0. and not story.complete,"interrumpido al separarse")
	c.global_position = here
	if not out.is_empty() and mode=="2p_local":
		await shot("juego")
		cam = Camera3D.new()
		add_child(cam)
		cam.global_position = spot+Vector3(1.29,.8,.36)
		cam.look_at(spot+Vector3(0,.28,-.24))
		cam.fov = 46.
		cam.make_current()
	var seen := 0.
	var shots := 0
	for i in 350:
		await get_tree().physics_frame
		seen = maxf(seen,story.sniff)
		if mode=="2p_local" and shots<3 and story.elapsed > [.45,1.44,2.54][shots]:
			await shot(str(shots))
			shots += 1
		if story.complete:
			break
	check(story.complete and seen>.95 and story.joy>.94,"olfato, ánimo y festejo")
	if cam:
		cam.queue_free()
	await frames(5)
	check(not story.boosted(),"sin bonificación fuera del sótano")
	dog.global_position = Vector3(-73,0,7)
	m.global_position = dog.global_position+Vector3.LEFT*4.35
	c.global_position = dog.global_position+Vector3.RIGHT*4.35
	GameState.set_phase(GameState.PHASE_SIEGE)
	m.fear_level = 48.
	c.fear_level = 48.
	dog._calm_in = 0.
	dog._watch(.05)
	check(story.boosted() and m.fear_level<48. and c.fear_level<48.,"aura para los dos a 4,35 m")
	m.global_position = dog.global_position+Vector3.LEFT*5.4
	var before := m.fear_level
	dog._calm_in = 0.
	dog._watch(.05)
	check(m.fear_level==before,"límite del aura normal")
	dog._guardian = 3
	dog._calm_in = 0.
	dog._watch(.05)
	check(m.fear_level<before,"bonificación de Guardián")
	dog._guardian = 0
	check(not dog.play.active() and not dog._pending_bark_on_arrival,"no ocupa mandos ni deja ladridos")
