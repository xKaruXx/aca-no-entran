extends InteractableBase
## El mismo descanso funciona en ambos sentidos. Cada actor conserva su destino.
const RISE := .16
const RUN := .26
var destination: Vector3
var title: String
var chute := false
var lid: Node3D
var _close: Tween
var exits := {}
var floor_id := 0
var _trips := {}


func connect_floor(origin: int, target: int, arrival: Vector3) -> void:
	floor_id = origin
	exits[target] = arrival
	var first := floor_id+1 if exits.has(floor_id+1) else floor_id-1
	destination = exits[first]
	title = ("↑ " if first>floor_id else "↓ ")+str(GameState.plan.floorNames[str(first)])
	if not is_in_group("stairs"): add_to_group("stairs")


func has_lower_exit() -> bool:
	return exits.size()==2


func start_trip(actor: CharacterBody3D, down: bool) -> void:
	var end: Vector3 = exits[floor_id-1] if down and has_lower_exit() else destination
	_trips[actor] = {"start":actor.global_position,"yaw":actor.visual_root.rotation.y,"end":end,"crossed":false}


func update_use(actor: BaseCharacter, progress: float) -> void:
	advance_trip(actor,progress)


func advance_trip(actor: CharacterBody3D, progress: float) -> void:
	if chute:
		if lid:
			if _close: _close.kill()
			lid.rotation.x = -1.75*smoothstep(.05,.79,progress)
		return
	if not _trips.has(actor): start_trip(actor,false)
	var trip: Dictionary = _trips[actor]
	var up: bool = trip.end.x > global_position.x
	var foot := global_position
	var approach := smoothstep(0.,.32,progress)
	actor.visual_root.rotation.y = lerp_angle(trip.yaw,PI,approach)
	actor.velocity = Vector3.ZERO
	if progress < .32:
		actor.global_position = trip.start.lerp(foot,approach)
		return
	var t := (progress-.32)/.68
	# Un solo tramo por planta. Hall y sótano muestran la subida,
	# planta alta y altillo la bajada. Al volver se recorre al revés.
	var in_origin := up == (floor_id <= 0)
	if not in_origin:
		trip.crossed = true
		foot = trip.end + Vector3.BACK*.55
		actor.visual_root.rotation.y = 0.
		t = 1.-t
	var step := clampf(t*8.-.84,0.,7.)
	var level := floorf(step)+smoothstep(.06,.94,fmod(step,1.))
	var direction := 1. if up == in_origin else -1.
	actor.global_position = foot+Vector3(0,direction*RISE*level,.39+RUN*(step-.5))
	if t < .105:
		actor.global_position = foot+Vector3.BACK*lerpf(0. if in_origin else -.55,.26,t/.105)
	if actor is TiimoDog:
		return
	# El origen de la malla está a 13 cm del centro de la primera huella.
	# Una suela queda plantada mientras la otra pasa sobre la contrahuella.
	var k := floori(step)
	var f := step-k
	var force := smoothstep(.07,.16,t)
	var gait := {"weight":force,"step":step}
	var tread := Vector3(0,direction*RISE,RUN)
	var base := foot+Vector3(0,.012,.26)
	for side in ["Left","Right"]:
		var planted: bool = (side=="Left")==bool(k%2)
		var pad := base+tread*k
		if not planted:
			var takeoff := base+tread*maxi(0,k-1)
			var landing := base+tread*mini(7,k+1)
			pad = takeoff.lerp(landing,smoothstep(.08,.92,f))
			var peak := maxf(takeoff.y,landing.y)+.068
			pad.y = lerpf(takeoff.y,peak,smoothstep(0.,.42,f))
			pad.y = lerpf(pad.y,landing.y,smoothstep(.58,1.,f))
		gait[side] = pad+actor.visual_root.global_basis.x*(.102 if side=="Right" else -.102)
	trip.gait = gait


