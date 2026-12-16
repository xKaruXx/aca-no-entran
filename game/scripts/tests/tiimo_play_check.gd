extends Node
## Dos dispositivos virtuales. Las órdenes pasan por Input, la cámara y los cuerpos reales.
const PADS: Array[int] = [9,13]
const State := ThiefNovato.State
var errors := 0
var checks := 0
var main: Node
var dog: TiimoDog
var maxi: BaseCharacter
var tino: BaseCharacter
var rig
var director


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func press(i: int, code: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = PADS[i]
	e.button_index = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tap(i: int, code: JoyButton) -> void:
	press(i,code,true)
	await frames(3)
	press(i,code,false)
	await frames(3)


func axis(i: int, code: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = PADS[i]
	e.axis = code
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func keyboard(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames(3)


func shot(file: String) -> void:
	if DisplayServer.get_name()!="headless" and not OS.get_environment("ANE_DEMO").is_empty():
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.save_png(OS.get_environment("ANE_DEMO").path_join(file+".png"))


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	var saved := ConfigFile.new()
	saved.set_value("campaign","unlocked",6)
	saved.set_value("campaign","tutorial_enabled",false)
	GameState._restore_campaign(saved)
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	InputRouter._pad_source = func(): return PADS
	InputRouter.set_coop_mode("1p")
	director = main.get_node("WaveDirector")
	director.set_process(false)
	rig = main.get_node("CameraRig")
	maxi = main.get_node("Characters/Maximo")
	tino = main.get_node("Characters/Constantino")
	dog = main.get_node("Tiimo")
	GameState.set_difficulty("banda_del_barrio")
	GameState.act = 6
	EventBus.start_game_requested.emit()
	await frames(15)
	await controls()
	await stairs()
	await skills()
	EventBus.restart_act_requested.emit()
	await frames(6)
	check(InputRouter.tiimo_owner.is_empty() and not dog.play.has_radio() and dog.play._slick==null,"reinicio sin mando ni objetos residuales")
	# El reinicio vuelve a arrancar la lluvia del acto 6. Cerrar la escena
	# antes de apagar el servidor de audio.
	EventBus.return_to_menu_requested.emit()
	await frames(12)
	main.queue_free()
	await frames(12)
	check(not is_instance_valid(dog), "se libera Tiimo al salir de la partida")
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors!=0))


func controls() -> void:
	var mode := InputRouter.partner_mode
	GameState.tiimo_bond_level = 1
	await tap(0,JOY_BUTTON_DPAD_DOWN)
	check(not dog.play.active(),"requiere vínculo dos")
	GameState.tiimo_bond_level = 2
	var here := maxi.global_position
	maxi.global_position = Vector3(-72.,0,2.)
	dog._has_move_target = false
	dog._on_tiimo_command_requested("maximo")
	check(not dog._has_move_target,"llamarlo al sótano no elude el vínculo")
	maxi.global_position = here
	await keyboard(KEY_3)
	check(dog.play.active() and not maxi.is_controlled and not tino.is_controlled,"3 cede el único puesto")
	check(rig._compute_desired_focus()==dog.global_position,"cámara de Tiimo")
	await tap(0,JOY_BUTTON_DPAD_DOWN)
	check(not dog.play.active() and maxi.is_controlled,"volver al mismo hermano")
	check(mode==InputRouter.partner_mode,"la cruceta no cambia seguir/esperar")
	InputRouter.set_coop_mode("2p_local")
	await keyboard(KEY_0)
	check(InputRouter.tiimo_owner=="constantino","0 en teclado compartido")
	await keyboard(KEY_0)
	await tap(1,JOY_BUTTON_DPAD_DOWN)
	await tap(0,JOY_BUTTON_DPAD_DOWN)
	check(maxi.is_controlled and not tino.is_controlled and InputRouter.tiimo_owner=="constantino","P1 no roba el control a P2")
	check(InputRouter.pad_for("tiimo")==13 and InputRouter.uses_pad("tiimo"),"glifos de P2")
	dog.global_position = Vector3(-1.,0,-2.)
	await frames(6)
	var pos := dog.global_position
	var stayed := tino.global_position
	var brother := maxi.global_position
	axis(1,JOY_AXIS_LEFT_X,.9)
	axis(0,JOY_AXIS_LEFT_Y,-.9)
	await frames(24)
	axis(1,JOY_AXIS_LEFT_X,0.)
	axis(0,JOY_AXIS_LEFT_Y,0.)
	check(pos.distance_to(dog.global_position)>.2 and stayed.distance_to(tino.global_position)<.1,"P2 mueve sólo a Tiimo")
	check(brother.distance_to(maxi.global_position)>.1,"P1 conserva el stick")
	await tap(1,JOY_BUTTON_START)
	check(GameState.is_notebook_open and InputRouter.notebook_owner=="constantino","el jugador de Tiimo conserva su cuaderno")
	await tap(1,JOY_BUTTON_B)
	check(dog.play.active() and not GameState.is_notebook_open,"reanudar con Tiimo")
	await tap(1,JOY_BUTTON_DPAD_DOWN)
	check(tino.is_controlled and not dog.play.active(),"devolución en cooperativo")
	await tap(0,JOY_BUTTON_DPAD_DOWN)
	check(InputRouter.tiimo_owner=="maximo","P1 también puede elegirlo")
	dog._on_tiimo_bribed_by_fiambre(dog.global_position,2.)
	check(not dog.play.active() and maxi.is_controlled,"el soborno devuelve el control")
	dog._fiambre_distract_timer = 0.
	GameState.tiimo_bond_level = 3
	await tap(1,JOY_BUTTON_DPAD_DOWN)
	dog._on_tiimo_bribed_by_fiambre(dog.global_position,2.)
	check(dog.play.active(),"mejor amigo resiste al fiambre")


func stairs() -> void:
	tino._branch_a = 3
	dog.global_position = tino.global_position+Vector3.LEFT*.42
	await tap(1,JOY_BUTTON_A)
	check(dog.play.has_radio() and dog.play._carrying,"entrega del walkie")
	var stairs = director.house.stairways.get(0)
	check(stairs!=null,"planta baja")
	if not stairs:
		return
	dog.global_position = stairs.global_position+Vector3.FORWARD*.33
	dog.velocity = Vector3.ZERO
	await tap(1,JOY_BUTTON_A)
	check(dog.play._stairs==stairs,"comienza el tramo")
	await frames(80)
	check(director.house.floor_number(dog.global_position)==1 and rig._split,"P2 cruza de piso sin arrastrar a P1")
	check(rig._focus_for(tino)==dog.global_position,"segunda cámara sigue al perro")
	await shot("TiimoEscalera")
	dog.global_position = Vector3(72,-.01,1.)
	await tap(1,JOY_BUTTON_A)
	check(dog.play.has_radio() and not dog.play._carrying,"radio depositada")
	var target := tino._walkie_target()
	check(target.distance_to(dog.global_position)<.5,"chamuyo desde otra planta")
	dog.global_position = Vector3(-1.,0,-2.)
	await frames(5)
	check(tino._walkie_target()==target,"el señuelo no sigue a Tiimo al soltarlo")


func thief(at: Vector3) -> ThiefNovato:
	var t: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	main.get_node("EnemiesContainer").add_child(t)
	t.set_physics_process(false)
	t.global_position = at
	t.state = State.PATROL
	return t


func skills() -> void:
	GameState.set_phase(GameState.PHASE_SIEGE)
	dog.global_position = Vector3(-1.,0,-2.)
	dog.velocity = Vector3.ZERO
	var intruder := thief(dog.global_position+Vector3.FORWARD*.54)
	dog.visual_root.rotation.y = 0.
	axis(1,JOY_AXIS_TRIGGER_RIGHT,1.)
	await frames(4)
	axis(1,JOY_AXIS_TRIGGER_RIGHT,0.)
	await frames(26)
	check(dog.play.nose_cd>0. and dog.play._scent.size()>0,"olfato dibuja una silueta con piel")
	await shot("TiimoOlfato")
	dog._bark_cd = 0.
	await tap(1,JOY_BUTTON_Y)
	check(dog._bark_cd>0.,"ladrido por Y")
	intruder.state = State.PATROL
	intruder._has_loot = true
	intruder.loot = Node3D.new()
	intruder.add_child(intruder.loot)
	intruder._bag = MeshInstance3D.new()
	intruder.add_child(intruder._bag)
	intruder.global_position = dog.global_position+Vector3.FORWARD*1.2
	dog._scout = 3
	dog._feint_cd = 0.
	await tap(1,JOY_BUTTON_RIGHT_SHOULDER)
	await frames(18)
	check(not intruder._has_loot and dog._grip_left>2. and intruder._toy_reaction=="tiimo","suelta el botín y muerde tres segundos")
	await frames(180)
	check(dog._grip_left==0. and dog.play._scent.is_empty(),"libera y borra el rastro")
	intruder.state = State.PATROL
	await tap(1,JOY_BUTTON_X)
	await frames(31)
	check(intruder.state==State.TRAPPED_SLIP and dog.play._slick!=null,"patita y primer resbalón")
	await shot("TiimoMarca")
	var second := thief(intruder.global_position+Vector3.RIGHT*.29)
	await frames(4)
	check(second.state==State.TRAPPED_SLIP and dog.play._slick!=null,"el segundo deja una película resbaladiza")
	var third := thief(intruder.global_position+Vector3.RIGHT*.17)
	var moral := third.current_moral
	await frames(4)
	check(third.state==State.TRAPPED_SLIP and dog.play._slick==null and third.current_moral==moral,"el tercero consume la huella sin daño adicional")
	var xp := GameState.session_exp
	press(1,JOY_BUTTON_B,true)
	await frames(38)
	press(1,JOY_BUTTON_B,false)
	var awarded := GameState.session_exp
	await frames(12)
	check(awarded>xp and GameState.session_exp==awarded and dog.play._innocent==0.,"carita de santo premia una sola vez")
	EventBus.twin_carry_started.emit("constantino","test")
	check(not dog.play.active(),"devolver el mando al comenzar la captura")
