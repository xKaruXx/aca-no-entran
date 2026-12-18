extends Node
## godot --headless --path game --fixed-fps 60 res://scenes/tests/rc_foam_check.tscn
const State := ThiefNovato.State
const MODELS := ["novato","novato","fuerte","fiambre","acrobata","cerebro","jefe"]
var checks := 0
var errors := 0
var director: Node
var gate: InteractiveEntry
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
	t.enemy_id = "chorro_"+MODELS[i]
	t.model_variant_index = i%2
	director._enemies_container.add_child(t)
	t.house = director.house
	t.loot = director.house.items[2]
	t.global_position = gate.get_inside_position()
	t.setup_entry(gate,[],t.loot.global_position,28.)
	t.current_moral = 100.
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
	GameState.unlocked_act = 6
	GameState.act = 6
	EventBus.start_game_requested.emit()
	await frames(10)
	gate = director.house.gateways[2]
	var t := enemy()
	check(not t.apply_rc_foam(),"se respeta la preparación")
	GameState.set_phase(GameState.PHASE_SIEGE)
	t.global_position = gate.get_outside_position()
	check(not t.apply_rc_foam(),"afuera no hay blanco")
	t.global_position = gate.get_inside_position()
	t._crossing = true
	check(not t.apply_rc_foam(),"no corta un cruce")
	t._crossing = false
	t._is_at_entry_breaching = true
	check(not t.apply_rc_foam(),"no interrumpe la puerta")
	t._is_at_entry_breaching = false
	await check_cast(t)
	check_rescue()
	check_loot()
	main.queue_free()
	await frames(6)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors>0))


func check_cast(first: ThiefNovato) -> void:
	var actors: Array[ThiefNovato] = []
	for i in MODELS.size():
		var t := first if i == 0 else enemy(i)
		actors.append(t)
		t.visual_root.rotation.y = TAU*i/MODELS.size()
		t.state = State.CHASE
		t._target_twin = twin
		if i == 1:
			t.apply_sketch_mark(1.25)
		check(t.can_rc_foam() and t.apply_rc_foam() and not t._target_twin,"corta persecución "+t._face.id)
		check(t.state == State.TRAPPED_BLOCKED and not t.apply_rc_foam() and t.current_moral == (75. if i==1 else 80.),"un impacto "+t._face.id)
		check(t.can_be_taunted() and not t.torch_lit(),"ventana de burla "+t._face.id)
	await frames(10)
	for t in actors:
		check(t._face.weights[0]>.65 and t._foam.get_parent()==t._face.face and t._foam.multimesh.visible_instance_count>0,"susto y bigote de espuma "+t._face.id)
	var clock := first._hop_elapsed
	var pose := first._foam.multimesh.get_instance_transform(0)
	GameState.set_notebook_open(true)
	await frames(6)
	check(clock==first._hop_elapsed and first._foam.multimesh.get_instance_transform(0)==pose,"sin avance al pausar")
	GameState.set_notebook_open(false)
	await frames(28)
	var start := {}
	for t in actors:
		var overlay := t._retarget_animator.overlay
		check(t._face.weights[3]>.75 and overlay.reaction=="auto_rc","cierra los ojos "+t._face.id)
		for side in ["Left","Right"]:
			var hand = overlay.hands[side].physics
			var contact: Dictionary = overlay.contacts[side]
			check(contact.get("follow_bone")=="Head" and hand.gap<.004 and hand.depth<.005,"apoyo "+side+" "+t._face.id)
		start[t] = overlay.contacts.Left.follow_offset
	await frames(33)
	for t in actors:
		var mesh := t._foam.multimesh
		var current: Vector3 = t._retarget_animator.overlay.contacts.Left.follow_offset
		check(mesh.visible_instance_count>0 and mesh.visible_instance_count<mesh.instance_count,"retira la primera capa "+t._face.id)
		check(current.distance_to(start[t])>.025,"baja el guante hacia la boca "+t._face.id)
	await frames(51)
	for t in actors:
		check(t._foam.multimesh.visible_instance_count==0 and t._face.weights[2]>.35,"sacudida final "+t._face.id)
	await frames(6)
	for t in actors:
		check(not t._foam and t.state == State.PATROL and t._toy_reaction.is_empty(),"reanuda marcha "+t._face.id)
		t.queue_free()
	await frames(2)


func check_rescue() -> void:
	var t := enemy()
	twin.global_position = t.global_position+Vector3.RIGHT*.65
	t._begin_grab_twin(twin)
	t._begin_carrying_twin()
	check(twin.is_being_carried and t.apply_rc_foam() and not twin.is_being_carried and not t._carried_twin and twin.is_grab_immune(),"libera al gemelo")
	check(t.apply_sound_confusion(4.,1.) and t._toy_reaction=="ruido" and not t._foam and not t.apply_rc_foam(),"interrupción sin otra descarga")
	t._process_trapped(5.)
	t.apply_trap_hit("red",ConfigLoader.get_trap_config("red"),t.global_position)
	check(not t.apply_rc_foam() and t._net and t._toy_reaction=="red","respeta la red")
	t.queue_free()


func check_loot() -> void:
	var t := enemy()
	t.global_position = t.loot.global_position+Vector3.RIGHT*.51
	t._seek_loot(1.)
	check(t._packing() and t._rustle_index>=0 and t.apply_rc_foam() and t._rustle_index<0 and not t._packing(),"corta el saqueo y el aviso")
	t._process_trapped(3.)
	t._seek_loot(t.PACK_SECONDS)
	check(t._has_loot and not t.loot.visible and t.apply_rc_foam() and not t._has_loot and t.loot.visible,"devuelve el botín")
	check(t.state==State.TRAPPED_BLOCKED and t.current_moral==60.,"con moral restante se limpia sin huir")
	t._process_trapped(3.)
	t.current_moral = 10.
	check(t.apply_rc_foam() and t.current_moral==0. and t._foam!=null,"gesto antes de retirarse")
	t._process_trapped(3.)
	check(t.is_fleeing() and not t._foam and not t.apply_rc_foam(),"huida definitiva")
	t.queue_free()
