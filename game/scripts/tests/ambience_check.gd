extends Node
var errors := 0
var checks := 0
var samples := 0
var worst := 0.


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",message)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	await frames(1)
	GameState.progress_file = ""
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode("2p_local")
	InputRouter.joypad_deadzone = 2.
	GameState.act = 6
	GameState.unlocked_act = 6
	EventBus.start_game_requested.emit()
	await frames(12)
	var w = main.get_node("WaveDirector")
	var a: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	var walls: Dictionary = w.house.details.wall_finishes
	for id in ["cocina","lavadero","baño","aseo"]:
		check(walls.has(id) and walls[id].get_shader_parameter("ceramic")==true,"revestimiento de "+id)
	check(walls.has("garage") and walls.garage.get_shader_parameter("workbay")==true,"pintura de garaje")
	check(walls.has("gemelos") and walls.gemelos.get_shader_parameter("stars")==true,"papel del dormitorio")

	# Medir en el modificador. Al terminar el cuadro, Godot restaura la pose base.
	for actor: BaseCharacter in [a,c]:
		var overlay = actor._retarget_animator.overlay
		overlay.modification_processed.connect(_sample.bind(overlay))
		for floor_id in [0,1,2]:
			var stair = w.house.stairways[floor_id]
			actor.global_position = stair.global_position+Vector3.FORWARD*.27
			await frames(4)
			var before := samples
			worst = 0.
			actor._handle_interact_action()
			await frames(95)
			print("Pies ",actor.character_id," piso ",floor_id," error máximo (mm) ",worst*1000.)
			check(samples-before>60 and worst<.009,"pisada "+actor.character_id+str(floor_id))
			check(not actor.is_busy and overlay.treads.is_empty(),"libera descanso")
		actor.global_position = Vector3(-3.,0,0)
	var response = w.house.response
	var sofa
	var keys
	var ficus
	var plants := {}
	for p in response.props:
		if p.id=="Sofa": sofa = p
		if p.id=="Llaves": keys = p
		if p.foliage:
			plants[p.id] = true
			if p.node.name=="LivingCornerPlant":
				ficus = p
	check(sofa!=null and keys!=null and response.props.size()>=15,"muebles en las plantas")
	check(ficus!=null and plants.has_all(["Ficus","ColganteVerde","Aromaticas"]),"vegetación de interior")
	if ficus:
		a.global_position = ficus.node.global_position+Vector3.RIGHT*.48
		a.velocity = Vector3.FORWARD*4.
		response._physics_process(1./60.)
		check(ficus.live and ficus.offset>.01 and ficus.node.transform==ficus.rest,"las hojas ceden sin mover la maceta")
		GameState.set_notebook_open(true)
		var offset: float = ficus.offset
		await frames(4)
		check(ficus.offset==offset,"pausa del roce de hojas")
		GameState.set_notebook_open(false)
		a.velocity = Vector3.ZERO
	a.global_position = sofa.node.to_global(Vector3(.59,0,.94))
	await frames(18)
	check(sofa.live and sofa.offset>.24,"apoyo en el respaldo")
	a.global_position = keys.node.global_position+Vector3(.23,-1.38,0)
	a.velocity = Vector3.RIGHT*4.
	response._physics_process(1./60.)
	check(keys.live and not keys.node.transform.is_equal_approx(keys.rest),"giran las llaves")
	check(response.audio.stream!=null,"tintineo al correr")
	a.global_position = Vector3(0,0,0)
	a.velocity = Vector3.ZERO
	await frames(131)
	check(not sofa.live and not keys.live and keys.node.transform==keys.rest,"recobran forma y posición")
	check(ficus and not ficus.live and ficus.offset==0.,"vuelve el follaje a reposo")
	InputRouter.set_coop_mode("1p")
	InputRouter.set_active_character("maximo")
	InputRouter.set_partner_mode("follow")
	for box in get_tree().get_nodes_in_group("team_chests"):
		a.pocket_items.clear()
		c.pocket_items.clear()
		a.global_position = box.global_position+Vector3(-.31,0,-.92)
		c.global_position = box.global_position+Vector3(.31,0,-2.45)
		await frames(3)
		a._handle_interact_action()
		await frames(205)
		check(box.moved and box.rewarded,"el compañero se acerca y ayuda en "+str(box.rest))
	EventBus.return_to_menu_requested.emit()
	await frames(6)
	print("CONTACTOS ",samples)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors!=0))


func _sample(overlay: HumanoidOverlayModifier) -> void:
	var feet := overlay.treads
	if feet.is_empty() or feet.weight<.999:
		return
	var sk := overlay.get_skeleton()
	for side in ["Left","Right"]:
		var id: int = overlay._bones[side+"Foot"]
		var sole := absf(sk.get_bone_global_rest(id).origin.dot(overlay.axis_up))*sk.global_basis.y.length()
		var at := sk.to_global(sk.get_bone_global_pose(id).origin)-Vector3.UP*sole
		worst = maxf(worst,at.distance_to(feet[side]))
		samples += 1
