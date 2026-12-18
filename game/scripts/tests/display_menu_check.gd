extends "res://scripts/tests/pause_check.gd"
## godot --headless --fixed-fps 60 --path game res://scenes/tests/display_menu_check.tscn


func click(item: Control) -> void:
	var pos := item.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	get_viewport().push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		get_viewport().push_input(event,true)
		await frames(2)


func stick_x(direction: float) -> void:
	for value in [direction,0.]:
		var axis := InputEventJoypadMotion.new()
		axis.device = 13
		axis.axis = JOY_AXIS_LEFT_X
		axis.axis_value = value
		Input.parse_input_event(axis)
		Input.flush_buffered_events()
		await frames()


func check_volume(display) -> void:
	var slider: HSlider = display.volume
	var bus := AudioServer.get_bus_index("SFX")
	var master := AudioServer.get_bus_volume_db(0)
	var master_mute := AudioServer.is_bus_mute(0)
	await tap(13,JOY_BUTTON_DPAD_DOWN)
	check(slider.has_focus() and slider.value==100 and display._percent.text=="100%","llegar al volumen con el segundo mando")
	await tap(9,JOY_BUTTON_DPAD_LEFT)
	check(slider.has_focus() and slider.value==95,"bajar el volumen con la cruceta")
	await stick_x(-1.)
	check(slider.value==90,"bajar el volumen con el stick")
	await tap(-1,KEY_RIGHT)
	check(slider.value==95,"subir con teclado")
	await tap(13,JOY_BUTTON_A)
	check(slider.value==0 and AudioServer.is_bus_mute(bus),"A silencia los efectos")
	await tap(-1,KEY_ENTER)
	check(slider.value==95 and not AudioServer.is_bus_mute(bus),"Enter recupera el volumen")
	await click(slider)
	check(slider.value==50 and display._percent.text=="50%","elegir el volumen con el mouse")
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(bus)),.25),"curva del volumen de efectos")
	await click(display._speaker)
	check(slider.value==0,"silenciar desde el altavoz")
	display._unmuted = 100
	display._load_volume()
	check(slider.value==0 and AudioServer.is_bus_mute(bus),"mantener el silencio al reiniciar")
	await click(display._speaker)
	check(slider.value==50,"restaurar desde el altavoz")
	check(AudioServer.get_bus_volume_db(0)==master and AudioServer.is_bus_mute(0)==master_mute,"no alterar el volumen general")
	var cfg := ConfigFile.new()
	check(cfg.load(display.settings_path)==OK and cfg.get_value("localization","locale","")=="es","conservar los demás ajustes")
	slider.set_value_no_signal(0)
	display._load_volume()
	check(slider.value==50 and display._percent.text=="50%","recuperar el volumen guardado")
	await tap(-1,KEY_UP)
	check(display.sizes.any(func(item): return item.has_focus()),"volver al selector de tamaño desde los efectos")
	display.focus_selected()


