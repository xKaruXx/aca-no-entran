extends RefCounted
## El control remoto conserva la reserva hasta que la mano del hermano
## toma el estuche. Soltar a Tiimo antes de ese contacto la devuelve.
const Pouch := preload("res://scripts/characters/tiimo_pouch.gd")
const GIVE_SECONDS := 1.10
const TABLE_REACH := .39
const TWIN_REACH := .60
enum Step { EMPTY, TO_TABLE, PICK_UP, CARRY, TO_TWIN, GIVE, FINISH }

var dog: TiimoDog
var step := Step.EMPTY
var pouch: Pouch
var receiver: BaseCharacter
var _remote: InteractiveBattery
var _time := 0.
var _pickup := 0.
var _delivery := 0.


func carrying() -> bool:
	return step == Step.CARRY


func working() -> bool:
	return step != Step.EMPTY and step != Step.CARRY


func collecting() -> bool:
	return step in [Step.TO_TABLE,Step.PICK_UP]


func progress() -> float:
	return _pickup if collecting() else _delivery


func reach() -> float:
	return smoothstep(.025,.38,_pickup) * (1.-smoothstep(.45,.90,_pickup))


func jaw() -> float:
	return smoothstep(.12,.36,_pickup) * (1.-smoothstep(.32,.57,_delivery))


func pose(dt: float) -> void:
	if pouch and is_instance_valid(_remote):
		pouch.pose(dog,dt,_pickup,_delivery,_remote.get_parent_node_3d().global_position,receiver)


func _available() -> bool:
	return dog.play.active() and not GameState.is_notebook_open and not GameState.tutorial_active \
		and GameState.phase in [GameState.PHASE_PREP,GameState.PHASE_SIEGE] \
		and not dog.play._carrying and not dog.play._stairs and dog._grip_left<=0. \
		and dog.play._chase<=0. and dog.play._lift_time<=0. and dog.play._sniff_time<=2. \
		and not InputRouter.is_qte_input_reserved(InputRouter.tiimo_owner)


func _needs_charge() -> bool:
	for twin: BaseCharacter in dog.get_tree().get_nodes_in_group("twins"):
		if twin.battery_level<=twin._battery_low_threshold:
			return true
	return false


func source() -> InteractiveBattery:
	if step!=Step.EMPTY or not _available() or not _needs_charge():
		return null
	if not is_instance_valid(_remote) or _remote.is_queued_for_deletion():
		_remote = null
		for item in dog.get_tree().get_nodes_in_group("interactables"):
			if item is InteractiveBattery and not item.is_queued_for_deletion():
				_remote = item
				break
	return _remote if _remote and _remote.has_charge() else null


func _table_edge() -> Vector3:
	# El control está junto al borde local +Z. Hay que bordear la tapa
	# incluso cuando Tiimo llega en diagonal desde el sillón.
	return _remote.global_position + _remote.global_basis.z.normalized() * TABLE_REACH


func _table_in_reach() -> bool:
	var at := _remote.global_position
	var from := dog.global_position
	if from.distance_to(at)>_remote.interact_radius:
		return false
	# El control está sobre la mesa ratona. Comprobar tanto el camino de
	# las patas hasta el borde como el recorrido del hocico sobre la tapa.
	var edge := _table_edge()
	return dog.play._open_ray(from,edge) and dog.play._open_ray(from,at,.51)


func _closest() -> BaseCharacter:
	var best: BaseCharacter
	for twin: BaseCharacter in dog.get_tree().get_nodes_in_group("twins"):
		if not twin.can_receive_cell(dog,pouch):
			continue
		if not best or dog.global_position.distance_squared_to(twin.global_position)<dog.global_position.distance_squared_to(best.global_position):
			best = twin
	return best


