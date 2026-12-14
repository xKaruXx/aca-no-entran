extends Node
## Ejecución automática de las seis escenas. Los botones se cubren en house_check y pads_check.
var starts := 0
var checks := 0
var errors := 0
var previous: WeakRef
var visited := []
var opening := Vector3.ZERO


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		print("FAIL ",label)
		errors += 1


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
	var sampled := false
	for frame in 2600:
		await get_tree().process_frame
		if not is_instance_valid(comic):
			break
		var p: int = comic.panel
		var stage = comic.stage
		if not visited.has(p):
			visited.append(p)
			if previous:
				check(previous.get_ref()==null,"liberar el plano anterior")
			previous = weakref(stage)
			check(GameState.in_prologue and GameState.phase==GameState.PHASE_MENU,"preparación detenida")
			check(stage.panel==p and stage.own_world_3d and stage.get_camera_3d()==stage.lens,"cámara privada %d"%p)
			sampled = false
			if p in [1,4]:
				opening = stage.street.vehicle.position
				check(stage.street.wheels.size()==4 and stage.street.actors.size()==2,"ocupantes y ruedas")
			if p==2:
				check(stage.room.warm.light_energy>1.,"living iluminado")
			if p==5:
				check(not stage.closeup.glow.visible,"linterna apagada")
		if comic.elapsed<3.23 or sampled:
			continue
		sampled = true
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
	check(previous!=null and previous.get_ref()==null and hud._comic==null,"liberar el prólogo")
	check(not GameState.in_prologue and starts==1 and GameState.phase==GameState.PHASE_PREP,"paso único a la preparación")
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)
