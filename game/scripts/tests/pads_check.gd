extends Node
## Integración 2P. Sólo se simula la lista de dispositivos y sus eventos.
## El recorrido usa los sticks, las colisiones, los tiempos y las interacciones del juego.
const PADS: Array[int] = [9,13]
const ONE_PAD: Array[int] = [13]
const NO_PADS: Array[int] = []
var players: Array[BaseCharacter] = []
var hud
var director
var errors := 0
var steps := 0
var captures := OS.get_environment("ANE_PAD_SHOTS")


func check(ok: bool, note: String) -> void:
	if not ok:
		errors += 1
		print("FAIL ",note)


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func button(p: int, code: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = PADS[p]
	e.button_index = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tap(p: int, code: JoyButton, wait := 4) -> void:
	button(p,code,true)
	await frames(4)
	button(p,code,false)
	await frames(wait)


func axis(p: int, code: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = PADS[p]
	e.axis = code
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func stick(p: int, direction: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	var right := camera.global_basis.x
	var back := camera.global_basis.z
	back.y = 0.
	axis(p,JOY_AXIS_LEFT_X, direction.dot(right))
	axis(p,JOY_AXIS_LEFT_Y, direction.dot(back.normalized()))


func walk(p: int, x: float, z: float) -> void:
	var twin := players[p]
	var target := Vector3(x,0,z)
	for i in 222:
		var offset := target - twin.global_position
		offset.y = 0.
		if offset.length() < .14:
			break
		stick(p,offset.normalized()*clampf(offset.length()*1.18,.35,1.))
		await frames(2)
	stick(p,Vector3.ZERO)
	await frames(9)
	check(twin.global_position.distance_to(target)<.36,"P%d destino %s posición %s" % [p+1,target,twin.global_position])


func step(id: String, p: int, key: String) -> void:
	await frames(3)
	steps += 1
	var description: String = hud.tutorial_desc_label.text
	var item := players[p]._find_nearest_interactable()
	print("%02d %s P%d %s | %s | %s" % [steps,GameState.tutorial_action,p+1,key,description,item.get_parent().name if item else "-"])
	check(GameState.tutorial_step_index==steps and GameState.tutorial_action==id, "paso "+id)
	check(hud.tutorial_panel.is_visible_in_tree() and ("["+key+"]") in description,"botón "+key+" en "+id)
	for i in 2:
		var chip: Label = hud._guide_chips[i]
		var eligible := i==p or id not in ["plan","lure","door_barricade"]
		check(chip.is_visible_in_tree()==eligible,"visibilidad P%d en %s" % [i+1,id])
		if eligible:
			check(chip.text=="P%d   %s" % [i+1,key], "tecla P%d en %s" % [i+1,id])
			var icon := "Up" if id=="call" else ("Right" if id=="start_wave" else key)
			check(chip.get_node("ControlGlyphs").icons == [icon],"dibujo P%d en %s" % [i+1,id])
			check(icon in hud.tutorial_desc_label.get_node("ControlGlyphs").icons,"dibujo en "+id)
	if not captures.is_empty():
		await frames(63)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(captures+"/%02d-%s.png" % [steps,id])


func check_menu() -> void:
	var viewport := get_viewport()
	if not captures.is_empty():
		await frames(95)
	check(hud._menu_controls.is_visible_in_tree(),"ayuda en el menú")
	check(hud._menu_controls.get_node("ControlGlyphs").icons == ["A","B"],"iconos de aceptar y volver")
	axis(1,JOY_AXIS_LEFT_Y,1.)
	await frames(5)
	axis(1,JOY_AXIS_LEFT_Y,0.)
	await frames(5)
	check(viewport.gui_get_focus_owner()==hud._menu_notebook_btn,"stick del segundo mando antes de elegir modo")
	await tap(1,JOY_BUTTON_A)
	check(GameState.is_notebook_open,"abrir con A desde el segundo mando")
	if not GameState.is_notebook_open:
		get_tree().quit(1)
		return
	if not captures.is_empty():
		await frames(105)
	await tap(0,JOY_BUTTON_DPAD_RIGHT)
	await tap(1,JOY_BUTTON_A)
	check(hud._nb_selected_char=="constantino","elegir a Constantino")
	if not captures.is_empty():
		await frames(90)
	await tap(1,JOY_BUTTON_DPAD_RIGHT)
	await tap(0,JOY_BUTTON_A)
	check(hud._nb_selected_char=="tiimo" and not hud._book._jump.visible,"página de Tiimo")
	if not captures.is_empty():
		await frames(90)
	await tap(1,JOY_BUTTON_B)
	check(not GameState.is_notebook_open and viewport.gui_get_focus_owner()==hud._menu_notebook_btn,"B vuelve al cuaderno en el inicio")
	await tap(0,JOY_BUTTON_B)
	check(viewport.gui_get_focus_owner()==hud._menu_play_btn,"B vuelve a jugar sin arrancar el acto")


func keyboard(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames(4)


func check_devices() -> void:
	var p1 = hud._guide_chips[0].get_node("ControlGlyphs")
	var p2 = hud._guide_chips[1].get_node("ControlGlyphs")
	InputRouter._pad_source = func(): return ONE_PAD
	InputRouter._on_pad_changed(9,false)
	await frames(4)
	check(p1.icons==["WASD"] and p2.icons==["LS"],"un mando corresponde a P2")
	InputRouter._pad_source = func(): return NO_PADS
	InputRouter._on_pad_changed(13,false)
	await frames(4)
	check(p1.icons==["WASD"] and p2.icons==["↑↓←→"],"teclado compartido")
	InputRouter._pad_source = func(): return PADS
	InputRouter._on_pad_changed(9,true)
	InputRouter._on_pad_changed(13,true)
	await frames(4)
	check(p1.icons==["LS"] and p2.icons==["LS"],"recuperar ambos mandos")


func check_shop() -> void:
	# Partida aislada, sin escritura de campaña. Probamos el gasto y los bloqueos.
	var prog := ProgressionManager
	prog.grant_milestone_point("maximo",10)
	await keyboard(KEY_DOWN)
	await keyboard(KEY_ENTER)
	check(GameState.is_notebook_open and hud._nb_selected_char=="maximo","Enter abre la ficha de Máximo")
	check(hud._menu_controls.get_node("ControlGlyphs").icons == ["Enter","Esc"],"teclas en el pie")
	await tap(1,JOY_BUTTON_DPAD_DOWN)
	await tap(0,JOY_BUTTON_A)
	check(prog.get_attribute_level("maximo","ingenio")==1,"comprar un atributo con A")
	await tap(1,JOY_BUTTON_DPAD_DOWN)
	await tap(1,JOY_BUTTON_DPAD_DOWN)
	await tap(0,JOY_BUTTON_A)
	check(prog.get_branch_tier("maximo","a")==1,"elegir una rama")
	for i in 2:
		check(get_viewport().gui_get_focus_owner()==hud._nb_char_buttons["maximo"],"recuperar el foco tras la compra")
		await tap(1,JOY_BUTTON_DPAD_DOWN)
		await tap(1,JOY_BUTTON_DPAD_DOWN)
		await tap(1,JOY_BUTTON_DPAD_DOWN)
		await tap(1,JOY_BUTTON_A)
	check(prog.get_branch_tier("maximo","a")==3 and prog.is_branch_tier3_locked("maximo","b"),"maestría excluyente")
	check(prog.get_spent_points("maximo")==7,"siete puntos gastados sin doble cobro")
	await keyboard(KEY_ESCAPE)
	check(not GameState.is_notebook_open and get_viewport().gui_get_focus_owner()==hud._menu_notebook_btn,"Esc vuelve a la opción anterior")
	print("COMPRAS ERRORES ",errors)
	get_tree().quit(errors)


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	GameState.unlocked_act = 1
	ConfigLoader.game_config["tutorial"]["enabled"] = true
	InputRouter._pad_source = func(): return PADS
	InputRouter.set_coop_mode("1p")
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	hud = main.get_node("PrototypeHUD")
	director = main.get_node("WaveDirector")
	players.assign([main.get_node("Characters/Maximo"),main.get_node("Characters/Constantino")])
	await frames(6)
	await check_menu()
	if OS.get_environment("ANE_CHECK_SHOP") == "1":
		await check_shop()
		return
	for i in 3:
		await tap(0,JOY_BUTTON_DPAD_DOWN)
	check(get_viewport().gui_get_focus_owner()==hud._menu_mode_btn, "modo local desde la cruceta")
	await tap(0,JOY_BUTTON_A)
	for i in 3:
		await tap(0,JOY_BUTTON_DPAD_UP)
	check(InputRouter.pad_for("maximo")==9 and InputRouter.pad_for("constantino")==13, "asignación de mandos")
	await tap(0,JOY_BUTTON_A,15)
	check(GameState.in_prologue, "A en el menú")
	if not GameState.in_prologue:
		get_tree().quit(1)
		return
	for i in 6:
		await tap(i%2,JOY_BUTTON_A,15)
	check(GameState.phase==GameState.PHASE_PREP, "seis viñetas")
	check(not players[0].is_busy and not players[1].is_busy, "la última viñeta no consume A en el living")
	if captures.is_empty():
		await check_devices()
	await step("move",0,"LS")
	var start := [players[0].global_position, players[1].global_position]
	stick(0,Vector3.LEFT)
	stick(1,Vector3.RIGHT)
	await frames(7)
	stick(0,Vector3.ZERO)
	stick(1,Vector3.ZERO)
	await frames(12)
	check(players[0].global_position.x<start[0].x-.08 and players[1].global_position.x>start[1].x+.08,"palancas simultáneas")
	start[1] = players[1].global_position
	await walk(0,-5.25,.65)
	check(players[1].global_position.distance_to(start[1])<.1, "P1 no mueve P2")
	await step("sneak",1,"B")
	button(1,JOY_BUTTON_B,true)
	await walk(1,1.5,.35)
	button(1,JOY_BUTTON_B,false)
	await step("light",1,"RT")
	var light: bool = players[0].is_flashlight_on
	axis(1,JOY_AXIS_TRIGGER_RIGHT,1.)
	await frames(5)
	axis(1,JOY_AXIS_TRIGGER_RIGHT,0.)
	check(players[0].is_flashlight_on==light, "RT independiente")
	# Segunda pasada: intercambiar las tareas compartidas sin cambiar la identidad de los mandos.
	var west := int(OS.get_environment("ANE_SWAP")=="1")
	var east := 1-west
	if west == 1:
		await walk(1,-5.35,.62)
		await walk(0,1.53,.35)
	await walk(west,-6.07,1.)
	await walk(west,-6.08,2.92)
	await step("container",west,"A")
	await tap(west,JOY_BUTTON_A,75)
	await walk(east,2.58,-.04)
	await step("chair",east,"A")
	await tap(east,JOY_BUTTON_A,90)
	check(players[east].is_carrying_chair,"levanta la silla")
	await tap(east,JOY_BUTTON_A,10)
	check(players[east].is_carrying_chair and not players[east].is_busy, "A lejos de la entrada conserva la silla")
	await walk(east,2.45,-2.84)
	await walk(east,-4.45,-3.18)
	await walk(east,-4.5,-4.96)
	await step("door_barricade",east,"A")
	await tap(east,JOY_BUTTON_A,108)
	await walk(east,-3.6,-2.24)
	await walk(east,2.47,-2.24)
	await walk(east,2.47,-4.78)
	await step("peek",east,"LT")
	axis(east,JOY_AXIS_TRIGGER_LEFT,.96)
	await frames(15)
	axis(east,JOY_AXIS_TRIGGER_LEFT,0.)
	await walk(east,2.5,-3.05)
	await step("cycle",east,"X")
	await tap(east,JOY_BUTTON_X)
	await step("trap_placed",east,"A")
	await tap(east,JOY_BUTTON_A,140)
	check(director._traps_container.get_child_count()==1 and players[east].pocket_items.is_empty(),"trampa del jugador junto a la ventana sin interrupción")
	await step("plan",0,"Y")
	await tap(0,JOY_BUTTON_Y,168)
	await step("lure",1,"Y")
	await tap(1,JOY_BUTTON_Y)
	await step("comic",east,"RB")
	await tap(east,JOY_BUTTON_RIGHT_SHOULDER,48)
	await walk(west,-6.12,1.46)
	await walk(west,-5.31,1.49)
	await step("hide_enter",west,"A")
	await tap(west,JOY_BUTTON_A,150)
	check(players[west].is_hidden,"entrada al sillón")
	await tap(west,JOY_BUTTON_A,150)
	check(not players[west].is_hidden,"salida del sillón")
	await walk(west,-5.94,-.54)
	await step("radio_decoy",west,"A")
	await tap(west,JOY_BUTTON_A,90)
	await walk(west,-5.85,-3.82)
	await step("backpack",west,"A")
	await tap(west,JOY_BUTTON_A,110)
	await walk(east,1.57,1.11)
	await step("bond",east,"A")
	await tap(east,JOY_BUTTON_A,57)
	check(GameState.tiimo_bond_points>0 and GameState.tiimo_bond_level==0,"primera galletita")
	await tap(east,JOY_BUTTON_A,70)
	await step("call",east,tr("DPAD_UP"))
	await tap(east,JOY_BUTTON_DPAD_UP,40)
	check(main.get_node("Tiimo")._caller==players[east],"Tiimo sigue al jugador que lo llama")
	await step("book",west,"View")
	button(west,JOY_BUTTON_BACK,true)
	button(east,JOY_BUTTON_BACK,true)
	await frames(5)
	button(east,JOY_BUTTON_BACK,false)
	button(west,JOY_BUTTON_BACK,false)
	await frames(10)
	check(GameState.is_notebook_open, "View simultáneo abre el cuaderno una sola vez")
	if not captures.is_empty():
		await frames(70)
	await tap(west,JOY_BUTTON_BACK if west==0 else JOY_BUTTON_B,72)
	await step("start_wave",east,tr("DPAD_RIGHT"))
	check(director._prep_remaining < director._prep_duration,"reloj al terminar la guía")
	await tap(east,JOY_BUTTON_DPAD_RIGHT)
	check(GameState.tutorial_completed_once and GameState.phase==GameState.PHASE_SIEGE and director._spawned_count==1,"primer ladrón")
	if not captures.is_empty():
		await frames(165)
	print("PASOS ",steps," ERRORES ",errors)
	get_tree().quit(errors)
