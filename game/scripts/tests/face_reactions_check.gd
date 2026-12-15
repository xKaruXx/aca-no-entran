extends Node
## En modo headless, con dos jugadores y los siete modelos de ladrón.
const THIEF := preload("res://scenes/enemies/thief_novato.tscn")
const IDS := ["chorro_novato", "chorro_novato", "chorro_fiambre", "chorro_fuerte",
	"chorro_acrobata", "chorro_cerebro", "chorro_jefe"]
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ", label)
		errors += 1


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.get_node("WaveDirector").set_process(false)
	ConfigLoader.game_config.tutorial.enabled = false
	EventBus.start_game_requested.emit()
	await frames(18)
	InputRouter.set_coop_mode("2p_local")
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	c._trigger_ability_1()
	await frames(12)
	check(c._face.weights[1] > .75 and m._face.weights[1] < .01, "burla individual")
	var speaking := 0.
	for i in 48:
		await frames(1)
		speaking = maxf(speaking, c._face.viseme.x)
	check(speaking > .35 and m._face.viseme.is_zero_approx(), "Chamuyo sin contagiar al otro jugador")
	await frames(13)
	check(c._face.viseme.is_zero_approx() and c._face.weights[1] > .75, "mueca al terminar la frase")
	m._trigger_ability_1()
	await frames(12)
	check(m.is_hyperfocused and m._face.weights[2] > .2 and m._face.viseme.is_zero_approx(), "lee el cuaderno en silencio")
	var announced := 0.
	for i in 95:
		await frames(1)
		announced = maxf(announced, m._face.viseme.x)
	check(announced > .35 and not m.is_hyperfocused, "anuncia el plan de Máximo")
	m.global_position = Vector3(-3., 0., -3.)
	c.global_position = Vector3(3., 0., -3.)
	m.apply_fear_paralysis(1.6)
	await frames(13)
	check(m._face.weights[0] > .85, "susto")
	m.reset_for_act(m.global_position)
	await frames(8)
	check(m._face.viseme.is_zero_approx() and m._face.opening < .01, "reinicio corta la voz")
	c.fart_charges = 0
	await _snacks(m, c)
	await _snacks(c, m)
	await _traps(main.get_node("EnemiesContainer"), m, c)
	EventBus.return_to_menu_requested.emit()
	await frames(4)
	print("CHECKS ", checks, " ERRORS ", errors)
	get_tree().quit(errors)


func _snacks(pizza: BaseCharacter, soda: BaseCharacter) -> void:
	pizza.global_position = Vector3(3.87, 0, 1.83)
	soda.global_position = Vector3(5.41, 0, -.33)
	await frames(3)
	pizza._handle_interact_action(true)
	soda._handle_interact_action(true)
	if not (pizza._busy_item is InteractiveSnack and soda._busy_item is InteractiveSnack):
		check(false, "acceso a las dos meriendas")
		return
	var bite := 0.
	var chew := 0.
	var round_lips := 0.
	var grip_gap := 0.
	var pizza_gap := INF
	var straw_gap := INF
	for i in 88:
		await frames(1)
		for actor: BaseCharacter in [pizza, soda]:
			if actor.get_busy_progress() > .38 and actor.get_busy_progress() < .74:
				var fingers := actor._retarget_animator.overlay.hands["Right"].physics
				grip_gap = maxf(grip_gap, fingers.gap)
		var p := pizza.get_busy_progress()
		if p > .61 and p < .68:
			bite = maxf(bite, pizza._face.viseme.x)
			var slice := pizza._busy_item as InteractiveSnack
			var tip := slice._held.to_global(InteractiveSnack.SLICE_TIP)
			pizza_gap = minf(pizza_gap, tip.distance_to(pizza._face.mouth_position()))
		elif p > .77 and p < .94:
			chew = maxf(chew, pizza._face.viseme.x)
		var s := soda.get_busy_progress()
		if s > .61 and s < .68:
			round_lips = maxf(round_lips, soda._face.viseme.y)
			var glass := soda._busy_item as InteractiveSnack
			var tip := glass._held.to_global(glass._straw_tip)
			straw_gap = minf(straw_gap, tip.distance_to(soda._face.mouth_position()))
	check(grip_gap < .012, "dedos en el borde de pizza y vaso (%.3f m)" % grip_gap)
	check(pizza_gap < .016, "punta de la porción en la boca de %s (%.3f m)" % [pizza.character_id, pizza_gap])
	check(straw_gap < .011, "pajita en los labios de %s (%.3f m)" % [soda.character_id, straw_gap])
	check(bite > .8 and chew > .25 and chew < .55, "morder y masticar " + pizza.character_id)
	check(round_lips > .9, "sorber por la pajita " + soda.character_id)
	await frames(38)
	check(pizza._face.viseme.is_zero_approx() and soda._face.viseme.is_zero_approx(), "fin de merienda")


func _traps(parent: Node, m: BaseCharacter, c: BaseCharacter) -> void:
	var actors: Array[ThiefNovato] = []
	var shouted := {}
	var traps := ["alarma", "detergente", "harina", "bolitas", "bloques", "red", "silla"]
	for i in IDS.size():
		var t: ThiefNovato = THIEF.instantiate()
		t.enemy_id = IDS[i]
		t.model_variant_index = i % 2
		parent.add_child(t)
		t.global_position = Vector3(-3.5 + i, 0., -3.)
		t.setup_route(Vector3.ZERO, [], Vector3.ZERO, 28.)
		t.current_moral = 400.
		t.apply_trap_hit(traps[i], ConfigLoader.get_trap_config(traps[i]), t.global_position)
		actors.append(t)
		shouted[t] = false
	for frame in 57:
		await frames(1)
		for t in actors:
			if t._face.viseme.x > .2:
				shouted[t] = true
		if frame == 14:
			check(actors[0]._face.weights[0] > .8, "sobresalto por la alarma")
			check(actors[1]._face.weights[0] > .8, "anticipar caída")
			check(actors[3]._face.weights[5] > .5, "el Fuerte se ríe de las bolitas")
	for i in actors.size():
		var t := actors[i]
		check(t._face.face != null and t._face.opening >= 0. and t._face.opening <= 1., "cara " + t.enemy_id)
		check(shouted[t] == (traps[i] in ["harina", "bolitas", "bloques", "red"]), "voz o ruido " + traps[i])
	check(actors[5]._face.weights[2] > .25, "forcejeo en la red")
	for i in range(1, actors.size()):
		actors[i].queue_free()
	var thief := actors[0]
	thief.global_position = Vector3(-2.6, 0, -3.4)
	m.global_position = thief.global_position + Vector3.BACK * .81
	thief._begin_grab_twin(m)
	await frames(14)
	check(m._face.weights[0] > .8 and thief._face.weights[2] > .8, "captura y susto")
	thief._succeed_escape_qte()
	await frames(25)
	check(m._face.weights[5] > .65 and thief._face.weights[2] > .7, "alivio del gemelo y enojo del ladrón")
	thief.queue_free()
	m.set_captured(Vector3(3., 0., 3.), 22.)
	c.global_position = m.global_position + Vector3.BACK * .7
	c._handle_interact_action()
	await frames(20)
	check(c._face.weights[2] > .22 and m._face.weights[0] > .35, "concentración al desatar")
	for i in 130:
		if not m.is_captured:
			break
		await frames(1)
	await frames(15)
	check(not m.is_captured and c._face.weights[5] > .65 and m._face.weights[5] > .65, "sonríen tras el rescate")
