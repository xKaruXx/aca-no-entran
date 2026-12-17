extends Node
## godot --headless --path game --fixed-fps 60 res://scenes/tests/water_reaction_check.tscn
const State := ThiefNovato.State
const MODELS := ["chorro_novato","chorro_novato","chorro_fuerte","chorro_fiambre","chorro_acrobata","chorro_cerebro","chorro_jefe"]
var checks := 0
var errors := 0
var director: Node
var door: InteractiveEntry
var twin: BaseCharacter


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func enemy(i := 0) -> ThiefNovato:
	var t: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	t.enemy_id = MODELS[i]
	t.model_variant_index = i%2
	director._enemies_container.add_child(t)
	t.house = director.house
	t.loot = director.house.items[2]
	t.global_position = door.get_inside_position()
	t.setup_entry(door,[],t.loot.global_position,28.)
	t.current_moral = 400.
	t.state = State.PATROL
	return t


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	director = main.get_node("WaveDirector")
	director.set_process(false)
	main.get_node("Tiimo").set_physics_process(false)
	twin = main.get_node("Characters/Maximo")
	GameState.unlocked_act = 3
	GameState.act = 3
	EventBus.start_game_requested.emit()
	await frames(10)
	door = director.house.gateways[2]
	var first := enemy()
	check(not first.get_soaked(),"sin impacto durante la preparación")
	GameState.set_phase(GameState.PHASE_SIEGE)
	passage(first)
	await poses(first)
	interruptions()
	main.queue_free()
	await frames(6)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func passage(t: ThiefNovato) -> void:
	t.global_position = door.get_outside_position()
	check(not t.can_get_soaked(),"afuera aunque esté en patrulla")
	t.state = State.BREACHING
	check(not t.get_soaked(),"espera a que abra")
	t._open_entry(door.outside_offset.normalized(),door.get_inside_position(),30.)
	t._process_passage(.7)
	check(t._crossing and door._passenger == t and not t.get_soaked(),"no interrumpir el paso aunque ya esté del lado de adentro")
	t._process_passage(.17)
	check(t.state == State.PATROL and not door._passenger and t.can_get_soaked(),"el umbral queda libre y se activa el baldazo")