func _ready() -> void:
	if DisplayServer.get_name()!="headless":
		push_error("Usar --headless para ensayar con una pantalla virtual.")
		get_tree().quit(1)
		return
	await get_tree().process_frame
	GameState.progress_file = ""
	InputRouter._pad_source = func(): return pads
	var window := get_window()
	window.size = Vector2i(1600,900)
	var main := preload("res://scenes/main.tscn").instantiate()
	hud = main.get_node("PrototypeHUD")
	var display = hud._display
	display.settings_path = "user://display_menu_check_%d.cfg"%OS.get_process_id()
	var cfg := ConfigFile.new()
	cfg.set_value("localization","locale","es")
	check(cfg.save(display.settings_path)==OK,"preparar ajustes de prueba")
	check(AudioServer.get_bus_index("SFX") > 0,"el juego registró el bus de efectos")
	add_child(main)
	var button: Button = display.launcher
	await frames(5)
	check(window.size==Vector2i(1600,900) and "1600 × 900" in button.text,"conservar el tamaño de arranque")
	for i in 6:
		await tap(13,JOY_BUTTON_DPAD_DOWN)
	check(button.has_focus(),"llegar a Ajustes con el segundo mando")
	await tap(13,JOY_BUTTON_A)
	check(display.visible and display.sizes[5].has_focus(),"foco en el tamaño actual")
	await check_volume(display)
	await tap(9,JOY_BUTTON_DPAD_LEFT)
	check(display.sizes[4].has_focus(),"recorrer los tamaños con la cruceta")
	await tap(13,JOY_BUTTON_Y)
	await tap(-1,KEY_N)
	check(not hud._slots.visible and not GameState.is_notebook_open,"el selector mantiene el foco")
	await tap(9,JOY_BUTTON_B)
	check(not display.visible and button.has_focus() and window.size==Vector2i(1600,900),"B cancela sin cambiar el tamaño")
	await tap(13,JOY_BUTTON_A)
	await stick_x(-1.)
	await tap(13,JOY_BUTTON_A)
	check(window.size==Vector2i(1366,768) and button.has_focus(),"stick y A seleccionan el tamaño")
	window.size = Vector2i(1600,900)
	await tap(-1,KEY_ENTER)
	await tap(-1,KEY_ESCAPE)
	check(not display.visible and button.has_focus(),"Esc vuelve a Ajustes")
	await tap(-1,KEY_ENTER)
	await tap(-1,KEY_UP)
	await tap(-1,KEY_ENTER)
	check(window.size==Vector2i(1280,720) and button.has_focus(),"aceptar con teclado")
	window.size = Vector2i(1920,1080)
	await frames()
	await click(button)
	check(display.visible,"abrir con el mouse")
	await click(display.sizes[3])
	check(window.size==Vector2i(1280,800) and not display.visible,"elegir una ventana 16:10 con el mouse")

	var locale := TranslationServer.get_locale()
	for dims in [Vector2i(800,450),Vector2i(1024,768),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3440,1440),Vector2i(3840,2160)]:
		window.size = dims
		await frames()
		var bounds := window.get_visible_rect()
		check(bounds.encloses(button.get_global_rect()) and not button.get_global_rect().intersects(hud._menu_new_btn.get_global_rect()),"botón dentro del cuaderno "+str(dims))
		display.open()
		await frames()
		check(bounds.encloses(display.sheet.get_global_rect()),"selector dentro del lienzo "+str(dims))
		check(display.sheet.get_global_rect().encloses(display._audio_row.get_global_rect()),"efectos dentro del selector "+str(dims))
		if dims.x<960:
			await tap(-1,KEY_DOWN)
			check(display.volume.has_focus(),"llegar a los efectos sin tamaños compatibles")
		for i in display.sizes.size():
			var preset: Vector2i = display.PRESETS[i]
			check(display.sizes[i].visible==(preset.x<=dims.x and preset.y<=dims.y),"filtrar "+str(preset)+" en "+str(dims))
		display.close()
	display.open()
	for lang in LocalizationManager.supported_locales:
		TranslationServer.set_locale(lang)
		display.refresh()
		await frames(2)
		check(not display.heading.text.begins_with("MENU_"),"traducción "+lang)
		check(not display.volume.accessibility_name.begins_with("MENU_"),"efectos traducidos "+lang)
		var caption := tr("MENU_SETTINGS")+" · "+tr("MENU_FULLSCREEN")
		check(button.get_theme_font("font").get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<button.size.x-92.,"ajustes en pantalla completa "+lang)
		for btn: Button in [button,display.fullscreen]:
			var width := btn.get_theme_font("font").get_string_size(btn.text,HORIZONTAL_ALIGNMENT_LEFT,-1,btn.get_theme_font_size("font_size")).x
			check(width<btn.size.x-92.,"texto e ícono separados "+lang+" "+btn.name)
	TranslationServer.set_locale(locale)
	await tap(-1,KEY_F11)
	check(not display.visible and button.has_focus(),"atajo F11 en el selector")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(display.settings_path))
	main.queue_free()
	await frames(8)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors!=0))
