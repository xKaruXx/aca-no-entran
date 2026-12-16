extends Node
## godot --headless --path game --fixed-fps 60 res://scenes/tests/tiimo_signals_check.tscn
const AT := Vector3(2,0,20)
const TwinNote := preload("res://scripts/ui/twin_note.gd")
var pads: Array[int] = []
var driver := preload("res://scripts/tests/live_defender.gd").new()
var note: TwinNote
var dog: TiimoDog
var maxi: BaseCharacter
var tino: BaseCharacter
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",InputRouter.coop_mode," ",label," / ",note.title.text," / ",note.prompt.text)


func frames(count := 3) -> void:
	for i in count:
		await get_tree().physics_frame


func tap(player: int, button: JoyButton) -> void:
	driver._tap(player,button)
	await frames()
	driver.release()
	await frames()


func glyph(key: String, right := false) -> bool:
	var art := note.prompt.get_node("ControlGlyphs")
	var end := note.countdown.position.x if note.countdown.visible else note.size.x
	check(note.title.position.x+note.title.get_minimum_size().x<=end,"título separado del reloj")
	check(note.prompt.position.y+art.paragraph.get_size().y<=note.size.y-4,"glifo y texto dentro de la hoja")
	return note.is_visible_in_tree() and art.visible and art.icons==[key] and (note.position.x>note.get_parent().size.x*.5)==right


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter._pad_source = func(): return pads
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	note = main.get_node("PrototypeHUD/DesignLayer/TwinNote")
	dog = main.get_node("Tiimo")
	maxi = main.get_node("Characters/Maximo")
	tino = main.get_node("Characters/Constantino")
	driver.setup(main,[maxi,tino],true)
	var director := main.get_node("WaveDirector")
	director.set_process(false)
	for solo: bool in [true,false]:
		driver.solo = solo
		InputRouter.set_coop_mode(InputRouter.MODE_1P if solo else InputRouter.MODE_2P_LOCAL)
		InputRouter.set_active_character("maximo")
		GameState.act = 5
		GameState.unlocked_act = 5
		EventBus.start_game_requested.emit()
		await frames(12)
		InputRouter.set_partner_mode(InputRouter.PARTNER_STAY)
		GameState.tiimo_bond_level = 2
		await trail(director)
		await rescue()
		EventBus.return_to_menu_requested.emit()
		await frames(8)
		check(not note.visible,"el menú limpia la nota")
	main.queue_free()
	await frames(5)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func trail(director: Node) -> void:
	pads.clear()
	check(director.place_pocket_trap("red",AT,"maximo"),"red de Máximo")
	var net: TrapBase = director._traps_container.get_child(0)
	net.notice_chance = 0.
	dog.global_position = AT+Vector3.BACK*1.6
	dog.velocity = Vector3.ZERO
	tino.global_position = AT+Vector3.RIGHT*3.
	var thief: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	director._enemies_container.add_child(thief)
	thief.global_position = AT+Vector3.LEFT*3.8
	thief.setup_route(Vector3.ZERO,[],Vector3.ZERO,1.)
	thief.visual_root.rotation.y = PI*.5
	thief.flashlight_remaining = 0.
	thief.house = director.house
	thief.loot = director.house.items[0]
	GameState.set_phase(GameState.PHASE_SIEGE)
	await frames(5)
	check(glyph("Tab" if driver.solo else "I",not driver.solo) and note.countdown.text=="4 s","primer paso en teclado")
	pads.append(9)
	if driver.solo:
		await frames()
		check(glyph("LB"),"cambiar de hermano antes de usar Chamuyo")
		await tap(0,JOY_BUTTON_LEFT_SHOULDER)
	else:
		pads.append(13)
		driver._tap(0,JOY_BUTTON_LEFT_SHOULDER)
		await frames()
		check(not note.visible,"el mapa tiene prioridad")
		driver.release()
		await frames()
	check(glyph("Y",not driver.solo) and is_equal_approx(note.time_left,dog._scent_left/4.),"tiempo real y mando de Constantino")
	pads.clear()
	await frames()
	check(glyph("Q" if driver.solo else "I",not driver.solo),"teclado de Constantino")
	pads.append(9)
	if not driver.solo:
		pads.append(13)
	await tap(0 if driver.solo else 1,JOY_BUTTON_Y)
	check(dog._chamuyo_frame>=0 and note.countdown.text=="6 s" and note.prompt.text==tr("TEAM_NET") and not note.prompt.get_node("ControlGlyphs").visible,"el señuelo aceptado quita el botón")
	net.queue_free()
	thief.queue_free()
	await frames()
	check(not note.countdown.visible,"sin red no queda reloj")


func rescue() -> void:
	var helper := maxi if driver.solo else tino
	var captive := tino if driver.solo else maxi
	helper.global_position = AT+Vector3.BACK*3.
	dog.global_position = AT+Vector3.LEFT*.5
	dog.velocity = Vector3.ZERO
	captive.set_captured(AT+Vector3.RIGHT*.12,28.)
	await frames()
	check(not note.visible,"sin pedir un rescate a distancia ni cambiar al cautivo")
	GameState.tiimo_bond_level = 1
	helper.global_position = AT
	await frames()
	check(not note.visible,"sin ofrecer cobertura con vínculo insuficiente")
	GameState.tiimo_bond_level = 2
	await frames()
	check(glyph("Up",not driver.solo),"llamada del hermano libre")
	GameState.set_notebook_open(true)
	await frames()
	check(not note.visible,"pausa del cuaderno")
	GameState.set_notebook_open(false)
	GameState.tutorial_active = true
	await frames()
	check(not note.visible,"el tutorial tiene prioridad")
	GameState.tutorial_active = false
	pads.clear()
	await frames()
	check(glyph("V",not driver.solo),"llamada de teclado compartida")
	pads.append(9)
	if not driver.solo:
		pads.append(13)
	await tap(0 if driver.solo else 1,JOY_BUTTON_DPAD_UP)
	check(note.visible and note.prompt.text==tr("TEAM_ON_WAY"),"sin pedir otra vez mientras llega Tiimo")
	await frames(24)
	check(glyph("A",not driver.solo) and note.countdown.text=="5 s" and dog._caller==helper,"apoyo al jugador correcto")
	pads.clear()
	await frames()
	check(glyph("E" if driver.solo else "L",not driver.solo),"tecla de rescate del hermano libre")
	var action := "interact" if driver.solo else "p2_interact"
	Input.action_press(action)
	await frames()
	Input.action_release(action)
	check(helper._rescue_target==captive and not note.visible,"sin pedir doble interacción al desatar")
