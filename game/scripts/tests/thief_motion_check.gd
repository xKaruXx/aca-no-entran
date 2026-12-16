extends Node
## Godot --headless --fixed-fps 60 --path game res://scenes/tests/thief_motion_check.tscn

const THIEF := preload("res://scenes/enemies/thief_novato.tscn")
const State := ThiefNovato.State
var errors := 0
var checks := 0
var hands := {}
var camera: Camera3D
var output := ""

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",label)
		errors += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func record_pose(sk: Skeleton3D) -> void:
	for side in ["Left","Right"]:
		for joint in ["Hand","MiddleProximal","MiddleDistal"]:
			var bone: String = side+joint
			hands[bone] = sk.to_global(sk.get_bone_global_pose(sk.find_bone(bone)).origin)


func palm(side: String) -> Vector3:
	return hands[side+"Hand"].lerp(hands[side+"MiddleProximal"],.81)


func curl(side: String) -> float:
	var knuckle: Vector3 = hands[side+"MiddleProximal"]
	return (knuckle-hands[side+"Hand"]).angle_to(hands[side+"MiddleDistal"]-knuckle)


func pressing(overlay, side: String, grip: String) -> bool:
	var contact: Dictionary = overlay.contacts.get(side,{})
	if contact.get("grip","") != grip or not contact.has("solid"):
		return false
	var fingers = overlay.hands[side].physics
	return palm(side).is_finite() and fingers.capsules.size()==15 and fingers.gap<=.003 and fingers.depth<.005


func touching(overlay, grip: String) -> bool:
	return pressing(overlay,"Left",grip) and pressing(overlay,"Right",grip)


