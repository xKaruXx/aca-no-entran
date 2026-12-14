extends Node
## Ambos gemelos pueden accionar los mandos a oscuras desde la cara frontal.
var errors := 0
var checks := 0
var noises: Array[Vector3] = []
var owners: Array[String] = []


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",message)
		errors += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	GameState.unlocked_act = 6
	InputRouter.set_coop_mode("2p_local")
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	GameState.act = 6
	EventBus.start_game_requested.emit()
	await frames(6)
	EventBus.power_restored_changed.emit(false)
	EventBus.decoy_noise_emitted.connect(func(p: Vector3,_r: float,owner: String):
		noises.append(p)
		owners.append(owner))
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	var count := 0
	var variants := {}
	for toy in get_tree().get_nodes_in_group("clockwork"):
		var actor := m if count%2==0 else c
		var other := c if actor==m else m
		var id := str(toy.get_path())
		count += 1
		variants[toy.device] = true
		actor.global_position = toy.to_global(Vector3(-.13,0,.85))
		other.global_position = toy.to_global(Vector3(.7,0,.89))
		actor._set_flashlight_enabled(false)
		await frames(3)
		check(actor._find_nearest_interactable()==toy,"acercarse al mando "+id)
		check(toy.can_interact(other),"el segundo también puede usarlo "+id)
		noises.clear()
		actor._handle_interact_action()
		await frames(33)
		check(not toy.can_interact(other) and toy.dial.rotation.z<-.28,"mano y reserva "+id)
		actor.cancel_timed_action()
		await frames(24)
		check(absf(toy.dial.rotation.z)<.01 and toy.can_interact(other) and noises.is_empty(),"interrumpir sin ruido "+id)
		actor._handle_interact_action()
		await frames(66)
		check(toy._timer>2. and not toy.can_interact(other) and noises.is_empty(),"retardo "+id)
		check(absf(toy.to_local(actor.global_position).x)<.31,"actor centrado "+id)
		toy._process(toy._timer+.01)
		check(noises.size()==1 and noises[0].distance_to(toy.global_position)<.61,"sonido frente al aparato "+id)
		check(not owners.is_empty() and owners.back()==actor.character_id,"crédito al que dio cuerda "+id)
		check(toy._sound.stream and toy._sound.stream.get_length()>1.6,"muestra generada "+id)
		toy._process(.18)
		toy._process(toy.DURATION)
		check(noises.size()==1 and not toy.can_interact(other),"sin duplicar "+id)
		toy._process(toy.REST)
		check(toy.can_interact(other),"recuperar "+id)
	check(count==18 and variants.size()==9,"18 aparatos y 9 tipos")
	EventBus.return_to_menu_requested.emit()
	await frames(5)
	check(get_tree().get_nodes_in_group("clockwork").is_empty(),"sin objetos extra en tutorial")
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(errors)
