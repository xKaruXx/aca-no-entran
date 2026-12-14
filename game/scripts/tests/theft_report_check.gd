extends Node
## Godot --headless --path game --max-fps 60 res://scenes/tests/theft_report_check.tscn
## Con render se puede indicar la carpeta de capturas en ANE_THEFT_CAPTURE.
var checks := 0
var errors := 0
var hud


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label)


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _ready() -> void:
	await frames(1)
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	GameState.set_difficulty("chorros_novatos")
	GameState.unlocked_act = 6
	InputRouter.set_coop_mode("2p_local")
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	hud = main.get_node("PrototypeHUD")
	var director := main.get_node("WaveDirector")
	director.set_process(false)
	GameState.act = 6
	EventBus.start_game_requested.emit()
	await frames(6)
	var house: Node3D = director.get("house")
	check(house.items.size()==11,"once botines físicos")
	for index in house.items:
		var sign: Label3D = house.items[index].find_children("*","Label3D",false,false)[0]
		check(sign.text==tr(GameState.loot_key(index)),"etiqueta de botín %d"%index)
	GameState.set_phase(GameState.PHASE_SIEGE)
	await _single_theft(main,house)
	for i in [0,6,10]:
		GameState.record_theft(i)
	check(GameState.phase==GameState.PHASE_DEFEAT and GameState.stolen_entries==[5,0,6,10],"incluir el último robo en la derrota")
	await _layouts("derrota")
	GameState.act = 5
	EventBus.start_game_requested.emit()
	await frames(4)
	check(GameState.stolen_entries.is_empty() and GameState.stolen==0,"reinicio limpio")
	GameState.set_phase(GameState.PHASE_SIEGE)
	GameState.record_theft(9)
	GameState.record_theft(7)
	GameState.finish_act(true,"test")
	await _layouts("victoria")
	EventBus.start_game_requested.emit()
	GameState.set_phase(GameState.PHASE_SIEGE)
	GameState.record_theft()
	GameState.finish_act(false,"RESULTS_LOOT_LOST")
	await frames(6)
	check(GameState.stolen==1 and GameState.stolen_entries.is_empty(),"llamada anterior sin índice")
	check(hud._results_overlay.visible and not hud._res_thefts.is_visible_in_tree(),"no inventar un objeto cuando se desconoce")
	main.queue_free()
	await frames(6)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func _single_theft(main: Node, house: Node3D) -> void:
	# Entrada, recorrido al patio, recolección y salida normales. El informe
	# espera a que la bicicleta cruce el portón, incluso si ya está en la bolsa.
	var enemy: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	main.get_node("EnemiesContainer").add_child(enemy)
	var gate: InteractiveEntry = house.gateways[5]
	enemy.house = house
	enemy.loot = house.items[5]
	enemy.global_position = gate.global_position+gate.outside_offset.normalized()*2.55
	enemy.setup_entry(gate,[],enemy.loot.global_position,28.)
	var carried := false
	for i in 2100:
		await get_tree().physics_frame
		if GameState.stolen>0 or not is_instance_valid(enemy):
			break
		if enemy._has_loot:
			carried = true
	check(carried,"la bolsa no se cuenta antes de salir")
	check(GameState.stolen==1 and GameState.stolen_entries==[5],"salida efectiva por el portón lateral")


func _layouts(tag: String) -> void:
	var old := TranslationServer.get_locale()
	for locale in LocalizationManager.supported_locales:
		TranslationServer.set_locale(locale)
		EventBus.locale_changed.emit(locale)
		for i in 5:
			await get_tree().process_frame
		var card: Rect2 = hud._results_overlay.get_global_rect()
		var viewport := get_viewport().get_visible_rect()
		var report: Rect2 = hud._res_thefts.get_global_rect()
		var grid: GridContainer = hud._res_theft_grid
		print(tag," ",locale," ",card," ",report)
		check(hud._res_title_label.text==tr("RESULTS_TITLE_THEFT" if tag=="derrota" else "HOUSE_WIN"),"título de resultado "+locale)
		check(hud._res_thefts.is_visible_in_tree() and card.encloses(report),"informe visible "+locale)
		check(viewport.encloses(card) and viewport.get_center().distance_to(card.get_center())<2.,"tarjeta centrada "+locale)
		check(hud._res_summary_label.get_global_rect().end.y<=report.position.y and
			report.end.y<=hud._res_retry_btn.get_global_rect().position.y,"resumen y acciones sin solaparse "+locale)
		check(absf(card.end.y-hud._res_retry_btn.get_global_rect().end.y-10.)<2.,"margen inferior "+locale)
		for column: Label in grid.get_children():
			var text_value := column.text
			check(not ("LOOT_" in text_value or "THEFT_" in text_value or "ENTRY_" in text_value or "ROOM_" in text_value),"traducción "+locale)
			check(report.encloses(column.get_global_rect()) and column.get_minimum_size().x<=column.size.x,"columna completa "+locale)
		var n := GameState.stolen_entries.size()
		for i in range(3,6):
			check(grid.get_child(i).text.split("\n").size()==n,"una fila por robo "+locale)
		if tag=="derrota":
			check(grid.get_child(3).text.begins_with(tr("LOOT_BICI")) and grid.get_child(4).text.begins_with(tr("ROOM_PATIO")) and
				grid.get_child(5).text.begins_with(tr("ENTRY_LATERAL")),"distinguir el patio del acceso "+locale)
		var folder := OS.get_environment("ANE_THEFT_CAPTURE")
		if not folder.is_empty() and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			var file := folder.path_join("%s-%s.png"%[tag,locale])
			check(get_viewport().get_texture().get_image().save_png(file)==OK,"captura "+file)
	TranslationServer.set_locale(old)
	EventBus.locale_changed.emit(old)
