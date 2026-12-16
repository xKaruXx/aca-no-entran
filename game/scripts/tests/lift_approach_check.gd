extends Node
## Reproduce acercamientos a las dos repisas sin usar mandos ni leer el HUD.
## twin_synergy_check comprueba la trepada completa y la entrega del premio.
const Lift := preload("res://scripts/world/team_lift.gd")
const MIN_CLEARANCE := .32
var errors := 0
var checks := 0


func check(ok: bool, desc: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",desc)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	await frames(1)
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	var pads: Array[int] = []
	InputRouter._pad_source = func(): return pads
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	GameState.act = 4
	GameState.unlocked_act = 4
	EventBus.start_game_requested.emit()
	await frames(12)
	var maxi: BaseCharacter = main.get_node("Characters/Maximo")
	var tino: BaseCharacter = main.get_node("Characters/Constantino")
	var lifts := get_tree().get_nodes_in_group("team_lifts")
	check(lifts.size()==2,"cocina y garaje")
	for shelf: Lift in lifts:
		var side := 1. if shelf.clock else -1.
		for top: BaseCharacter in [maxi,tino]:
			var base := tino if top==maxi else maxi
			top.global_position = shelf.to_global(Vector3(0,0,shelf.interact_radius+.01))
			shelf.invite(top,base)
			check(not shelf.caller and not shelf.climber,"no hay invitación fuera de alcance")
			await approach(shelf,top,base,"intercambio",shelf.to_local(shelf.helper_target()),Vector3(0,0,Lift.START_Z))
			await approach(shelf,top,base,"frontal",Vector3(0,0,.34),Vector3(0,0,shelf.interact_radius-.01))
			await approach(shelf,top,base,"lateral",Vector3(side*1.14,0,.58),Vector3(side*.53,0,.64))
			await approach(shelf,top,base,"diagonal",Vector3(side*1.15,0,.38),Vector3(-side*.35,0,1.52))
			await approach(shelf,top,base,"pared",Vector3(1.1,0,.34),Vector3(-.45,0,.34))
			await approach(shelf,top,base,"pared inversa",Vector3(-1.1,0,.34),Vector3(.45,0,.34))
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(errors)


func approach(shelf: Lift, top: BaseCharacter, base: BaseCharacter, label: String, start_top: Vector3, start_base: Vector3) -> void:
	var scenario := ("cocina " if shelf.clock else "garaje ")+top.character_id+" "+label
	top.global_position = shelf.to_global(start_top)
	base.global_position = shelf.to_global(start_base)
	for twin: BaseCharacter in [top,base]:
		twin.velocity = Vector3.ZERO
		twin.pocket_items.clear()
	await frames(3)
	shelf.invite(top,base)
	shelf.invite(base,top)
	check(shelf.climber==top and shelf.supporter==base,scenario+" se aceptan los roles")
	if shelf.climber!=top:
		shelf.reset_interactable()
		return
	# La cercanía es intencional una vez que se sube a la espalda. Antes
	# del primer paso los dos siguen a la misma altura y deben rodearse.
	var closest := INF
	var progress := 0.
	var previous_top := top.global_position
	var previous_base := base.global_position
	var speed := 0.
	for i in ceili(Engine.physics_ticks_per_second*2.):
		if shelf.climber!=top:
			break
		progress = top.get_busy_progress()
		if progress<.20:
			closest = minf(closest,top.global_position.distance_to(base.global_position))
			var step := maxf(previous_top.distance_to(top.global_position),previous_base.distance_to(base.global_position))
			speed = maxf(speed,step*Engine.physics_ticks_per_second)
			previous_top = top.global_position
			previous_base = base.global_position
		if progress>=.25:
			break
		await get_tree().physics_frame
	print("Llegada ",scenario," separación mínima (mm) ",roundi(closest*1000.)," progreso ",snappedf(progress,.001))
	check(progress>=.25 and top.is_busy and base.is_busy,scenario+" llegan sin cancelar")
	check(is_finite(closest) and closest>=MIN_CLEARANCE,scenario+" sin cruzar cuerpos")
	check(speed<=maxf(top._walk_speed,base._walk_speed)+.03,scenario+" sin saltos de posición")
	if shelf.climber:
		top.cancel_timed_action()
	shelf.reset_interactable()
	await frames(2)
