extends Node
## Godot --headless --fixed-fps 60 --path game res://scenes/tests/lookout_check.tscn
## El aviso se mide en el esqueleto final. Se monta una alarma de nivel 2
## en el patio y se comprueban la mirada, el índice y el control de P2.
const CENTER := Vector3(3.5,0,20)
var maxi: BaseCharacter
var tino: BaseCharacter
var checks := 0
var errors := 0
var shoulder: Vector3
var fingertip: Vector3
var knuckle: Vector3
var jump := 0.
var previous_tick := -1


func check(ok: bool,what: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",InputRouter.coop_mode," ",what)
		errors += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func record() -> void:
	var sk := tino._skeleton
	var prev := fingertip
	shoulder = sk.to_global(sk.get_bone_global_pose(sk.find_bone("LeftUpperArm")).origin)
	knuckle = sk.to_global(sk.get_bone_global_pose(sk.find_bone("LeftIndexProximal")).origin)
	fingertip = sk.to_global(sk.get_bone_global_pose(sk.find_bone("LeftIndexDistal")).origin)
	var tick := Engine.get_physics_frames()
	if previous_tick>=0 and maxi._watch and maxi._watch._signal<.2:
		jump = maxf(jump,prev.distance_to(fingertip)/float(max(1,tick-previous_tick)))
	previous_tick = tick


func _ready() -> void:
	await frames(1)
	GameState.progress_file = ""
	GameState.unlocked_act = 3
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.get_node("WaveDirector").set_process(false)
	main.get_node("Tiimo").set_physics_process(false)
	maxi = main.get_node("Characters/Maximo")
	tino = main.get_node("Characters/Constantino")
	tino._skeleton.skeleton_updated.connect(record)
	for mode in [InputRouter.MODE_1P,InputRouter.MODE_2P_LOCAL]:
		GameState.act = 3
		InputRouter.set_coop_mode(mode)
		EventBus.start_game_requested.emit()
		InputRouter.set_partner_mode(InputRouter.PARTNER_STAY)
		InputRouter.set_active_character("maximo")
		GameState.set_phase(GameState.PHASE_SIEGE)
		EventBus.power_restored_changed.emit(true)
		await frames(8)
		await warning(mode==InputRouter.MODE_1P)
		EventBus.return_to_menu_requested.emit()
		await frames(4)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(errors)


func warning(solo: bool) -> void:
	maxi.global_position = CENTER+Vector3.LEFT*1.32
	tino.global_position = CENTER
	tino.visual_root.rotation.y = 0.
	tino._set_flashlight_enabled(true)
	maxi.pocket_items.clear()
	maxi.add_pocket_item("alarma",1)
	maxi.selected_trap_id = "alarma"
	await frames(18)
	jump = 0.
	Input.action_press("interact")
	await frames(2)
	Input.action_release("interact")
	await frames(12)
	check(maxi._watch and maxi._watch.guarding,"Tino vigila durante el montaje")
	if not maxi._watch:
		return
	var pose := tino._retarget_animator.overlay
	check(fingertip.y>shoulder.y+.07 and pose.head_yaw>.055,"levanta la mano y mira alrededor")
	var thief: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	add_child(thief)
	thief.set_physics_process(false)
	thief.state = ThiefNovato.State.PATROL
	thief.global_position = CENTER+Vector3(-1.15,0,-2.0)
	await frames(24)
	check(maxi._watch.alerted_by=="constantino" and not maxi.tunnel_vision(),"el aviso corta el hiperfoco")
	check(tino._face.weights[0]>.5 and maxi._face.weights[0]>.33,"el susto se refleja en los dos rostros")
	check(maxi._retarget_animator.overlay.contacts.size()==2,"Máximo conserva la alarma en ambas manos")
	check(pose.contacts.has("Left") and pose.contacts.Left.grip=="point" and not pose.contacts.has("Right"),"el índice de la mano libre marca el peligro")
	check(tino.is_flashlight_on and tino._hand_flashlight.visible,"la linterna sigue en la derecha")
	check(tino.global_position.distance_to(CENTER)<.03 and absf(tino.visual_root.rotation.y)<.02,"no cambia de posición ni de orientación")
	var aim := shoulder.direction_to(thief.global_position+Vector3.UP*1.25)
	var reach := aim.dot(shoulder.direction_to(fingertip))
	var finger := aim.dot(knuckle.direction_to(fingertip))
	print(InputRouter.coop_mode," dirección brazo ",reach," dedo ",finger," desplazamiento máximo ",jump)
	check(reach>.85 and finger>.68 and pose.head_yaw>.14,"brazo, dedo y mirada se orientan al ladrón")
	check(jump<.118,"mano continua entre vigilancia y aviso")
	if solo:
		check(InputRouter.partner_mode==InputRouter.PARTNER_STAY,"respeta la orden de esperar")
	else:
		Input.action_press("p2_move_right")
		await frames(10)
		Input.action_release("p2_move_right")
		check(tino.global_position.distance_to(CENTER)>.15 and pose.contacts.is_empty(),"P2 puede salir corriendo sin quedar enganchado al aviso")
	maxi.cancel_timed_action()
	await frames(4)
	check(pose.contacts.is_empty() and maxi.get_pocket_count("alarma")==1,"cancelar libera el brazo y conserva el material")
	thief.queue_free()