func shot(id: String, focus: Vector3, yaw: float = 46.) -> void:
	if output.is_empty():
		return
	camera.size = 2.45
	camera.rotation_degrees = Vector3(-21.,yaw,0.)
	camera.global_position = focus+Vector3.UP*.91+camera.global_basis.z*19.
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output.path_join(id+".png"))


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	# La prueba recorre las ventanas completas con cada modelo. No iniciar
	# otra oleada encima de los accesos mientras se miden los contactos.
	main.get_node("WaveDirector").set_process(false)
	ConfigLoader.game_config.tutorial.enabled = false
	EventBus.start_game_requested.emit()
	await frames(6)
	if DisplayServer.get_name() != "headless":
		output = OS.get_environment("ANE_POSES")
		camera = get_viewport().get_camera_3d()
		camera.get_parent().set_physics_process(false)
		main.get_node("PrototypeHUD").hide()
		camera.set_cull_mask_value(2,false)
		EventBus.power_restored_changed.emit(true)
		var fill := DirectionalLight3D.new()
		fill.rotation_degrees = Vector3(-44.,-61.,0.)
		fill.light_energy = .64
		add_child(fill)
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	var dog := main.get_node("Tiimo")
	dog.set_physics_process(false)
	dog.global_position = Vector3(6,0,4)
	c.global_position = Vector3(5,0,3)
	m.global_position = Vector3(5,0,4)
	InputRouter.set_coop_mode("2p_local")
	var door: InteractiveEntry = main.find_child("DoorInteractable",true,false)
	var window: InteractiveEntry = main.find_child("WindowInteractable",true,false)
	var models := {}
	check(not dog._skeleton.has_node("Vestuario_Spine_4"), "Tiimo sin pañuelo")
	for actor in [m,c]:
		check(actor._skeleton.find_child("Vestuario_*",false,false)!=null, "accesorios "+str(actor.name))
	for i in 7:
		var t: ThiefNovato = THIEF.instantiate()
		t.enemy_id = ["chorro_novato","chorro_novato","chorro_fiambre","chorro_fuerte","chorro_acrobata","chorro_cerebro","chorro_jefe"][i]
		t.model_variant_index = i % 2
		main.get_node("EnemiesContainer").add_child(t)
		t.global_position = door.get_outside_position()
		t.visual_root.rotation.y = PI
		t.setup_entry(door,[],Vector3.ZERO,28.)
		check(t._retarget_animator and t._retarget_animator.is_valid, "esqueleto "+t.enemy_id)
		if not t._retarget_animator:
			t.queue_free()
			continue
		var sk := t._skeleton
		var path := t._model_root.scene_file_path
		check(not models.has(path),"silueta única "+path)
		models[path] = true
		check(t._face.skin and t._face.skin.mesh.get_blend_shape_count()==5,"gestos "+path)
		if i < 2:
			check(not sk.has_node("Vestuario_Head") and not sk.has_node("Vestuario_UpperChest"),"gorro original y cuello sin bufanda "+path)
			check(not t.beanie_mesh.visible,"gorro de prototipo oculto "+path)
		elif i < 4:
			check(sk.find_child("Vestuario_*",false,false)!=null,"ropa "+path)
		else:
			var paint := t._face.skin.mesh.surface_get_material(0) as StandardMaterial3D
			check(paint and paint.albedo_texture != null,"albedo Tripo "+path)
			check(paint and paint.normal_enabled and paint.normal_texture != null,"normales Tripo "+path)
			check(paint and paint.roughness_texture != null,"rugosidad Tripo "+path)
		sk.skeleton_updated.connect(record_pose.bind(sk))
		await frames(40)
		var overlay := t._retarget_animator.overlay
		check(overlay.lid_reach>.97 and overlay.take_reach>.97,"apoyar ambos brazos "+t.enemy_id)
		check(pressing(overlay,"Left","handle") and overlay.contacts.Left.solid.pose.origin.is_equal_approx(door._knob(-1.)),"alcanzar el picaporte "+t.enemy_id)
		check(pressing(overlay,"Right","push") and curl("Left")>curl("Right"),"cerrar dedos en el pomo, palma abierta sobre la hoja "+t.enemy_id)
		check(not t._hand_flashlight.visible and not t.torch_lit(),"guardar linterna "+t.enemy_id)
		await shot("entrada_"+str(i),t.global_position,121.)
		door.reset_interactable()
		t.global_position = window.get_outside_position()
		t.setup_entry(window,[],Vector3.ZERO,28.)
		await frames(42)
		check(hands.LeftHand.x > hands.RightHand.x and overlay.lid_reach>.92,"manos descruzadas en ventana "+t.enemy_id)
		check(touching(overlay,"ledge"),"dos manos sobre los bordes de ventana "+t.enemy_id)
		await shot("ventana_"+str(i),t.global_position,119.)
		var on_sill := false
		for frame in 260:
			await frames(1)
			if t._crossing and t._cross_progress<.13:
				on_sill = on_sill or touching(overlay,"ledge")
			elif t.state == State.PATROL:
				break
		check(on_sill and t.state==State.PATROL,"apoyarse en el alféizar y cruzar "+t.enemy_id)
		window.reset_interactable()
		t.global_position = Vector3(-2.3,0,-3.9)
		t.setup_route(Vector3.ZERO,[Vector3(-2,0,-.4)],Vector3.ZERO,28.)
		t.state = State.PATROL
		await frames(30)
		check(overlay.guarding>.25 and t.torch_lit(),"retoma la marcha "+t.enemy_id)
		check(curl("Right")>1. and curl("Left")<1.,"envuelve la linterna y relaja la otra mano "+t.enemy_id)
		await shot("paso_"+str(i),t.global_position)
		if i == 0:
			await capture_test(t,m)
			await reactions(t)
		if i == 1 or i == 3:
			await pack_test(t,main.get_node("WaveDirector").house)
		if i == 2:
			var point := t.global_position + Vector3.BACK*1.92
			dog.global_position = point
			await frames(26)
			check(is_instance_valid(t._slice) and t._slice.global_position.y>.35 and t.torch_lit(),"ofrece fiambre mientras camina")
			await shot("fiambre",t.global_position,64.)
			await frames(32)
			check(is_instance_valid(t._slice) and t._slice.global_position.distance_to(point)<.13,"caída del fiambre")
			dog.global_position = Vector3(6,0,4)
		t.queue_free()
		await frames(3)
	EventBus.return_to_menu_requested.emit()
	await frames(4)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(errors)


