extends Node
## Godot --headless --path game --fixed-fps 60 res://scenes/tests/interlude_check.tscn
## Con render, ANE_INTERLUDE_CAPTURE indica la carpeta de capturas.
const THIEVES := ["ladron_salame_1","ladron_fuerte_1","ladron_acrobata","ladron_cerebro","ladron_jefe"]
var checks := 0
var errors := 0
var hud


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",label)
		errors += 1


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _ready() -> void:
	await _frames(1)
	GameState.progress_file = ""
	GameState.unlocked_act = 6
	ConfigLoader.game_config.tutorial.enabled = false
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	hud = main.get_node("PrototypeHUD")
	main.get_node("WaveDirector").set_process(false)
	EventBus.start_game_requested.emit()
	await _frames(4)
	GameState.finish_act(false,"HUD_REASON_BOTH_CAPTURED")
	check(hud._results_overlay.visible and hud._interlude.stage==null,"derrota sin viñeta")
	hud._res_retry_btn.pressed.emit()
	for act in range(1,6):
		await _frames(4)
		check(GameState.act==act and GameState.phase==GameState.PHASE_PREP,"preparación %d"%act)
		GameState.finish_act(true,"HUD_REASON_ALL_ROUTED")
		await _frames(6)
		await _panel(act)
		var previous: WeakRef = weakref(hud._interlude.stage)
		hud._res_retry_btn.pressed.emit()
		check(GameState.act==act+1 and not hud._results_overlay.visible,"pasar de acto inmediatamente")
		await _frames(2)
		check(previous.get_ref()==null,"liberar la cámara al avanzar")
	GameState.finish_act(true,"HUD_REASON_ALL_ROUTED")
	check(hud._interlude.stage==null and GameState.in_prologue and is_instance_valid(hud._reunion),"cierre familiar sin intermedio")
	main.queue_free()
	await _frames(4)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func _panel(act: int) -> void:
	var strip = hud._interlude
	var stage = strip.stage
	check(strip.is_visible_in_tree() and not GameState.in_prologue,"viñeta no modal %d"%act)
	check(strip.mouse_filter==Control.MOUSE_FILTER_IGNORE and hud._res_retry_btn.is_visible_in_tree(),"sin capturar controles")
	check(stage.own_world_3d and stage.get_camera_3d()==stage.lens,"cámara aislada")
	check(stage.thief==THIEVES[act-1] and stage.twin==("constantino" if act%2 else "maximo"),"reparto %d"%act)
	var area: Rect2 = strip.get_global_rect()
	check(hud._res_summary_label.get_global_rect().end.y<=area.position.y and
		area.end.y<=hud._res_retry_btn.get_global_rect().position.y,"sin tapar texto ni botones")
	for id in [stage.thief,stage.twin]:
		check(stage.actors[id].scene_file_path.ends_with(id+".glb") and stage.faces[id].face!=null,"modelo y rostro "+id)
	var before: float = stage.last
	hud._res_notebook_btn.pressed.emit()
	await _frames(3)
	check(not strip.is_visible_in_tree() and stage.last==before,"el cuaderno pausa la viñeta")
	hud._on_notebook_toggle_requested()
	await _frames(2)
	check(hud._interlude.stage==stage and stage.last>before,"reanudar sin repetir")
	var old := TranslationServer.get_locale()
	for locale in LocalizationManager.supported_locales:
		TranslationServer.set_locale(locale)
		await _frames(1)
		for i in 2:
			var key := "INTER_%d_%s"%[act,"A" if i==0 else "B"]
			check(stage.lines[i]==tr(key) and tr(key)!=key,"diálogo "+locale+" "+key)
			var width: float = strip._bubble_rect(i).size.x-26.
			var px: int = strip._line_size(tr(key),width)
			var content: Vector2 = strip.font.get_multiline_string_size(tr(key),HORIZONTAL_ALIGNMENT_CENTER,width,px)
			check(content.y<=43. and content.x<=width,"globo completo "+locale+" "+key)
	TranslationServer.set_locale(old)
	await _frames(1)
	for turn in 2:
		var who: String = stage.thief if turn==0 else stage.twin
		var other: String = stage.twin if turn==0 else stage.thief
		var peak := 0.
		var start: float = maxf(stage.last,stage.cues[turn])
		for i in 40:
			strip._process(start+i*.025-stage.last)
			peak = maxf(peak,stage.faces[who].viseme.x)
		check(peak>.18 and stage.faces[other].viseme==Vector4.ZERO,"habla solamente "+who)
		await _capture(act,turn)
	if act==5:
		strip._process(stage.duration-stage.last)
		await _frames(3)
		check(not strip.is_processing() and strip.is_visible_in_tree(),"conserva los globos al terminar")


func _capture(act: int, turn: int) -> void:
	var folder := OS.get_environment("ANE_INTERLUDE_CAPTURE")
	if folder.is_empty() or DisplayServer.get_name()=="headless":
		return
	await _frames(3)
	await RenderingServer.frame_post_draw
	var file := folder.path_join("intermedio-%d-%d.png"%[act,turn])
	check(get_viewport().get_texture().get_image().save_png(file)==OK,"captura "+file)
