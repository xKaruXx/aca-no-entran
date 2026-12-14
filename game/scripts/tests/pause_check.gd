extends Node
## Abre el cuaderno desde una partida. Usa eventos de dispositivos, el foco
## de Godot y el código normal de compra. El perfil de prueba no se guarda.
var pads: Array[int] = [9,13]
var hud
var book
var waves
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label," foco=",get_viewport().gui_get_focus_owner())


func frames(n := 4) -> void:
	for i in n:
		await get_tree().physics_frame


func send(device: int, code: int, down: bool) -> void:
	var event: InputEvent
	if device < 0:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		event = key
	else:
		var button := InputEventJoypadButton.new()
		button.device = device
		button.button_index = code
		button.pressed = down
		event = button
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(device: int, code: int) -> void:
	send(device,code,true)
	await frames()
	send(device,code,false)
	await frames()


func test_owner(index: int, keyboard: bool) -> void:
	var cid := InputRouter.PLAYABLE_IDS[index]
	var other := InputRouter.PLAYABLE_IDS[1-index]
	var device := -1 if keyboard else pads[index]
	var shortcut := KEY_N if index == 0 else KEY_P
	var open: int = shortcut if keyboard else (JOY_BUTTON_BACK if index == 0 else JOY_BUTTON_START)
	var accept: int = KEY_ENTER if keyboard else JOY_BUTTON_A
	var back: int = KEY_ESCAPE if keyboard else JOY_BUTTON_B
	var down: int = KEY_DOWN if keyboard else JOY_BUTTON_DPAD_DOWN
	var up: int = KEY_UP if keyboard else JOY_BUTTON_DPAD_UP
	var right: int = KEY_RIGHT if keyboard else JOY_BUTTON_DPAD_RIGHT
	var note := cid + (" teclado" if keyboard else " mando")
	var prog := ProgressionManager
	var mine := prog.get_spent_points(cid)
	var theirs := prog.get_spent_points(other)
	var dog := prog.get_spent_points("tiimo")
	await tap(device,open)
	check(GameState.is_notebook_open and InputRouter.notebook_owner == cid and book.selected == cid,note+" abre su ficha")
	check(get_viewport().gui_get_focus_owner() == book.tabs[cid] and book.tabs[other].disabled,note+" foco propio")
	check("P%d"%(index+1) in book._title.text and book._shortcut.visible,note+" turno visible")
	var expected := ["N" if index == 0 else "P"] if keyboard else ["Start","View"]
	check(book._shortcut.get_node("ControlGlyphs").icons == expected,note+" iconos")
	var left: float = waves._prep_remaining
	var intruder := pads[1-index]
	for value in [1.,0.]:
		var axis := InputEventJoypadMotion.new()
		axis.device = intruder
		axis.axis = JOY_AXIS_LEFT_Y
		axis.axis_value = value
		Input.parse_input_event(axis)
		Input.flush_buffered_events()
		await frames()
	for code in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_START,JOY_BUTTON_BACK]:
		await tap(intruder,code)
	await tap(-1,KEY_P if index == 0 else KEY_N)
	if not keyboard:
		await tap(-1,KEY_ESCAPE)
	check(GameState.is_notebook_open and book.selected == cid and get_viewport().gui_get_focus_owner()==book.tabs[cid],note+" sin interferencia")
	check(hud._menu_pad != keyboard and waves._prep_remaining == left,note+" conserva controles y pausa")
	await tap(device,down)
	await tap(intruder,JOY_BUTTON_A)
	check(prog.get_spent_points(cid)==mine,note+" otro mando no gasta")
	await tap(device,accept)
	check(prog.get_spent_points(cid)==mine+1,note+" invierte un punto")
	await tap(device,up)
	await tap(device,right)
	await tap(device,accept)
	check(book.selected=="tiimo" and InputRouter.notebook_owner==cid,note+" accede a Tiimo")
	await tap(device,down)
	await tap(device,accept)
	check(prog.get_spent_points("tiimo")==dog+1 and prog.get_spent_points(other)==theirs,note+" invierte en Tiimo sin afectar al hermano")
	await tap(device,back)
	check(not GameState.is_notebook_open and waves._prep_remaining<left,note+" reanuda")


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	InputRouter._pad_source = func(): return pads
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	hud = main.get_node("PrototypeHUD")
	book = hud._book
	waves = main.get_node("WaveDirector")
	ConfigLoader.game_config["tutorial"]["enabled"] = false
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	EventBus.start_game_requested.emit()
	ProgressionManager.restore_notebook({},ProgressionManager.exp_point_thresholds.back(),6)
	await frames(9)
	for keyboard in [false,true]:
		for index in [1,0]:
			await test_owner(index,keyboard)

	send(9,JOY_BUTTON_START,true)
	send(13,JOY_BUTTON_BACK,true)
	await frames()
	send(9,JOY_BUTTON_START,false)
	send(13,JOY_BUTTON_BACK,false)
	check(GameState.is_notebook_open and InputRouter.notebook_owner=="maximo","primera pulsación simultánea gana")
	await tap(9,JOY_BUTTON_START)
	check(not GameState.is_notebook_open,"Start cierra la pausa de P1")
	await tap(13,JOY_BUTTON_BACK)
	check(book.selected=="constantino" and GameState.is_notebook_open,"View de P2")
	pads.erase(13)
	Input.joy_connection_changed.emit(13,false)
	await frames()
	check(not hud._menu_pad and book._shortcut.text=="[P]","mando desconectado permite recuperar la pausa con teclado")
	await tap(-1,KEY_P)
	check(not GameState.is_notebook_open,"recupera la partida")
	await tap(9,JOY_BUTTON_START)
	check(book.selected=="constantino","un solo mando con teclado corresponde a P2")
	await tap(9,JOY_BUTTON_BACK)
	InputRouter.set_coop_mode(InputRouter.MODE_1P)
	await tap(-1,KEY_2)
	await tap(9,JOY_BUTTON_BACK)
	check(GameState.is_notebook_open and book.selected=="constantino" and not book.tabs.maximo.disabled,"1P conserva al gemelo activo y las tres fichas")
	await tap(9,JOY_BUTTON_B)
	await tap(9,JOY_BUTTON_START)
	check(InputRouter.is_tactical_slowmo and not GameState.is_notebook_open,"Start conserva pausa táctica 1P")
	await tap(9,JOY_BUTTON_START)
	check(not InputRouter.is_tactical_slowmo,"sale de pausa táctica 1P")
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)
