extends RefCounted
## Piloto de prueba. Lee la escena para elegir un destino y manda exclusivamente
## movimientos y botones. La simulación conserva su física y sus temporizadores.
var main: Node
var w
var twins: Array[BaseCharacter]
var solo: bool
var queued := {}
var cooldown := [0.,0.]
var steps := [0,0]
var waited := [0.,0.]
var think := 0.
var switch_at := 0.
var clock := 0.
var qte := {}
var stride := [Vector3.ZERO,Vector3.ZERO]
var stuck := [0.,0.]
var supply := [null,null]
var search_until := [0.,0.]
var blacklist := {}
var target := [null,null]
var alarm: InteractiveEntry
var alarm_until := 0.
var cover := OS.get_environment("ANE_POLICY")=="cover"
var relay := false
var _relay_gate: InteractiveEntry
var _relay_player := -1
var _relay_until := 0.
var _rustle_until := {}
var _release_rt := [0.,0.]
var try_bucket := OS.get_environment("ANE_POLICY")=="bucket"
var try_shadow := OS.get_environment("ANE_SHADOW")=="1"
var try_rc := OS.get_environment("ANE_RC")=="1"
var try_hose := OS.get_environment("ANE_HOSE")=="1"
var last_drop := [0.,0.]


func setup(scene: Node, actors: Array[BaseCharacter], one: bool) -> void:
	main = scene
	w = main.get_node("WaveDirector")
	twins = actors
	solo = one
	relay = not solo and OS.get_environment("ANE_POLICY")=="relay"
	if relay:
		EventBus.entry_warning.connect(_relay_warning)
		EventBus.loot_rustle.connect(_relay_rustle)
	EventBus.escape_qte_updated.connect(_escape)
	EventBus.approach_heard.connect(_heard)
	EventBus.trap_placed.connect(func(_id,_at,who): last_drop[int(who=="constantino")] = clock)


func _heard(place: String) -> void:
	if GameState.phase!=GameState.PHASE_SIEGE or GameState.act==1:
		return
	for i in GameState.plan.entries.size():
		if GameState.plan.entries[i].name==place and w.house.gateways.has(i):
			alarm = w.house.gateways[i]
			alarm_until = clock+11.


func _escape(id: String, active: bool, cursor: float, low: float, high: float, _time: float) -> void:
	if active:
		qte[id] = absf(cursor-(low+high)*.5)<(high-low)*.31
	else:
		qte.erase(id)


func reset() -> void:
	release()
	clock = 0.
	switch_at = 0.
	think = 0.
	qte.clear()
	blacklist.clear()
	alarm = null
	_relay_gate = null
	_rustle_until.clear()
	last_drop = [0.,0.]
	for p in 2:
		steps[p] = 0
		waited[p] = 0.
		stuck[p] = 0.
		supply[p] = null
		cooldown[p] = 0.
		target[p] = null


func release() -> void:
	for p in 2:
		if _release_rt[p]>0.:
			_trigger(p,false)
	for press in queued.values():
		var event: InputEventJoypadButton = press.duplicate()
		event.pressed = false
		Input.parse_input_event(event)
	queued.clear()
	_move(0,Vector3.ZERO)
	if not solo:
		_move(1,Vector3.ZERO)
	Input.flush_buffered_events()


func _tap(p: int, code: JoyButton) -> void:
	if queued.has(p):
		return
	var e := InputEventJoypadButton.new()
	e.device = InputRouter.pad_for(twins[p].character_id)
	e.button_index = code
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	queued[p] = e
	cooldown[p] = clock+.26


func _move(p: int, direction: Vector3) -> void:
	var camera := main.get_viewport().get_camera_3d()
	if not camera:
		return
	var back := (camera.global_basis.z*Vector3(1,0,1)).normalized()
	for axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var e := InputEventJoypadMotion.new()
		e.device = InputRouter.pad_for(twins[p].character_id)
		e.axis = axis
		e.axis_value = direction.dot(camera.global_basis.x if axis==JOY_AXIS_LEFT_X else back)
		Input.parse_input_event(e)
	Input.flush_buffered_events()


func _trigger(p: int, pressed: bool) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = InputRouter.pad_for(twins[p].character_id)
	e.axis = JOY_AXIS_TRIGGER_RIGHT
	e.axis_value = 1. if pressed else 0.
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	_release_rt[p] = clock+.10 if pressed else 0.