func end_dog_trip(dog: TiimoDog, complete: bool) -> void:
	if _trips.has(dog):
		var trip: Dictionary = _trips[dog]
		dog.global_position = trip.end if complete or trip.crossed else trip.start
		_trips.erase(dog)
		dog.velocity = Vector3.ZERO
	if chute and lid:
		_close = create_tween()
		_close.tween_property(lid,"rotation:x",0.,.28)


func foot_targets(actor: BaseCharacter) -> Dictionary:
	return _trips.get(actor,{}).get("gait",{})


func _release_trip(actor: BaseCharacter) -> void:
	# El modificador usa la misma referencia hasta el final del cuadro.
	# No dejar un pie apuntando a la planta que acaba de abandonar.
	foot_targets(actor).clear()
	_trips.erase(actor)


func cancel_use(actor: BaseCharacter) -> void:
	if _trips.has(actor):
		var trip: Dictionary = _trips[actor]
		actor.global_position = trip.end if trip.crossed else trip.start
		actor.velocity = Vector3.ZERO
		_release_trip(actor)
	if lid:
		_close = create_tween()
		_close.tween_property(lid,"rotation:x",0.,.32).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func can_interact(actor: BaseCharacter) -> bool:
	if chute and actor.character_id != InputRouter.CHAR_CONSTANTINO:
		return false
	if not chute and not _trips.has(actor) and actor.global_position.z > global_position.z+.26:
		return false
	return not (actor.is_hidden or actor.is_captured or actor.is_being_carried or actor.is_carrying_chair)


func get_prompt_text(_actor: BaseCharacter) -> String:
	if has_lower_exit():
		return tr("STAIRS_BOTH")
	return "[E] " + title


func get_busy_label() -> String:
	return "PROMPT_BUSY_ACTION" if chute else "STAIRS_TRAVEL"


func get_use_seconds(_actor: BaseCharacter) -> float:
	return .55 if chute else 1.48


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor):
		return false
	var trip: Dictionary = _trips.get(actor,{})
	var start: Vector3 = trip.get("start",actor.global_position)
	var arrival: Vector3 = trip.get("end",destination)
	_release_trip(actor)
	actor.global_position = arrival
	actor.velocity = Vector3.ZERO
	# Por el conducto sólo pasa Constantino. Tiimo puede llegar más tarde por la escalera.
	if chute:
		return true
	var follow := InputRouter.coop_mode == InputRouter.MODE_1P and InputRouter.partner_mode == InputRouter.PARTNER_FOLLOW
	if InputRouter.coop_mode == InputRouter.MODE_1P and actor.character_id != InputRouter.active_character_id:
		# El acompañante llega solo: ni arrastra a Tiimo ni ocupa el lugar
		# del jugador si lo está esperando justo al pie de la escalera.
		for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
			if twin != actor and twin.global_position.distance_to(arrival) < .62:
				actor.global_position.x += .62 if twin.global_position.x <= arrival.x else -.62
		return true
	if follow:
		for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
			if twin == actor or absf(twin.global_position.x-start.x) >= 32:
				continue
			if twin.is_busy or twin.is_captured or twin.is_being_carried or twin.hide_motion or twin.is_paralyzed:
				continue
			if twin.is_carrying_chair:
				# Al seguir también necesita ambas manos libres. Dejar la misma
				# silla recuperable en el piso de origen antes de cambiar de planta.
				twin._drop_chair()
			twin.global_position = arrival + Vector3.RIGHT * 0.62
			twin.velocity = Vector3.ZERO
	var dog = get_tree().get_first_node_in_group("tiimo")
	if dog and dog.may_enter(arrival) and InputRouter.tiimo_owner.is_empty() and dog.global_position.distance_to(start) < 3.0 and GameState.tiimo_bond_level > 0:
		dog.global_position = arrival + Vector3.LEFT * 0.55
		dog._has_move_target = false
		dog._pending_bark_on_arrival = false
		dog._replan = 0.
	return true