func poses(first: ThiefNovato) -> void:
	var actors: Array[ThiefNovato] = []
	for i in MODELS.size():
		var t := first if i == 0 else enemy(i)
		actors.append(t)
		var big := t.enemy_id == "chorro_fuerte"
		var damage := 48. if big else 38.
		if i == 1:
			t.state = State.CHASE
			t._target_twin = twin
			t.apply_sketch_mark(1.5)
		if i == 2:
			t._on_decoy_noise_emitted(t.global_position,3.,"constantino")
			check(t.can_get_soaked() and t.consume_ambush("maximo") and not t.consume_ambush("maximo"),"emboscada en dúo una sola vez")
		check(t.bucket_damage() == damage and t.get_soaked(),"baldazo "+t.enemy_id)
		check(t.state == State.TRAPPED_BLOCKED and t._state_timer == (4. if big else 3.5) and not t._target_twin,"confusión "+t.enemy_id)
		check(not t.get_soaked() and t.current_moral == 400.-damage*(1.5 if i == 1 else 1.) and t.sketch_damage_mult == 1.,"moral sin duplicar "+t.enemy_id)
		check(t.can_be_taunted() and not t.torch_lit(),"ventana para la burla "+t.enemy_id)
	await frames(11)
	for t in actors:
		check(t._face.weights[0] > .7 and t._wet_coat.multimesh.visible_instance_count > 0 and t._face.skin.material_overlay != null,"sorpresa, gotas y humedad "+t._face.id)
	var elapsed := first._hop_elapsed
	var wet := first._wet_coat._clock
	GameState.set_notebook_open(true)
	await frames(5)
	check(first._hop_elapsed == elapsed and first._wet_coat._clock == wet,"pausa de gesto y gotas")
	GameState.set_notebook_open(false)
	await frames(50)
	var start := {}
	for t in actors:
		var overlay := t._retarget_animator.overlay
		check(t._face.weights[3] > .6 and overlay.reaction == "balde","cierra los ojos "+t._face.id)
		for arm in ["Left","Right"]:
			var grip: Dictionary = overlay.contacts[arm]
			var fingers = overlay.hands[arm].physics
			check(grip.get("follow_bone") == "Head" and grip.grip == "support" and fingers.gap < .004 and fingers.depth < .005,"apoyo "+arm+" "+t._face.id)
		start[t] = overlay.contacts.Left.follow_offset
	await frames(16)
	for t in actors:
		var current: Vector3 = t._retarget_animator.overlay.contacts.Left.follow_offset
		check(current.distance_to(start[t]) > .01,"se seca sin dejar la mano fija "+t._face.id)
	await frames(74)
	for t in actors:
		check(t._wet_coat.multimesh.visible_instance_count > 0 and t._retarget_animator.overlay.contacts.Left.grip == "open","escurre los guantes "+t._face.id)
	await frames(35)
	check(first._face.weights[2] > .4,"se enoja después de la sacudida")
	await frames(30)
	check(first._wet_coat.multimesh.visible_instance_count == 0,"las gotas caen al piso")
	check(first.state == State.PATROL and actors[2].state == State.TRAPPED_BLOCKED,"el Grandote tarda más en reaccionar")
	await frames(30)
	for t in actors:
		check(t.state == State.PATROL and t._toy_reaction.is_empty(),"retoma la marcha "+t._face.id)
		t.set_physics_process(false)
	await frames(120)
	for t in actors:
		check(not is_instance_valid(t._wet_coat) and t._face.skin.material_overlay == null,"la ropa se seca "+t._face.id)
		t.queue_free()
	await frames(2)


func interruptions() -> void:
	var t := enemy()
	twin.global_position = t.global_position+Vector3.RIGHT*.65
	t._begin_grab_twin(twin)
	t._begin_carrying_twin()
	check(twin.is_being_carried and t.get_soaked() and not twin.is_being_carried and not t._carried_twin,"suelta al gemelo")
	check(t.apply_sound_confusion(4.,1.) and t._toy_reaction == "ruido" and not t.get_soaked(),"otra reacción puede interrumpir el secado")
	t._process_trapped(5.)
	var coat := t._wet_coat
	check(t.get_soaked() and t._wet_coat == coat,"un segundo impacto renueva la humedad sin acumular materiales")
	check(t.apply_taunt_hit(8.,1.2,2.,twin) and t.state == State.TRAPPED_BLOCKED,"la burla respeta la duración del baldazo")
	t._process_trapped(5.)
	check(t.state == State.CHASE and t._target_twin == twin,"después de secarse busca a quien se burló")
	t.apply_trap_hit("red",ConfigLoader.get_trap_config("red"),t.global_position)
	check(not t.get_soaked() and t._net and t._toy_reaction == "red","respeta la red")
	t.queue_free()
	var runaway := enemy()
	runaway.current_moral = 1.
	check(runaway.get_soaked() and runaway.state == State.FLEEING and not runaway.get_soaked(),"al perder toda la moral huye de inmediato")
	runaway.queue_free()
	var carrier := enemy()
	carrier.global_position = carrier.loot.global_position+Vector3.RIGHT*.51
	carrier._seek_loot(carrier.PACK_SECONDS)
	check(carrier._has_loot and not carrier.loot.visible,"logra embolsar el botín")
	carrier.global_position = door.get_inside_position()
	carrier._is_at_entry_breaching = true
	check(not carrier.can_get_soaked(),"espera si está forcejeando con la puerta para salir")
	carrier._is_at_entry_breaching = false
	check(carrier.get_soaked() and carrier.state == State.FLEEING and carrier.loot.visible and not carrier._has_loot,"abandona el botín como con otras trampas")
	carrier.queue_free()