func tick(delta: float) -> void:
	clock += delta
	for p in 2:
		if _release_rt[p]>0. and clock>=_release_rt[p]:
			_trigger(p,false)
	for p in queued.keys():
		if cooldown[p]-clock<.18:
			var event: InputEventJoypadButton = queued[p].duplicate()
			event.pressed = false
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			queued.erase(p)
	for p in 2:
		if qte.get(twins[p].character_id,false) and cooldown[p]<clock:
			_tap(p,JOY_BUTTON_A)
	if think>clock:
		return
	think = clock+.10
	for p in 2:
		var actor := twins[p]
		if solo and InputRouter.active_character_id!=actor.character_id:
			continue
		if qte.has(actor.character_id) or (solo and not qte.is_empty()):
			_move(p,Vector3.ZERO)
			continue
		if try_rc and p==1 and actor._busy_item and actor._busy_item.is_in_group("rc_station") and actor._busy_item.driving():
			_drive_rc(actor._busy_item.car)
			continue
		if actor.is_busy or actor.is_paralyzed or actor.is_being_carried or actor.is_captured or actor.is_hyperfocused:
			_move(p,Vector3.ZERO)
			continue
		if actor.is_hidden:
			_move(p,Vector3.ZERO)
			if cooldown[p]<clock:
				_tap(p,JOY_BUTTON_A)
			continue
		if actor.global_position.distance_to(stride[p])>.15:
			stuck[p] = 0.
			stride[p] = actor.global_position
		else:
			stuck[p] += .1
		if cooldown[p]>clock:
			_move(p,Vector3.ZERO)
			continue
		if twins[1-p].is_captured:
			if actor._find_captured_sibling_in_range():
				_move(p,Vector3.ZERO)
				_tap(p,JOY_BUTTON_A)
			else:
				_walk(p,twins[1-p].global_position)
		elif GameState.phase==GameState.PHASE_PREP:
			_prepare(p)
		elif GameState.phase==GameState.PHASE_SIEGE:
			_defend(p)
		elif GameState.phase==GameState.PHASE_CLEANUP:
			_tidy(p)
		if solo:
			break


func _clear_path(actor: BaseCharacter, at: Vector3) -> bool:
	var eye := Vector3.UP*1.1
	var ray := PhysicsRayQueryParameters3D.create(actor.global_position+eye, at+eye,1,[actor.get_rid()])
	return actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _walk(p: int, at: Vector3, radius := .22) -> bool:
	var actor := twins[p]
	var pos := actor.global_position
	var house = w.house
	var f: int = house.floor_number(pos)
	var dest: int = house.floor_number(at)
	if dest!=f and house.stairways.has(f):
		var link = house.stairways[f]
		if actor._find_nearest_interactable()==link:
			_move(p,Vector3.ZERO)
			_tap(p,JOY_BUTTON_X if dest<f and link.has_lower_exit() else JOY_BUTTON_A)
			return false
		at = link.global_position+Vector3.FORWARD*.47
		radius = .16
	var offset := (at-pos)*Vector3(1,0,1)
	var dist := offset.length()
	var blocked := relay and dist<=maxf(1.15,radius) and not _clear_path(actor,at)
	if dist<radius and not blocked:
		_move(p,Vector3.ZERO)
		return true
	if dist>1.15 or blocked:
		var route: PackedVector3Array = house.path(pos,at)
		for step in route:
			if pos.distance_to(step)>.62:
				offset = (step-pos)*Vector3(1,0,1)
				break
	var dir := offset.normalized()
	if stuck[p]>.8:
		dir = dir.rotated(Vector3.UP,1.35 if int(clock)%2==0 else -1.35)
		if stuck[p]>1.28:
			stuck[p] = 0.
	_move(p,dir*clampf(dist*1.75,.34,1.))
	return false


func _switch(p: int) -> void:
	_move(p,Vector3.ZERO)
	_tap(p,JOY_BUTTON_LEFT_SHOULDER)
	switch_at = clock+1.6


func _prepare_hose(p: int) -> bool:
	var hose := main.get_tree().get_first_node_in_group("soap_hose")
	if not hose or hose.stage >= hose.Stage.ARMED:
		return false
	var actor := twins[p]
	var needs_manual := not GameState.knows_bucket_control
	# Con dos mandos Tino adelanta el recorrido hacia la galería mientras
	# Maxi estudia el manual. En solitario LB lo releva tras la lectura.
	if solo and p != (0 if needs_manual else 1):
		_switch(p)
		return true
	var item: InteractableBase
	var reading := p == 0 and needs_manual
	if reading:
		item = main.get_tree().get_first_node_in_group("workshop_manual")
	else:
		item = hose.tap if p == 0 else hose.nozzle
	if not item:
		return false
	# Tras fijar la lanza el compañero en Seguir debe abrir la canilla solo.
	var at: Vector3 = item.to_global(Vector3.BACK*.48) if reading else item.use_stance()
	if _walk(p,at,.29) and actor._find_nearest_interactable() == item:
		if reading or item.get_use_seconds(actor)>0.:
			_tap(p,JOY_BUTTON_A)
	return true