func capture_test(t: ThiefNovato, m: BaseCharacter) -> void:
	t.global_position = Vector3(-2.6,0,-3.4)
	t.visual_root.rotation.y = PI
	t.velocity = Vector3.ZERO
	m.global_position = t.global_position+Vector3.BACK*.81
	t._begin_grab_twin(m)
	await frames(10)
	await shot("alzar",t.global_position,74.)
	await frames(26)
	await shot("sostener",t.global_position,79.)
	var overlay := t._retarget_animator.overlay
	check(m.is_being_carried and not t._hand_flashlight.visible,"agarrar al gemelo con las dos manos")
	check(pressing(overlay,"Left","box"),"apoyo izquierdo")
	check(pressing(overlay,"Right","box"),"apoyo derecho")
	t._penitence_spot = m.global_position + Vector3(.55,-m.global_position.y,.19)
	t._begin_carrying_twin()
	await frames(55)
	check(t._seating and m._sitting_down and overlay.take_reach>.95,"ajuste junto al asiento")
	check(touching(overlay,"rope"),"dedos en el lazo de la silla")
	await shot("sentar",t.global_position,82.)
	await frames(43)
	check(m.is_captured and overlay.take_reach<.01,"soltar al terminar")
	m.rescue("constantino")
	m.global_position = Vector3(5,0,4)


func reactions(t: ThiefNovato) -> void:
	for id in ["bolitas","silla","alfombra","detergente","harina","alarma","bloques","red"]:
		t.global_position = Vector3(-2,0,-3.5)
		t.state = State.PATROL
		t.current_moral = 400.
		t.velocity = Vector3.ZERO
		t.apply_trap_hit(id,ConfigLoader.get_trap_config(id),t.global_position)
		await frames(16)
		var overlay := t._retarget_animator.overlay
		check(overlay.slip_progress>0. if id=="detergente" else overlay.reaction == id and overlay.reaction_strength>.8,"gesto "+id)
		check(hands.LeftHand.is_finite() and hands.RightHand.is_finite(),"brazos "+id)
		await shot("gesto_"+id,t.global_position)
		if id in ["alarma","harina"]:
			check(touching(overlay,"support"),"apoyar manos sobre la cabeza "+id)
		if id == "red":
			# La red oscila incluso durante el tirón. Medir que conserve el
			# contacto durante el gesto completo, además del primer impacto.
			await frames(13)
			var holding := 0
			for step in 12:
				await frames(1)
				if touching(overlay,"rope"):
					holding += 1
			check(holding>=8,"manos prendidas a la red")
		t._state_timer = .15
		await frames(30)
		check(t.state==State.PATROL and overlay.reaction_strength<.05,"recuperación "+id)


func pack_test(t: ThiefNovato, house: Node3D) -> void:
	var prop := Node3D.new()
	add_child(prop)
	t.loot = prop
	t.global_position = Vector3(-2.6,0,-3.9)
	t.velocity = Vector3.ZERO
	t.visual_root.rotation.y = PI
	prop.global_position = t.global_position+Vector3.BACK*.65
	var jewel := preload("res://scripts/world/home_furniture.gd").spawn(prop,"Joyero",Vector3.UP*.565)
	jewel.rotation.y = .31
	var original := jewel.transform
	var stool := preload("res://scripts/world/home_furniture.gd").spawn(house,"Banquito",prop.global_position)
	t.house = house
	t._stealing = t.PACK_SECONDS-.98
	t._state_timer = 0.
	await frames(24)
	check(t._packing() and not t._hand_flashlight.visible and not t.vision_cone_mesh.visible,"ambas manos en el botín")
	var overlay := t._retarget_animator.overlay
	check(touching(overlay,"box") and not jewel.transform.is_equal_approx(original),"el joyero sigue a las dos manos")
	await shot("carga_"+t.enemy_id,t.global_position,76.)
	await frames(38)
	check(t._has_loot and t._bag and not prop.visible,"reemplazar botín por la bolsa")
	await frames(49)
	check(t._bag.position.z>0. and t._sack_lift==1.,"bolsa al hombro")
	check(pressing(overlay,"Left","rope"),"sostener el nudo de la bolsa")
	await shot("bolsa_"+t.enemy_id,t.global_position,-34.)
	t._enter_fleeing()
	t.house = null
	check(not t._has_loot and prop.visible and jewel.transform.is_equal_approx(original),"recuperar botín en su lugar")
	prop.queue_free()
	stool.queue_free()
