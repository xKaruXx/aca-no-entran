extends Node
## Ejecución automática de las seis escenas. Los botones se cubren en house_check y pads_check.
const Passenger := preload("res://scripts/characters/vehicle_passenger.gd")
const PROBES := {1:[.32,2.74,3.44,5.47],4:[3.,7.82,8.22,10.49,12.25,15.46]}
var sampled_actions := 0
var contacts := {}
var starts := 0
var checks := 0
var errors := 0
var previous: WeakRef
var visited := []
var opening := Vector3.ZERO
var wheel_start := Basis.IDENTITY


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		print("FAIL ",label)
		errors += 1


func _vehicle(street: Node3D, van: bool) -> void:
	var shell := street.chassis.get_child(0) as Node3D
	var asset := "furgon_novatos.glb" if van else "auto_familia.glb"
	check(shell.scene_file_path.ends_with(asset),"modelo texturado "+asset)
	var panes := shell.find_child("Parabrisas" if van else "Ventanas",true,false) as MeshInstance3D
	check(panes!=null and panes.get_active_material(0) is ShaderMaterial,"cristales visibles "+asset)
	var cabin := shell.find_child("Cabina" if van else "CabinaButacas",true,false) as MeshInstance3D
	check(cabin!=null and cabin.visible,"interior "+asset)
	var body := shell.find_child("Furgon" if van else "Familiar",true,false) as MeshInstance3D
	var paint := body.get_active_material(0) as StandardMaterial3D if body else null
	check(paint!=null and paint.albedo_texture!=null,"textura de carrocería "+asset)
	if van:
		check(paint!=null and paint.normal_texture!=null and paint.roughness_texture!=null,"mapas PBR del furgón")
	for pose: Passenger in street.poses:
		check(pose.door.is_ancestor_of(pose.inside) and pose.door.is_ancestor_of(pose.outside),"manijas en la bisagra")
		var pane := pose.door.find_child("Vidrio*",true,false) as MeshInstance3D
		check(pane!=null and pane.get_active_material(0) is ShaderMaterial,"ventanilla móvil")
		pose.modification_processed.connect(_contact.bind(pose))
	if street.wheels.size()==4:
		wheel_start = street.wheels[0].basis
		for tire in street.wheels:
			check(tire.get_parent()==street.vehicle and absf(tire.position.y-tire.get_aabb().size.y*.5)<.003,"eje sobre el piso "+str(tire.name))


func _contact(pose: Passenger) -> void:
	# Medir antes de que Skeleton3D restaure la pose base del AnimationPlayer.
	if maxf(pose.reach,pose.pull)<.99:
		return
	var external := pose.reach>0.
	var point := pose.outside if external else pose.inside
	var key := pose.actor+str(external)
	var side := pose.sign_x*(1. if pose.van and not external else -1.)
	var arm := "Left" if side>0. else "Right"
	if not pose.contacts.has(arm):
		contacts[key] = INF
		return
	var ph := pose.hands[arm].physics
	var gap := maxf(absf(ph.gap),ph.depth)
	var solid = pose.contacts[arm].solid
	if pose.van and external:
		# Al bajar empujan el borde libre de la chapa, detrás del tirador.
		var edge := point.global_position+pose.door.global_basis*Vector3(-pose.sign_x*.138,-.104,-.152)
		gap = maxf(gap,absf(solid.distance(edge)))
	else:
		gap = maxf(gap,point.global_position.distance_to(solid.pose.origin))
	contacts[key] = maxf(contacts.get(key,0.),gap)