func _prepare_shadow(p: int) -> bool:
	var shadow := main.get_tree().get_first_node_in_group("father_shadow")
	if not shadow or not shadow.next_post():
		return false
	var post: InteractableBase = shadow.rack if p==0 else shadow.mic
	if post != shadow.next_post() and solo:
		_switch(p)
		return true
	if _walk(p,post.use_stance(),.23) and post==shadow.next_post() and twins[p]._find_nearest_interactable()==post:
		_tap(p,JOY_BUTTON_A)
	return true


func _prepare_rc(p: int) -> bool:
	var radio := main.get_tree().get_first_node_in_group("rc_station")
	if not radio or (radio.armed and p==0 and not solo):
		return false
	if solo and radio.armed!=(p==1):
		_switch(p)
		return true
	if p==0 and twins[p].battery_level<radio.COST:
		return false
	if _walk(p,radio.use_stance(),.24) and twins[p]._find_nearest_interactable()==radio:
		if p==0 or (radio.armed and w._prep_remaining<4.):
			_tap(p,JOY_BUTTON_A)
	return true


func _drive_rc(car: CharacterBody3D) -> void:
	var at := car.global_position
	var goal := Vector3(-1.,0.,-1.85)
	var nearest := 22.
	var thief: ThiefNovato
	for enemy in main.get_tree().get_nodes_in_group("enemies"):
		if enemy is ThiefNovato and enemy.can_rc_foam() and at.distance_to(enemy.global_position)<nearest:
			nearest = at.distance_to(enemy.global_position)
			thief = enemy
			goal = enemy.global_position
	var delta := (goal-at).slide(Vector3.UP)
	var clear: bool = thief!=null and nearest<3.25 and car._ray(at+Vector3.UP*.46,car._face_at(thief)).is_empty()
	if clear and (-car.global_basis.z).dot(delta.normalized())>.91 and car.spray_cd<=0. and cooldown[1]<clock:
		_tap(1,JOY_BUTTON_A)
	elif thief and car.horn_cd<=0. and nearest<7. and cooldown[1]<clock:
		_tap(1,JOY_BUTTON_Y)
	if not clear:
		for point in w.house.path(at,goal):
			if at.distance_to(point)>.72:
				delta = (point-at).slide(Vector3.UP)
				break
	var drive := .38 if clear else 1.
	if not thief and at.distance_to(goal)<.7:
		drive = 0.
	_move(1,delta.normalized()*drive)
	if (car.shots==0 and car.spray_cd<1.9 or twins[0].is_captured) and cooldown[1]<clock:
		_tap(1,JOY_BUTTON_B)


func _prepare(p: int) -> void:
	var actor := twins[p]
	if try_rc and GameState.act>=5 and w._prep_remaining<29. and _prepare_rc(p):
		return
	if try_shadow and GameState.act==6 and w._prep_remaining > 20. and _prepare_shadow(p):
		return
	if try_hose and GameState.act == 3 and w._prep_remaining > 28. and _prepare_hose(p):
		return
	# Proteger el frente y preparar un segundo obstáculo en la ruta del botín.
	var spots := [Vector3(-4.45,0,-3.53),Vector3(-2.83,0,-2.44)] if p==0 else [Vector3(2.49,0,-3.34),Vector3(2.3,0,-1.98)]
	if steps[p]<2 and not actor.pocket_items.is_empty():
		var stop: Vector3 = spots[steps[p]]
		waited[p] += .10
		if _walk(p,stop,.28):
			if not actor._find_nearest_interactable():
				_tap(p,JOY_BUTTON_A)
				steps[p] += 1
				waited[p] = 0.
			elif waited[p]>4.:
				steps[p] += 1
				waited[p] = 0.
		elif waited[p]>9.:
			steps[p] += 1
			waited[p] = 0.
		return
	steps[p] = 2
	# Recorrido alternativo reproducible. Se llega desde el comedor, sin
	# cambiar las rutas elegidas por los ladrones ni su tiempo de entrada.
	if try_bucket and p == 0 and GameState.act >= 2 and w._prep_remaining > 27.:
		var bucket := main.get_tree().get_first_node_in_group("bucket_controls")
		if bucket and bucket.stage == bucket.Stage.REST:
			if actor._find_nearest_interactable() == bucket:
				_move(p,Vector3.ZERO)
				_tap(p,JOY_BUTTON_A)
			else:
				_walk(p,bucket.use_stance(),.25)
			return
	if GameState.act>1 and w._prep_remaining>18. and actor.pocket_items.size()<2 and _restock(p,9.):
		return
	if solo and steps[1-p]<2 and not twins[1-p].pocket_items.is_empty() and clock>switch_at:
		_switch(p)
		return
	var waiting := _walk(p,Vector3(-1.26,0,-2.18) if p==0 else Vector3(1.68,0,-2.44),.49)
	if relay and waiting and actor._flashlight_requested!=(w._prep_remaining<=6.) and _release_rt[p]==0.:
		_trigger(p,true)
		cooldown[p] = clock+.4


