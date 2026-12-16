extends Node
## godot --headless --path game --fixed-fps 60 res://scenes/tests/battery_event_check.tscn
const AT := Vector3(2., 0., 20.)
var checks := 0
var errors := 0
var alerts := 0
var samples := 0
var contacts := 0
var biggest_gap := 0.
var dog: TiimoDog
var hud: Control
var remote: InteractiveBattery


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ", label)


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	InputRouter.joypad_deadzone = 2.
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.get_node("WaveDirector").set_process(false)
	GameState.act = 3
	GameState.unlocked_act = 3
	EventBus.start_game_requested.emit()
	await frames(10)
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	dog = main.get_node("Tiimo")
	hud = main.get_node("PrototypeHUD/DesignLayer")
	remote = main.find_child("BatteryInteractable", true, false)
	var street = get_tree().get_first_node_in_group("neighborhood")
	GameState.set_phase(GameState.PHASE_SIEGE)
	GameState.tiimo_bond_level = 2
	m.global_position = AT
	c.global_position = AT + Vector3.RIGHT * 2.
	c._set_flashlight_enabled(false)
	EventBus.onomatopoeia_requested.connect(func(key: String, _at: Vector3, _color: Color):
		if key == "ONOM_CELLS_LOW": alerts += 1)
	m.battery_level = m._battery_low_threshold + .08
	m._set_flashlight_enabled(true)
	await frames(20)
	check(alerts == 1, "aviso al cruzar el umbral sin repetir")
	check(hud._map.battery_room("maximo") == "living" and hud._map.battery_room("constantino").is_empty(), "dos puestos independientes")
	check(tr("ROOM_LIVING") in hud._twin_status(m, "maximo"), "la tarjeta identifica dónde ir")
	check(hud._tips.maximo.id == "courier" and hud._tips.maximo.label.visible, "pista para el dueño de la linterna")
	var charge := m.battery_level
	var phase := m._low_cycle
	var power := m.flashlight_spot.light_energy
	GameState.set_notebook_open(true)
	await frames(21)
	check(m.battery_level == charge and m._low_cycle == phase and m.flashlight_spot.light_energy == power, "pausa de carga y parpadeo")
	GameState.set_notebook_open(false)
	m._set_flashlight_enabled(false)
	await frames(9)
	check(m._low_cycle == phase and m.battery_level == charge, "la linterna guardada tampoco avanza")
	m._set_flashlight_enabled(true)
	var lowest := INF
	var highest := 0.
	for i in 95:
		await frames(1)
		lowest = minf(lowest, m.flashlight_spot.light_energy)
		highest = maxf(highest, m.flashlight_spot.light_energy)
	check(alerts == 1 and lowest > 0. and lowest < .8 * highest and highest <= m._base_flashlight_energy, "el bajón es local y no corta la luz")
	m.restore_battery(65.)
	await frames(12)
	check(m._low_cycle == 0. and hud._map.battery_room("maximo").is_empty(), "la recarga limpia los avisos")
	m.battery_level = 39.
	remote._uses_remaining = 1
	check(remote.reserve_for(dog) and not remote.has_charge(), "última reserva")
	check(not street._low_cells() and m.battery_level == 39., "el evento no quita luz si la última recarga ya salió")
	remote.release_for(dog)
	check(street._low_cells() and m.battery_level == 12., "al devolverla puede ocurrir la sorpresa")
	remote.reset_interactable()
	m._set_flashlight_enabled(false)
	InputRouter.toggle_tiimo("maximo")
	for twin: BaseCharacter in [m, c]:
		await _handoff(twin)
	check(not remote.has_charge(), "las dos entregas agotan el control")
	InputRouter.release_tiimo()
	EventBus.return_to_menu_requested.emit()
	await frames(10)
	main.queue_free()
	await frames(10)
	print("CHECKS ", checks, " ERRORS ", errors)
	get_tree().quit(1 if errors else 0)


func _sample(actor: BaseCharacter) -> void:
	var overlay := actor._retarget_animator.overlay
	if not actor._cell_pouch or not overlay.contacts.has("Right") or overlay.contacts.Right.weight < .96:
		return
	var ph = overlay.hands.Right.physics
	samples += 1
	biggest_gap = maxf(biggest_gap, ph.gap)
	if ph.touching > 0 and ph.gap < .004 and ph.depth < .003:
		contacts += 1


func _handoff(actor: BaseCharacter) -> void:
	var name_id := actor.character_id
	actor.battery_level = 0.
	dog.global_position = remote.global_position + Vector3.BACK * .65
	dog.visual_root.rotation.y = 0.
	dog.velocity = Vector3.ZERO
	await frames(7)
	check(tr("DOG_CELL_TAKE") in hud._dog_bar.text, "acción del control " + name_id)
	dog.play.use()
	await frames(27)
	check("%" in hud._dog_bar.text, "progreso al retirar")
	await frames(54)
	check(tr("CHAR_"+name_id.to_upper()) in hud._dog_bar.text and "→" in hud._dog_bar.text, "aviso de transporte hacia " + name_id)
	dog.global_position = actor.global_position + Vector3.BACK * .72
	dog.visual_root.rotation.y = 0.
	dog.velocity = Vector3.ZERO
	await frames(8)
	check(tr("DOG_CELL_GIVE") in hud._dog_bar.text, "acción de entrega " + name_id)
	contacts = 0
	samples = 0
	biggest_gap = 0.
	var sample := _sample.bind(actor)
	actor._retarget_animator.overlay.modification_processed.connect(sample)
	dog.play.use()
	await frames(24)
	check(actor.is_busy and not actor.is_flashlight_on and actor.battery_level == 0., "se agacha antes de recargar")
	await frames(78)
	actor._retarget_animator.overlay.modification_processed.disconnect(sample)
	print("Asa ", name_id, " ", contacts, "/", samples, " distancia máxima ", biggest_gap)
	check(samples > 20 and contacts >= .90 * samples, "dedos en el asa " + name_id)
	check(not actor.is_busy and not actor.is_flashlight_on and actor.battery_level == remote._restore_amount, "la entrega respeta la linterna apagada")
