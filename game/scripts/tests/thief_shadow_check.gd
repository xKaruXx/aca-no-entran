extends Node
## godot --headless --path game --fixed-fps 60 res://scenes/tests/thief_shadow_check.tscn
const State := ThiefNovato.State
const MODELS := ["novato","novato","fuerte","fiambre","acrobata","cerebro","jefe"]
var checks := 0
var errors := 0
var director: Node
var window: InteractiveEntry
var twin: BaseCharacter
var source: Vector3
var start: Vector3
var soles := {}
var planted := {}
var raised := {}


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
	t.loot = director.house.items[1]
	t.global_position = start
	t.setup_entry(window,[],t.loot.global_position,28.)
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
	window = director.house.gateways[1]
	source = window.global_position
	start = source+Vector3.BACK*1.6
	var t := enemy()
	check(not t.fear_shadow(source),"no hay susto durante la preparación")
	GameState.set_phase(GameState.PHASE_SIEGE)
	t._crossing = true
	check(not t.fear_shadow(source),"no interrumpe el paso por el ventanal")
	t._crossing = false
	t._is_at_entry_breaching = true
	check(not t.fear_shadow(source),"no interrumpe la salida")
	t._is_at_entry_breaching = false
	check(not t.fear_shadow(source+Vector3.RIGHT*72.),"sombra en otra planta")
	await check_cast(t)
	await check_wall()
	check_interactions()
	main.queue_free()
	await frames(6)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors>0))


func check_cast(first: ThiefNovato) -> void:
	var actors: Array[ThiefNovato] = []
	for i in MODELS.size():
		var t := first if i == 0 else enemy(i)
		actors.append(t)
		t._skeleton.skeleton_updated.connect(sample_pose.bind(t))
		t.visual_root.rotation.y = PI if i%2 else 0.
		t.state = State.CHASE
		t._target_twin = twin
		t._enrage_timer = 5.
		t._taunter = twin
		check(t.fear_shadow(source) and not t._target_twin,"corta persecución "+t.enemy_id)
		check(not t.fear_shadow(source) and t.current_moral == 74.,"un golpe "+t.enemy_id)
		check(t.global_position == start and not t.torch_lit(),"arranca desde su posición "+t.enemy_id)
	await frames(54)
	for t in actors:
		var overlay := t._retarget_animator.overlay
		var away := source.direction_to(t.global_position)
		check(t._face.weights[0]>.7 and overlay.panic>.8,"abre los ojos y alza los brazos "+t._face.id)
		check(t.visual_root.global_basis.z.dot(away)>.91 and t.get_real_velocity().dot(away)>.5,"retrocede mirando la sombra "+t._face.id)
		check(overlay.gait.backpedal>.98 and overlay.gait.weight>.55,"camina de espaldas "+t._face.id)
	var pos := first.global_position
	var elapsed := first._hop_elapsed
	GameState.set_notebook_open(true)
	await frames(8)
	check(first._hop_elapsed == elapsed and first.global_position.is_equal_approx(pos),"pausa durante el susto")
	GameState.set_notebook_open(false)
	await frames(105)
	for t in actors:
		var delta_z := t.global_position.z-start.z
		check(delta_z > 1.6 and delta_z < 3.1,"retroceso limitado "+t._face.id)
		check(planted.get(t,0) > 20,"hay apoyo sin arrastrar ambas suelas "+t._face.id)
		check(raised.get(t,0) > 20,"las manos superan los hombros "+t._face.id)
	await frames(1)
	for t in actors:
		check(t.state == State.PATROL and t._toy_reaction.is_empty(),"retoma la patrulla "+t._face.id)
		t.queue_free()
	await frames(2)


func sample_pose(t: ThiefNovato) -> void:
	if t._hop_elapsed < .58 or t._hop_elapsed > 1.68 or GameState.is_notebook_open:
		return
	var sk := t._skeleton
	var feet := []
	var up := true
	var still := false
	for side in ["Left","Right"]:
		var ankle := sk.to_global(sk.get_bone_global_pose(sk.find_bone(side+"Foot")).origin)
		var wrist := sk.get_bone_global_pose(sk.find_bone(side+"Hand")).origin
		var shoulder := sk.get_bone_global_pose(sk.find_bone(side+"UpperArm")).origin
		up = up and wrist.y > shoulder.y
		if soles.has(t) and ankle.distance_to(soles[t][feet.size()]) < .006:
			still = true
		feet.append(ankle)
	soles[t] = feet
	planted[t] = planted.get(t,0)+int(still)
	raised[t] = raised.get(t,0)+int(up)


func check_wall() -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(2.,2.,.2)
	wall.add_child(shape)
	add_child(wall)
	wall.global_position = start+Vector3(0.,1.,1.4)
	var t := enemy()
	t.current_moral = 14.
	check(t.fear_shadow(source) and t.current_moral == 0. and not t.is_fleeing(),"pánico antes de huir")
	await frames(141)
	check(t.global_position.z-start.z > .6 and t.global_position.z-start.z < 1.1,"respeta el tabique")
	await frames(21)
	check(t.is_fleeing(),"huye al agotar la moral")
	t.queue_free()
	wall.queue_free()
	await frames(2)


func check_interactions() -> void:
	var t := enemy()
	t.global_position = t.loot.global_position+Vector3.RIGHT*.51
	t._seek_loot(t.PACK_SECONDS)
	check(t._has_loot and not t.loot.visible,"embolsó el objeto")
	t.global_position = start
	check(t.fear_shadow(source) and t.loot.visible and not t._has_loot,"devuelve el botín")
	t.apply_trap_hit("red",ConfigLoader.get_trap_config("red"),t.global_position)
	check(not t.fear_shadow(source) and t._toy_reaction == "red" and t._net,"la red interrumpe el retroceso y conserva su duración")
	t.queue_free()
	var carrier := enemy()
	twin.global_position = start+Vector3.RIGHT*.65
	carrier._begin_grab_twin(twin)
	check(not carrier.fear_shadow(source) and carrier.state == State.GRABBING_TWIN,"respeta el forcejeo")
	carrier._begin_carrying_twin()
	check(not carrier.fear_shadow(source) and twin.is_being_carried and carrier._carried_twin == twin,"no desplaza al gemelo en brazos")
	carrier.queue_free()