func _restock(p: int, radius: float) -> bool:
	var actor := twins[p]
	if actor.get_free_pocket_slots()<=0:
		return false
	var box: InteractiveContainer = supply[p]
	if is_instance_valid(box) and (box.is_searched or clock>search_until[p]):
		blacklist[box] = true
		box = null
		supply[p] = null
	if not box:
		for item in main.get_tree().get_nodes_in_group("interactables"):
			if not item is InteractiveContainer or item.is_searched or item==supply[1-p] or blacklist.has(item):
				continue
			if not GameState.knows_trap(item.reward_trap_id):
				continue
			var d := actor.global_position.distance_to(item.global_position)
			if d<radius:
				radius = d
				box = item
		supply[p] = box
		search_until[p] = clock+5.
	if not box:
		return false
	if actor._find_nearest_interactable()==box:
		_move(p,Vector3.ZERO)
		_tap(p,JOY_BUTTON_A)
	else:
		var dest := box.to_global(Vector3.BACK*.9) if box.slider or box.drawer else box.global_position
		_walk(p,dest,.35)
	return true


func _relay_rustle(index: int, seconds: float) -> void:
	if w.house.gateways.has(index):
		_rustle_until[w.house.gateways[index]] = clock+seconds


func _relay_warning(index: int, seconds: float) -> void:
	# Repartir una sola vez al oír el aviso, sin cambiar de hermano al
	# repetirse la señal de llegada o mientras uno cruza la escalera.
	if seconds<=0. or not w.house.gateways.has(index):
		return
	var gate: InteractiveEntry = w.house.gateways[index]
	var floor_id: int = w.house.floor_number(gate.global_position)
	if floor_id==0:
		return
	_relay_gate = gate
	_relay_until = clock+seconds+7.
	var least := INF
	for p in 2:
		var actor := twins[p]
		var pos := actor.global_position
		var here: int = w.house.floor_number(pos)
		var route := pos.distance_to(gate.global_position)
		if here!=floor_id:
			route = pos.distance_to(w.house.stairways[here].global_position)+5.*absi(floor_id-here)
		if actor.is_captured or actor.is_being_carried or actor.is_paralyzed:
			route += 25.
		var attending: ThiefNovato = target[p] as ThiefNovato if is_instance_valid(target[p]) else null
		if attending and (attending._packing() or attending._has_loot):
			route += 12.
		if route<least:
			least = route
			_relay_player = p
	print("%6.2f RELAY %s entrada %d"%[clock,twins[_relay_player].character_id,index])