func hint() -> String:
	if working() or not _available() or dog.play.nearby_link():
		return ""
	if step==Step.CARRY:
		return "DOG_CELL_GIVE" if _closest() else "DOG_CELL_BRING"
	if not dog.play.radio_in_reach() and source() and _table_in_reach():
		return "DOG_CELL_TAKE"
	return ""


func use() -> bool:
	if step==Step.CARRY:
		if not _available():
			return true
		receiver = _closest()
		if not receiver:
			dog.play._say("DOG_CELL_BRING")
			return true
		step = Step.TO_TWIN
	elif step==Step.EMPTY and source() and _table_in_reach() and _remote.reserve_for(dog):
		step = Step.TO_TABLE
	else:
		return false
	dog.velocity.x = 0.
	dog.velocity.z = 0.
	_time = 0.
	return true


func _stop_delivery() -> void:
	if is_instance_valid(receiver) and receiver.is_receiving_cell(pouch):
		receiver.cancel_timed_action()
	receiver = null
	_delivery = 0.
	step = Step.CARRY


func cancel() -> void:
	if step==Step.EMPTY:
		return
	if step!=Step.FINISH and is_instance_valid(_remote):
		_remote.release_for(dog)
	_stop_delivery()
	if is_instance_valid(pouch):
		pouch.queue_free()
	pouch = null
	_pickup = 0.
	step = Step.EMPTY


func validate() -> void:
	if step in [Step.EMPTY,Step.FINISH]:
		return
	if not is_instance_valid(_remote) or _remote.is_queued_for_deletion() or not _remote.is_reserved_for(dog) \
			or GameState.phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE] or not _needs_charge():
		cancel()


func steer(dt: float) -> Vector3:
	_time += dt
	if collecting() and not _table_in_reach():
		cancel()
	elif step in [Step.TO_TWIN,Step.GIVE] and (not is_instance_valid(receiver) or not receiver.can_receive_cell(dog,pouch)):
		_stop_delivery()
	elif step in [Step.TO_TABLE,Step.TO_TWIN]:
		return _approach(dt)
	elif step==Step.PICK_UP:
		_pickup = minf(1.,_time/_remote.get_use_seconds(null))
		if _pickup>=1.:
			step = Step.CARRY
	elif step in [Step.GIVE,Step.FINISH]:
		_delivery = minf(1.,_time/GIVE_SECONDS)
		if step==Step.GIVE:
			if not receiver.is_receiving_cell(pouch):
				_stop_delivery()
			elif _delivery>=.90:
				if _remote.deliver_to(dog,receiver):
					step = Step.FINISH
				else:
					cancel()
		if _delivery>=1.:
			cancel()
	return Vector3.ZERO


func _approach(dt: float) -> Vector3:
	var collecting := step==Step.TO_TABLE
	var at := _remote.global_position if collecting else receiver.global_position
	var offset := (at-dog.global_position).slide(Vector3.UP)
	var front := offset.normalized() if not offset.is_zero_approx() else -dog.visual_root.global_basis.z
	var step_to := front * (offset.length() - TWIN_REACH)
	if collecting:
		step_to = (_table_edge() - dog.global_position).slide(Vector3.UP)
		front = step_to.normalized() if step_to.length() > .04 else -_remote.global_basis.z.normalized()
	var aim := atan2(-front.x,-front.z)
	dog.visual_root.rotation.y = rotate_toward(dog.visual_root.rotation.y,aim,dt*12.)
	if _time>1.15:
		if collecting:
			cancel()
		else:
			_stop_delivery()
	elif -dog.visual_root.global_basis.z.dot(front)>.985:
		if step_to.length()>.025:
			return (step_to*10.).limit_length(1.8 if step_to.dot(front)<0. else 2.7)
		_time = 0.
		if collecting:
			step = Step.PICK_UP
			pouch = Pouch.new()
			dog.add_child(pouch)
		elif receiver.receive_cell(dog,pouch,GIVE_SECONDS):
			step = Step.GIVE
		else:
			_stop_delivery()
	return Vector3.ZERO
