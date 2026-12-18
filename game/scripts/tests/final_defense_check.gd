extends Node
## Relevo entre pisos, ruido del mueble y ocupación de las manos.
var checks := 0
var errors := 0
var cues := []
var w: Node
var chart: Control


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label)


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	InputRouter._pad_source = func() -> Array[int]: return [9,13]
	InputRouter.set_coop_mode("2p_local")
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	w = main.get_node("WaveDirector")
	w.set_process(false)
	main.get_node("Tiimo").set_physics_process(false)
	chart = main.get_node("PrototypeHUD/DesignLayer/FloorMap")
	GameState.unlocked_act = 6
	GameState.act = 6
	GameState.set_difficulty("banda_del_barrio")
	EventBus.start_game_requested.emit()
	await get_tree().physics_frame
	check(GameState.theft_limit()==3 and w._thieves_to_spawn==7,"mismo objetivo")
	w._approaches = [1,0,2,5,6,8,10]
	for i in range(1,7):
		w._spawned_count = i
		w._schedule_next()
		check(is_equal_approx(w._spawn_timer,[0.,5.85,12.9,14.4,16.9,19.4,19.4][i]),"intervalo %d"%i)
		check(is_equal_approx(w._approach_warning,[0.,4.,4.,4.,7.5,11.,11.][i]),"aviso %d"%i)
	InputRouter.set_coop_mode("1p")
	w._schedule_next()
	check(is_equal_approx(w._spawn_timer,20.) and w._approach_warning==9.,"solitario")
	InputRouter.set_coop_mode("2p_local")
	GameState.selected_difficulty = "los_pesados"
	w._schedule_next()
	check(is_equal_approx(w._spawn_timer,14.32) and w._approach_warning==7.,"difícil")
	GameState.selected_difficulty = "banda_del_barrio"
	GameState.act = 5
	w._spawned_count = 5
	w._schedule_next()
	check(is_equal_approx(w._spawn_timer,16.9) and w._approach_warning==8.,"acto anterior")
	GameState.act = 6
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	m.global_position = Vector3(-1.,0.,6.)
	c.global_position = Vector3(73.,0.,2.)
	GameState.set_phase(GameState.PHASE_SIEGE)
	EventBus.loot_rustle.connect(func(index,seconds): cues.append([index,seconds]))
	var t: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	w._enemies_container.add_child(t)
	t.house = w.house
	t.loot = w.house.items[6]
	t.global_position = t.loot.global_position+Vector3.RIGHT*.51
	t.setup_entry(w.house.gateways[6],[],t.loot.global_position,28.)
	t.state = ThiefNovato.State.PATROL
	t.set_physics_process(false)
	t._seek_loot(.1)
	t._seek_loot(.1)
	check(cues==[[6,5.5]] and chart._rustles.size()==1,"un aviso por intento")
	check(chart._rustles[6].at==t.loot.global_position and chart._rustles[6].floor==1,"mueble fijo")
	var old := TranslationServer.get_locale()
	for locale in LocalizationManager.supported_locales:
		TranslationServer.set_locale(locale)
		var caption: String = chart.loot_caption()
		check(not ("ROOM_" in caption or "HOUSE_" in caption) and "6" in caption,"traducción "+locale)
	TranslationServer.set_locale(old)
	GameState.is_notebook_open = true
	chart._process(.45)
	check(chart._rustles[6].left==5.5,"pausa")
	GameState.is_notebook_open = false
	EventBus.entry_warning.emit(8,10.)
	EventBus.loot_rustle.emit(9,2.)
	check(chart.warning_index==8 and chart._rustles.size()==2 and "2" in chart.loot_caption(),"avisos independientes")
	chart._process(2.1)
	check(chart._rustles.size()==1 and chart._rustles.has(6),"vencimiento independiente")
	for i in 22:
		await get_tree().physics_frame
	var folder := OS.get_environment("ANE_LOOT_CAPTURE")
	if not folder.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join("aviso.png"))
	t._seek_loot(t.PACK_SECONDS)
	t._physics_process(0.)
	check(chart._rustles.is_empty() and t._has_loot and not t.loot.visible,"al cerrar la bolsa se apaga el icono")
	t._begin_grab_twin(null)
	check(t._has_loot,"intento fallido")
	t._begin_grab_twin(c)
	check(not t._has_loot and t.loot.visible and c.is_being_carried and GameState.stolen==0,"dos manos para levantar")
	var morale := t.current_moral
	t._succeed_escape_qte()
	check(t.current_moral==morale and not t.can_be_taunted(),"el primer escape no regala el remate")
	t._register_escape()
	check(t.current_moral==morale-40. and t.can_be_taunted(),"ventana del segundo escape")
	t._frustration_left = 0.
	t._register_escape()
	check(t.current_moral==morale-40. and t._failed_grabs==1,"se recuperó entre intentos")
	for difficulty in ["los_pesados","caos_total"]:
		GameState.selected_difficulty = difficulty
		t._register_escape()
		check(t.current_moral==morale-40. and t._failed_grabs==1,"sin asistencia en "+difficulty)
	GameState.selected_difficulty = "banda_del_barrio"
	GameState.act = 5
	t._register_escape()
	check(t.current_moral==morale-40. and t._failed_grabs==1,"sin asistencia antes de la final")
	GameState.act = 6
	t.queue_free()
	await get_tree().physics_frame
	await _attic_exits(m,c)
	EventBus.loot_rustle.emit(8,4.)
	GameState.set_phase(GameState.PHASE_CLEANUP)
	check(chart.warning_index<0 and chart._rustles.is_empty(),"limpieza")
	main.queue_free()
	for i in 5:
		await get_tree().process_frame
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors>0))


func _attic_exits(m: BaseCharacter, c: BaseCharacter) -> void:
	# Con ambos gemelos quietos, el Jefe quedaba entre Constantino y el
	# mueble del álbum hasta el abandono de emergencia a los 18 segundos.
	m.set_physics_process(false)
	c.set_physics_process(false)
	m.global_position = Vector3(147.5,0,7.9)
	c.global_position = Vector3(148.6,0,7.1)
	GameState.total_thieves = 8
	var gate: InteractiveEntry = w.house.gateways[10]
	var start := Vector3(149.1,0.,6.6)
	var before: PackedVector3Array = w.house.path(start,gate.get_inside_position())
	var alternate: PackedVector3Array = w.house.path(start,gate.get_inside_position(),true)
	check(not alternate.is_empty() and before != alternate,"desvío con salida libre")
	check(w.house.path(start,gate.get_inside_position())==before,"se restauran las celdas")
	for pos in [start, Vector3(149.05,0,6.55), Vector3(149.15,0,6.65), Vector3(148.6,0,5.1),
			Vector3(146.5,0,7.6), Vector3(150.,0,5.5), Vector3(147.9,0,6.5)]:
		var boss: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
		boss.enemy_id = "chorro_jefe"
		w._enemies_container.add_child(boss)
		boss.house = w.house
		boss.loot = w.house.items[10]
		boss.global_position = pos
		boss.setup_entry(gate,[],boss.loot.global_position,28.)
		boss.current_moral = 0.
		boss._enter_fleeing()
		var crossed := false
		for i in 400:
			await get_tree().physics_frame
			if not is_instance_valid(boss):
				break
			crossed = crossed or boss._crossing
		check(crossed and not is_instance_valid(boss),"salida real por la claraboya "+str(pos))
		if is_instance_valid(boss):
			boss.queue_free()
			await get_tree().physics_frame
	check(GameState.routed_thieves==7 and GameState.stolen==0,"siete huidas sin botín")