func _defend(p: int) -> void:
	var actor := twins[p]
	var pos := actor.global_position
	var best: ThiefNovato
	var nearest := INF
	var score := INF
	var advance := relay and _relay_player==p and clock<_relay_until and is_instance_valid(_relay_gate)
	if relay and p==1 and (actor._ability1_cd<=0. or actor._can_finish_lure) and actor._find_nearest_tauntable_thief(6.65):
		_move(p,Vector3.ZERO)
		_tap(p,JOY_BUTTON_Y)
		return
	for t: ThiefNovato in main.get_tree().get_nodes_in_group("enemies"):
		if t.is_fleeing() or t.is_queued_for_deletion():
			continue
		var distance := pos.distance_to(t.global_position)
		if not relay and t.can_be_taunted() and p==1 and distance<6.65 and actor._ability1_cd<=0.:
			_move(p,Vector3.ZERO)
			_tap(p,JOY_BUTTON_Y)
			return
		var cost := distance
		if distance>32.:
			cost = 12.+absf(w.house.floor_number(pos)-w.house.floor_number(t.global_position))*6.
		if not solo and target[1-p]==t and distance>3.:
			cost += 11.
		if t._has_loot:
			cost -= 6.
		if relay:
			var packing := t._packing() and clock<float(_rustle_until.get(t._assigned_entry,0.))
			if packing or t._has_loot:
				cost -= 15.
			if advance and t._assigned_entry==_relay_gate:
				cost -= 28.
			elif advance and not ((packing or t._has_loot) and distance<6.):
				continue
		if cost<score:
			best = t
			nearest = distance
			score = cost
	# Estrategia alternativa para dos mandos. Ante el aviso en otro piso
	# Constantino se adelanta si Máximo ya está atendiendo a ese ladrón.
	if cover and not solo and p==1 and is_instance_valid(alarm) and clock<alarm_until and best!=null and target[0]==best and not best._has_loot:
		var dest := alarm.get_inside_position()
		if w.house.floor_number(dest)!=w.house.floor_number(best.global_position):
			target[p] = null
			_walk(p,dest,1.85)
			return
	target[p] = best
	if best==null:
		if advance:
			_walk(p,_relay_gate.get_inside_position(),1.85)
			return
		if is_instance_valid(alarm) and clock<alarm_until:
			_walk(p,alarm.get_inside_position(),2.)
			return
		if actor.pocket_items.is_empty() and _restock(p,6.):
			return
		_move(p,Vector3.ZERO)
		return
	var close := nearest<2.28 and best.can_trigger_trap()
	var reserve := GameState.act>1 and best.enemy_id!="chorro_novato" and not best._has_loot and best.current_moral>25.
	if relay:
		if best._packing():
			reserve = false
			if p==1 and actor._ability1_cd<=0. and nearest<actor._base_chamuyo_radius and best.can_follow_decoy():
				_move(p,Vector3.ZERO)
				_tap(p,JOY_BUTTON_Y)
				return
		if nearest<2.28 and not _clear_path(actor,best.global_position):
			_walk(p,best.global_position,1.65)
			return
	if close and not reserve and actor._ability2_cd<=0. and (p==0 or actor.fart_charges>0) and not best.can_be_taunted():
		_move(p,Vector3.ZERO)
		_tap(p,JOY_BUTTON_RIGHT_SHOULDER)
		return
	if solo and clock>switch_at and nearest<4.4 and not twins[1-p].is_busy:
		var partner := twins[1-p]
		var d := partner.global_position.distance_to(best.global_position)
		if (p==0 and best.can_be_taunted() and d<6.6 and partner._ability1_cd<=0.) or (not reserve and d<3.8 and partner._ability2_cd<=0. and (p==1 or partner.fart_charges>0)):
			_switch(p)
			return
	if nearest<2.2 and clock-last_drop[p]>3. and actor.pocket_items.size()>0 and best.can_trigger_trap() and not actor._find_nearest_interactable() and (best._has_loot or best._packing() or best.current_moral<52.):
		_move(p,Vector3.ZERO)
		_tap(p,JOY_BUTTON_A)
		return
	if nearest<2.15 and (reserve or actor._ability2_cd>1.) and not best._has_loot and not best._packing():
		var away := pos-best.global_position
		away.y = 0.
		if stuck[p]>.8:
			_walk(p,pos+away.normalized().rotated(Vector3.UP,PI*.6))
		else:
			_move(p,away.normalized().rotated(Vector3.UP,.42))
		return
	var goal := best.global_position
	if best.state==ThiefNovato.State.BREACHING and is_instance_valid(best._assigned_entry):
		goal = best._assigned_entry.get_inside_position()
	_walk(p,goal,1.65)


func _tidy(p: int) -> void:
	var actor := twins[p]
	if actor._find_nearest_interactable() is InteractiveCleanupMess:
		_move(p,Vector3.ZERO)
		_tap(p,JOY_BUTTON_A)
		return
	var score := INF
	var best: Node3D
	for mess: InteractiveCleanupMess in main.get_tree().get_nodes_in_group("cleanup_mess"):
		if not mess.can_interact(actor):
			continue
		var d := actor.global_position.distance_to(mess.global_position)
		if mess==target[1-p] and not solo:
			d += 7.
		if d<score:
			score = d
			best = mess
	target[p] = best
	if best:
		_walk(p,best.global_position,.22)
	else:
		_move(p,Vector3.ZERO)