func _doors(stage, p: int, probe: int) -> void:
	var street = stage.street
	for pose: Passenger in street.poses:
		var outside := absf(pose.body.position.x)>1.22
		match probe:
			0:
				check(outside==(p==1) and is_zero_approx(pose.open),"posición inicial")
			1:
				check(pose.open>.96 and absf(pose.door.rotation.y)>1.,"apertura completa")
				check(stage.size.x>1400 and is_equal_approx(street.vehicle.position.z,opening.z if p==1 else 0.),"vehículo detenido en plano amplio")
			2:
				check(pose.standing>0. and pose.standing<1. and pose.open>.9,"paso animado por el umbral")
			3:
				check(is_zero_approx(pose.door.rotation.y) and outside==(p==4),"cierre tras subir o bajar")
			4:
				check(pose.walking and pose.body.position.z>1.65,"caminata de los dos novatos")
			5:
				check(street.entrance.visible and pose.body.position.z>6.25 and pose.body.position.z<7.7,"los dos llegan al porche")
	sampled_actions += 1


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var hud = main.get_node("PrototypeHUD")
	EventBus.start_game_requested.connect(func(): starts += 1)
	hud._select_act(1)
	hud._on_menu_play_pressed()
	var comic = hud._comic
	var prepared: WeakRef
	var sampled := false
	var probe := 0
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(get_viewport().disable_3d, "sólo se dibuja el escenario de la viñeta")
	for frame in 3700:
		await get_tree().process_frame
		if not is_instance_valid(comic):
			break
		var p: int = comic.panel
		var stage = comic.stage
		if not prepared and p<5 and comic.elapsed>1.5:
			var pending = comic._next
			check(pending!=null and not pending.preparing and pending.panel==p+1,"viñeta preparada durante el plano %d"%p)
			if pending:
				prepared = weakref(pending)
				check(pending.last==0. and pending.dialogue_audio.turn==-1 and not pending.dialogue_audio.playing,
					"la viñeta siguiente espera sin adelantar voces ni animación")
				check(pending.render_target_update_mode!=SubViewport.UPDATE_ALWAYS,"no dibujar dos viñetas por cuadro")
		if not visited.has(p):
			visited.append(p)
			if previous:
				check(prepared and prepared.get_ref()==stage and not stage.preparing,"reutilizar el plano preparado")
				prepared = null
				check(previous.get_ref()==null,"liberar el plano anterior")
			previous = weakref(stage)
			check(GameState.in_prologue and GameState.phase==GameState.PHASE_MENU,"preparación detenida")
			check(stage.panel==p and stage.own_world_3d and stage.get_camera_3d()==stage.lens,"cámara privada %d"%p)
			sampled = false
			probe = 0
			if p in [1,4]:
				opening = stage.street.vehicle.position
				check(stage.street.wheels.size()==4 and stage.street.actors.size()==2,"ocupantes y ruedas")
				_vehicle(stage.street,p==4)
			if p==2:
				check(stage.room.warm.light_energy>1.,"living iluminado")
			if p==5:
				check(not stage.closeup.glow.visible,"linterna apagada")
		if PROBES.has(p) and probe<PROBES[p].size() and comic.elapsed>=PROBES[p][probe]:
			_doors(stage,p,probe)
			probe += 1
		if comic.elapsed<(Passenger.DEPART+3.23 if p==1 else 3.23) or sampled:
			continue
		sampled = true
		if p in [1,4] and stage.street.wheels.size()==4:
			var spin: Basis = stage.street.wheels[0].basis
			check(not spin.is_equal_approx(wheel_start),"giro de las ruedas")
			for tire in stage.street.wheels:
				check(tire.basis.is_equal_approx(spin),"los dos lados giran en el mismo sentido")
		match p:
			0:
				check(stage.actors.size()==4,"despedida")
			1:
				check(stage.street.vehicle.position.z<opening.z and stage.dog!=null,"el auto se aleja")
			2:
				check(stage.room.warm.light_energy==0. and stage.dog.basis.y.y<.75,"apagón y patas delanteras levantadas")
			3:
				var props = stage.closeup.poses
				check(props.size()==2 and not props[0].mobile and props[1].phone.glow.light_energy>0.,"auricular y celular")
			4:
				check(stage.street.vehicle.position.z>opening.z and absf(stage.street.vehicle.position.z)<.001,"el furgón frena")
				for i in 2:
					var actor = stage.street.actors[i]
					check(actor.scene_file_path.ends_with("ladron_novato_%d.glb"%(i+1)),"novato original")
					check(not actor.find_child("Vestuario_Head",true,false) and not actor.find_child("Vestuario_UpperChest",true,false),"sin gorro ni bufanda superpuestos")
			5:
				check(stage.closeup.glow.visible and stage.closeup.planner.book.is_inside_tree(),"linterna y cuaderno")
	check(visited==[0,1,2,3,4,5],"seis planos en orden")
	check(sampled_actions==PROBES[1].size()+PROBES[4].size(),"recorrido de las cuatro puertas")
	check(contacts.size()==8,"dos agarres de cada ocupante")
	for handle in contacts:
		check(contacts[handle]<.004,"contacto %s a %.4f m"%[handle,contacts[handle]])
	check(previous!=null and previous.get_ref()==null and hud._comic==null,"liberar el prólogo")
	check(not GameState.in_prologue and starts==1 and GameState.phase==GameState.PHASE_PREP,"paso único a la preparación")
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(not get_viewport().disable_3d, "al salir del cómic se dibuja la casa")
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)
