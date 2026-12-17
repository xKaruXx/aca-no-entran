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
	add_child(main)
	hud = main.get_node("PrototypeHUD")
	var display = hud._display
	var button: Button = display.launcher
	await frames(5)
	check(window.size==Vector2i(1600,900) and "1600 × 900" in button.text,"conservar el tamaño de arranque")
	for i in 6:
		await tap(13,JOY_BUTTON_DPAD_DOWN)
	check(button.has_focus(),"llegar a Pantalla con el segundo mando")
	await tap(13,JOY_BUTTON_A)
	check(display.visible and display.sizes[5].has_focus(),"foco en el tamaño actual")
	await tap(9,JOY_BUTTON_DPAD_LEFT)
	check(display.sizes[4].has_focus(),"recorrer los tamaños con la cruceta")
	await tap(13,JOY_BUTTON_Y)
	await tap(-1,KEY_N)
	check(not hud._slots.visible and not GameState.is_notebook_open,"el selector mantiene el foco")
	await tap(9,JOY_BUTTON_B)
	check(not display.visible and button.has_focus() and window.size==Vector2i(1600,900),"B cancela sin cambiar el tamaño")
	await tap(13,JOY_BUTTON_A)
	for value in [-1.,0.]:
		var axis := InputEventJoypadMotion.new()
		axis.device = 13
		axis.axis = JOY_AXIS_LEFT_X
		axis.axis_value = value
		Input.parse_input_event(axis)
		Input.flush_buffered_events()
		await frames()
	await tap(13,JOY_BUTTON_A)
	check(window.size==Vector2i(1366,768) and button.has_focus(),"stick y A seleccionan el tamaño")
	window.size = Vector2i(1600,900)
	await tap(-1,KEY_ENTER)
	await tap(-1,KEY_ESCAPE)
	check(not display.visible and button.has_focus(),"Esc vuelve a Pantalla")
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
	for dims in [Vector2i(1024,768),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3440,1440),Vector2i(3840,2160)]:
		window.size = dims
		await frames()
		var bounds := window.get_visible_rect()
		check(bounds.encloses(button.get_global_rect()) and not button.get_global_rect().intersects(hud._menu_new_btn.get_global_rect()),"botón dentro del cuaderno "+str(dims))
		display.open()
		await frames()
		check(bounds.encloses(display.sheet.get_global_rect()),"selector dentro del lienzo "+str(dims))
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
		for btn: Button in [button,display.fullscreen]:
			var width := btn.get_theme_font("font").get_string_size(btn.text,HORIZONTAL_ALIGNMENT_LEFT,-1,btn.get_theme_font_size("font_size")).x
			check(width<btn.size.x-92.,"texto e ícono separados "+lang+" "+btn.name)
	TranslationServer.set_locale(locale)
	await tap(-1,KEY_F11)
	check(not display.visible and button.has_focus(),"atajo F11 en el selector")
	main.queue_free()
	await frames(8)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors!=0))
