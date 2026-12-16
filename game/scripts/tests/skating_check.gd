extends Node
## godot --headless --path game --fixed-fps 60 res://scenes/tests/skating_check.tscn
const AT := Vector3(2,0,20)
const State := ThiefNovato.State
var checks := 0
var errors := 0
var medals := 0
var hits := 0
var thieves: Array[ThiefNovato] = []
var director
var dog: TiimoDog


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",message)


func frames(count := 4) -> void:
	for i in count:
		await get_tree().physics_frame


func clear_floor() -> void:
	for i in thieves.size():
		var thief := thieves[i]
		thief.global_position = AT+Vector3.BACK*3.+Vector3.RIGHT*i
		thief.state = State.PATROL
		thief.current_moral = 180.
		thief._clear_toy()
		thief.taunt_window_remaining = 0.


func soap(at: Vector3, who := "constantino", recycled := false) -> TrapBase:
	check(director.place_pocket_trap("detergente",at,who,recycled),"colocar detergente")
	var trap := director._traps_container.get_child(-1) as TrapBase
	trap.notice_chance = 0.
	return trap


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	InputRouter.joypad_deadzone = 2.
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	director = main.get_node("WaveDirector")
	director.set_process(false)
	dog = main.get_node("Tiimo")
	dog.set_physics_process(false)
	GameState.act = 5
	GameState.unlocked_act = 5
	EventBus.start_game_requested.emit()
	await frames(8)
	GameState.set_phase(GameState.PHASE_SIEGE)
	GameState.album.restore({})
	GameState.album.unlocked.connect(func(id: String):
		if id=="skating": medals+=1)
	EventBus.trap_triggered.connect(func(id: String,_amount: float,_key: String,_at: Vector3):
		if id=="detergente": hits+=1)
	for i in 4:
		var thief: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
		director._enemies_container.add_child(thief)
		thief.set_physics_process(false)
		thieves.append(thief)
	clear_floor()
	await first_act()
	clear_floor()
	await dry_floor()
	clear_floor()
	await detergent()
	clear_floor()
	await upgraded()
	clear_floor()
	await territory()
	main.queue_free()
	await frames(6)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(int(errors!=0))


func first_act() -> void:
	GameState.act = 1
	var trap := soap(Vector3(-1.,0.,-2.))
	var foam: Node3D = trap._scatter
	thieves[0].global_position = trap.global_position
	thieves[1].global_position = trap.global_position+Vector3.RIGHT*.25
	await frames(82)
	check(hits==2 and not is_instance_valid(foam) and not medals,"acto 1 conserva las dos cargas y el secado normal")
	GameState.act = 5


func dry_floor() -> void:
	var trap := soap(AT)
	var foam: Node3D = trap._scatter
	var other := soap(AT+Vector3.RIGHT*3.)
	thieves[0].global_position = AT
	thieves[1].global_position = other.global_position
	await frames(109)
	check(trap._charges_left==1 and other._charges_left==1,"el mismo pie no agota las cargas al terminar la recarga")
	thieves[2].global_position = AT+Vector3.RIGHT*.2
	await frames()
	check(foam.drying and not medals,"no mezcla tres caídas de dos charcos")
	other.queue_free()
	var remaining: float = foam.trail.left
	GameState.set_notebook_open(true)
	await frames(30)
	check(foam.trail.left==remaining,"la pausa no seca el charco")
	GameState.set_notebook_open(false)
	var before := foam.scale.x
	await frames(75)
	check(foam.scale.x<before and foam.scale.x>0.,"la huella se encoge con el tiempo")
	await frames(ceili(remaining*60.))
	thieves[3].global_position = AT
	await frames()
	check(not is_instance_valid(foam) and thieves[3].state==State.PATROL and not medals,"la tercera llegada fuera de plazo no cuenta")


func detergent() -> void:
	var trap := soap(AT)
	var foam: Node3D = trap._scatter
	var baseline := hits
	thieves[0].global_position = AT
	thieves[1].global_position = AT+Vector3.LEFT*.3
	await frames()
	check(foam.trail.count()==2 and hits==baseline+2 and not medals,"dos cargas normales, todavía sin logro")
	thieves[0].state = State.PATROL
	var wall := StaticBody3D.new()
	var blocker := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(.06,1.9,2.)
	blocker.shape = shape
	wall.add_child(blocker)
	add_child(wall)
	wall.global_position = AT+Vector3(.34,.95,0)
	await frames(2)
	check(thieves[0].state==State.PATROL and not medals,"el primer ladrón no suma dos veces")
	var third := thieves[2]
	third.global_position = AT+Vector3.RIGHT*.72
	await frames()
	check(not medals and third.state==State.PATROL,"una pared corta la película de agua")
	third.state = State.BREACHING
	wall.queue_free()
	await frames()
	check(not medals,"no cuenta durante el ingreso")
	third.state = State.PATROL
	third.sketch_damage_mult = 1.5
	var xp := GameState.session_exp
	await frames()
	check(GameState.album.has("skating") and medals==1,"tres modelos iguales de tres ladrones distintos sirven")
	check(third.state==State.TRAPPED_SLIP and third._state_timer<1. and third.current_moral==180.,"último patinazo breve sin daño")
	check(hits==baseline+2 and xp==GameState.session_exp and third.taunt_window_remaining==0. and third.sketch_damage_mult==1.5,"sin otro premio ni gastar un retrato")
	thieves[3].global_position = AT
	await frames(80)
	check(not is_instance_valid(foam) and thieves[3].state==State.PATROL and medals==1,"el cuarto no vuelve a patinar")


func upgraded() -> void:
	ProgressionManager.restore_notebook({"maximo":{"branches":{"a":1}}},6000,5)
	var extra := soap(AT,"maximo")
	var foam: Node3D = extra._scatter
	check(extra._charges_left==3,"la mejora de Máximo conserva la tercera carga real")
	for i in 3:
		thieves[i].global_position = AT+Vector3.RIGHT*.12*i
	await frames()
	check(foam.trail.count()==3 and medals==1,"otra jugada no duplica el logro de la campaña")
	check(thieves[2].current_moral<180. and thieves[2]._state_timer>2.,"el tercer golpe mejorado mantiene daño y duración")
	clear_floor()
	var rebuilt := soap(AT,"maximo",true)
	var trace: Node3D = rebuilt._scatter
	thieves[0].global_position = AT
	await frames(82)
	check(not is_instance_valid(trace),"una trampa reciclada no regala una segunda carga")


func territory() -> void:
	GameState.album.restore({})
	GameState.tiimo_bond_level = 2
	InputRouter.toggle_tiimo("maximo")
	dog.global_position = AT
	dog.velocity = Vector3.ZERO
	dog.set_physics_process(true)
	Input.action_press("cycle_trap")
	await frames(2)
	Input.action_release("cycle_trap")
	await frames(54)
	check(dog.play._slick!=null,"marcar territorio en piso libre")
	if not dog.play._slick:
		return
	var spot := dog.play._slick.global_position
	for i in 3:
		thieves[i].global_position = spot+Vector3.FORWARD*.08
		await frames()
		check(thieves[i].state==State.TRAPPED_SLIP,"resbalón de Tiimo %d"%(i+1))
		check(GameState.album.has("skating")==bool(i==2),"el logro llega en la tercera pisada")
	check(medals==2 and not dog.play._slick,"una vez por campaña, sin una cuarta pisada")
	check(thieves[0].current_moral==171. and thieves[1].current_moral==180. and thieves[2].current_moral==180.,"sólo el primer seguidor recibe el daño de la marca")
