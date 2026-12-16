extends "res://scripts/tests/pause_check.gd"
## Usa los dos dispositivos y el teclado del ensayo de pausa.
var album


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	InputRouter._pad_source = func(): return pads
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	ConfigLoader.game_config.tutorial.enabled = false
	hud = main.get_node("PrototypeHUD")
	book = hud._book
	album = hud._album
	waves = main.get_node("WaveDirector")
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	await frames(8)
	await tap(13,JOY_BUTTON_BACK)
	await tap(13,JOY_BUTTON_Y)
	check(album.is_visible_in_tree() and not book.visible, "álbum desde el inicio")
	await tap(13,JOY_BUTTON_B)
	check(GameState.is_notebook_open and not album.visible and book.album_button.has_focus(),"regresa al botón de figuritas")
	await tap(13,JOY_BUTTON_B)
	check(not GameState.is_notebook_open,"B vuelve al inicio")
	GameState.unlocked_act = 5
	GameState.act = 4
	EventBus.start_game_requested.emit()
	await frames(8)
	GameState.album.unlock("skating")
	await frames()
	check(hud._awards.visible,"aviso durante la partida")
	var points := ProgressionManager.notebook_data().duplicate(true)
	for device: int in [13,9,-1]:
		await _owner(device)
	check(ProgressionManager.notebook_data()==points,"recorrer diez figuritas no gasta puntos")
	await tap(-1,KEY_N)
	await tap(-1,KEY_UP)
	check(book.album_button.has_focus(),"flecha arriba desde las habilidades")
	await tap(-1,KEY_ENTER)
	check(album.visible,"también se accede por foco")
	await _languages()
	await tap(-1,KEY_N)
	check(not GameState.is_notebook_open and not album.visible,"el atajo de pausa cierra ambas páginas")
	GameState.set_phase(GameState.PHASE_CLEANUP)
	GameState.begin_express_cleanup(1,15.)
	GameState.register_cleanup_cleaned()
	await frames(8)
	check(hud._awards._row.is_visible_in_tree() and hud._awards._row.get_child_count()==3,"se ven las figuritas del acto y de la limpieza")
	await tap(9,JOY_BUTTON_BACK)
	await tap(9,JOY_BUTTON_Y)
	check(album.visible and album.cursor==9,"el resultado abre en la última figurita")
	await tap(9,JOY_BUTTON_B)
	await tap(9,JOY_BUTTON_B)
	check(hud._results_overlay.visible,"regresa al resultado")
	EventBus.return_to_menu_requested.emit()
	await frames(9)
	main.queue_free()
	await frames(10)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors!=0))


func _owner(device: int) -> void:
	var key := device<0
	var owner := "maximo" if device==9 else "constantino"
	var other := 13 if device==9 else 9
	var back: int = KEY_ESCAPE if key else JOY_BUTTON_B
	var accept: int = KEY_ENTER if key else JOY_BUTTON_A
	await tap(device, KEY_P if key else JOY_BUTTON_START)
	var left: float = waves._prep_remaining
	check(InputRouter.notebook_owner==owner and book.selected==owner,"se respeta quién pausó")
	await tap(other,JOY_BUTTON_Y)
	check(not album.visible,"otro mando no abre el álbum")
	await tap(device, KEY_F3 if key else JOY_BUTTON_Y)
	check(album.visible and album.cursor==6 and not hud._awards.visible,"última figurita y pausa sin avisos superpuestos")
	check(book.album_button.get_node("Shortcut/ControlGlyphs").icons==(["F3"] if key else ["Y"]),"dibujo del botón del puesto")
	await tap(other,JOY_BUTTON_DPAD_UP)
	await tap(other,JOY_BUTTON_B)
	check(album.visible and album.cursor==6,"el otro puesto no mueve ni cierra la página")
	await tap(device,KEY_DOWN if key else JOY_BUTTON_DPAD_DOWN)
	check(album.cursor==9 and album._buttons[9].has_focus(),"última fila accesible")
	await tap(device,accept)
	check(album.zoomed and album._large.size.x>330.,"amplía la figurita")
	await tap(device,back)
	check(not album.zoomed and album.visible,"sale de la ampliación")
	await tap(device,back)
	check(book.visible and not album.visible and InputRouter.notebook_owner==owner and book.selected==owner,"vuelve a su propia página")
	check(waves._prep_remaining==left,"el reloj no avanza al consultar las figuritas")
	await tap(device,back)
	check(not GameState.is_notebook_open and waves._prep_remaining<left,"reanuda la defensa")


func _languages() -> void:
	var initial := LocalizationManager.active_locale
	for language in LocalizationManager.supported_locales:
		LocalizationManager.set_locale(language)
		await frames()
		for i in GameState.album.IDS.size():
			album._buttons[i].grab_focus()
			await frames(2)
			var id: String = GameState.album.IDS[i]
			check(album.cursor==i and not album._title.text.begins_with("ALBUM_") and not album._tip.text.begins_with("ALBUM_"),language+" "+id)
			check(album._tip.get_combined_minimum_size().y<=101. and album._title.get_combined_minimum_size().x<=427.,language+" sin cortes "+id)
	LocalizationManager.set_locale(initial)
