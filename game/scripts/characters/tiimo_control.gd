extends Node
## El jugador presta su puesto a Tiimo. El perro sigue siendo el mismo cuerpo,
## con la misma colisión, esqueleto y vínculos que durante la guardia.
const Link := preload("res://scripts/world/floor_link.gd")
const Skating := preload("res://scripts/traps/skating.gd")
const State := ThiefNovato.State
const SNIFF_RANGE := 8.5
var dog: TiimoDog
var sniff := 0.
var sit := 0.
var paw := 0.
var nose_cd := 0.
var grip_cd := 0.
var mark_cd := 0.
var _sniff_time := 0.
var _lift_time := 0.
var _innocent := 0.
var _chase := 0.
var _scent: Array[MeshInstance3D] = []
var _trace: Node3D
var _slick: Node3D
var _trail: Skating
var _film := false
var _radio: Node3D
var _carrying := false
var _blink := 0.
var _stairs: Link
var _travel := 0.
var _night: OmniLight3D
var courier := preload("res://scripts/characters/tiimo_courier.gd").new()


func bind(actor: TiimoDog) -> void:
	dog = actor
	courier.dog = dog
	InputRouter.tiimo_control_changed.connect(_control)
	_night = OmniLight3D.new()
	_night.light_color = Color("#adc2ea")
	_night.omni_range = 2.4
	_night.position.y = .78
	_night.light_energy = .21
	_night.visible = false
	dog.add_child(_night)


func active() -> bool:
	return not InputRouter.tiimo_owner.is_empty()


func cell_source() -> InteractiveBattery:
	return courier.source()


func cell_hint() -> String:
	return courier.hint()


func _control(owner: String) -> void:
	courier.cancel()
	dog._pending_bark_on_arrival = false
	dog._has_move_target = false
	dog._caller = null
	dog._replan = 0.
	dog._listening = 0.
	dog._attention = 0.
	dog._stairs_time = 0.
	dog._path.clear()
	_chase = 0.
	if owner.is_empty():
		if is_instance_valid(_stairs):
			_stairs.end_dog_trip(dog,false)
		_stairs = null
		dog._watch_post = dog.global_position
		dog._watch_left = 12.
		_night.hide()
		_lift_time = 0.
		_sniff_time = 0.
		_clear_scent()
	else:
		dog._forget_scent()


func reset() -> void:
	courier.cancel()
	_clear_scent()
	for prop in [_slick,_radio]:
		if is_instance_valid(prop):
			prop.queue_free()
	_slick = null
	_radio = null
	_carrying = false
	_trail = null
	_sniff_time = 0.
	_lift_time = 0.
	_innocent = 0.
	_chase = 0.
	sniff = 0.
	paw = 0.
	sit = 0.
	nose_cd = 0.
	grip_cd = 0.
	mark_cd = 0.


func tick(dt: float) -> void:
	courier.validate()
	nose_cd = maxf(0.,nose_cd-dt)
	grip_cd = maxf(0.,grip_cd-dt)
	mark_cd = maxf(0.,mark_cd-dt)
	_innocent = maxf(0.,_innocent-dt)
	_night.visible = active() and not GameState.power_on
	if _sniff_time > 0.:
		var prev := _sniff_time
		_sniff_time = maxf(0.,prev-dt)
		if prev > 2. and _sniff_time <= 2.:
			_follow_scent()
		if _sniff_time <= 0.:
			_clear_scent()
		elif _trace and int(prev*4.) != int(_sniff_time*4.):
			_footprints()
	sniff = move_toward(sniff,float(_sniff_time>1.55),dt*5.)
	if _lift_time > 0.:
		var before := _lift_time
		_lift_time = maxf(0.,before-dt)
		if before > .4 and _lift_time <= .4:
			_leave_mark()
	paw = move_toward(paw,float(_lift_time>.21),dt*5.)
	var sitting := active() and not courier.working() and not _stairs and dog._grip_left<=0. and _lift_time<=0. and InputRouter.is_sneaking_input("tiimo") and InputRouter.get_move_vector("tiimo").length_squared()<.02
	sit = move_toward(sit,float(sitting),dt*3.6)
	if _innocent>0. and sit>.94 and not _lit():
		_innocent = 0.
		GameState.add_raw_exp(10,"DOG_INNOCENT")
		_say("DOG_INNOCENT")
	if _slick:
		_tick_slick(dt)
	if _radio:
		_blink = maxf(0.,_blink-dt)
		if _carrying:
			var nose := dog.visual_root.global_position+Vector3.UP*.46-dog.visual_root.global_basis.z*.44
			_radio.global_transform = Transform3D(dog.visual_root.global_basis.orthonormalized(),nose)
			_radio.rotate_object_local(Vector3.FORWARD,PI*.5)
		_radio.get_node("LED").visible = _blink<=0. or fmod(_blink,.2)<.1


func steer(dt: float) -> Vector3:
	var twin := dog._find_twin(InputRouter.tiimo_owner)
	if not twin:
		InputRouter.release_tiimo()
		return Vector3.ZERO
	if courier.working():
		return courier.steer(dt)
	var move := twin._project_input_to_camera_xz(InputRouter.get_move_vector("tiimo"))
	if not InputRouter.is_qte_input_reserved(InputRouter.tiimo_owner) and _lift_time<=0. and _chase<=0.:
		if InputRouter.is_interact_just_pressed("tiimo"):
			use()
			return Vector3.ZERO
		elif InputRouter.is_ability_1_just_pressed("tiimo") and dog._bark_cd<=0.:
			dog._emit_bark(dog._command_bark_radius)
		elif InputRouter.is_flashlight_just_pressed("tiimo") and nose_cd<=0.:
			_sniff_time = 2.37
			Sfx.play_at("sniff",dog.global_position,-14.,1.,6.)
			nose_cd = 7.
		elif GameState.phase == GameState.PHASE_SIEGE:
			if InputRouter.is_cycle_trap_just_pressed("tiimo") and mark_cd<=0.:
				_lift_time = .88
				mark_cd = 14.
			elif InputRouter.is_ability_2_just_pressed("tiimo") and grip_cd<=0.:
				_chase = .4
				grip_cd = 1.3
	if _lift_time>0. or _sniff_time>2.:
		return Vector3.ZERO
	if _chase>0.:
		_chase = maxf(0.,_chase-dt)
		var target := _nearest(2.15)
		if target:
			var diff := (target.global_position-dog.global_position).slide(Vector3.UP)
			if diff.length()>.63:
				return diff.normalized()*5.7
			dog.visual_root.rotation.y = rotate_toward(dog.visual_root.rotation.y,atan2(-diff.x,-diff.z),dt*18.)
			if -dog.visual_root.global_basis.z.dot(diff.normalized()) > .72 and _bite(target):
				_chase = 0.
			return Vector3.ZERO
		if _chase>.38:
			_say("DOG_CLOSER")
	var sneak := InputRouter.is_sneaking_input("tiimo")
	return move*dog._walk_speed*(.43 if sneak else 1.)


func _open_ray(a: Vector3,b: Vector3,height := .28) -> bool:
	var lift := Vector3.UP*height
	var exclude: Array[RID] = [dog.get_rid()]
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		exclude.append(twin.get_rid())
	var query := PhysicsRayQueryParameters3D.create(a+lift,b+lift,1,exclude)
	return dog.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _eligible(thief: ThiefNovato) -> bool:
	return not thief.is_queued_for_deletion() and not thief._crossing and not thief._net and thief.state in [State.ENTERING,State.PATROL,State.INVESTIGATE,State.CHASE]


func _nearest(radius: float) -> ThiefNovato:
	var best: ThiefNovato
	for t: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		var dist := t.global_position.distance_to(dog.global_position)
		if dist < radius and _eligible(t) and _open_ray(dog.global_position,t.global_position):
			best = t
			radius = dist
	return best


func _bite(t: ThiefNovato) -> bool:
	if not _eligible(t) or not dog._within_reach(t):
		return false
	if t._has_loot:
		t.drop_loot()
	if t._packing():
		t._stealing = 0.
	if not t.stumble_over_tiimo(true):
		return false
	courier.cancel()
	dog._marked = t
	dog._start_grip()
	grip_cd = 11.
	_say("DOG_BITE")
	return true


func _lit() -> bool:
	if GameState.power_on:
		return true
	for t: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		var delta := dog.global_position-t.global_position
		if t.torch_lit() and delta.length()<t.sight_distance() and -t.visual_root.global_basis.z.dot(delta.normalized())>cos(t._vision_half_angle_rad) and _open_ray(t.global_position,dog.global_position):
			return true
	return false


func _say(key: String) -> void:
	EventBus.onomatopoeia_requested.emit(key,dog.global_position+Vector3.UP,Color("#9ee8cb"))


func _clear_scent() -> void:
	for copy in _scent:
		if is_instance_valid(copy):
			copy.queue_free()
	_scent.clear()
	if is_instance_valid(_trace):
		_trace.queue_free()
	_trace = null


func _follow_scent() -> void:
	_clear_scent()
	_trace = Node3D.new()
	dog.add_child(_trace)
	_trace.top_level = true
	var mat := _color(Color("#6be6cf43"))
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	for t: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		if t.is_queued_for_deletion() or not t._model_root or dog.global_position.distance_to(t.global_position)>SNIFF_RANGE:
			continue
		for source: MeshInstance3D in t._model_root.find_children("*","MeshInstance3D",true,false):
			if not source.skin or not source.mesh or not source.visible:
				continue
			# Mismo esqueleto y piel. No duplicar al enemigo ni revelar su ruta futura.
			var copy := MeshInstance3D.new()
			copy.mesh = source.mesh
			copy.skin = source.skin
			copy.material_override = mat
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			source.add_child(copy)
			copy.skeleton = copy.get_path_to(t._skeleton)
			_scent.append(copy)
			break
	_footprints()


func _footprints() -> void:
	for t: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		if t.is_queued_for_deletion() or dog.global_position.distance_to(t.global_position)>SNIFF_RANGE:
			continue
		var side := .114 if int(_sniff_time*4.)%2 else -.114
		var p := _oval(_trace,Vector3(.05,.012,.117),Color("#88ffdf97"))
		p.global_position = t.global_position+t.visual_root.global_basis.x*side+Vector3.UP*.025
		p.global_rotation.y = t.visual_root.global_rotation.y
		(p.material_override as StandardMaterial3D).no_depth_test = true


func _color(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	if tint.a<1.:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


func _oval(parent: Node3D,radii: Vector3,tint: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radial_segments = 20
	sphere.rings = 6
	m.mesh = sphere
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.material_override = _color(tint)
	parent.add_child(m)
	m.scale = radii*2.
	return m


func _leave_mark() -> void:
	if is_instance_valid(_slick):
		_slick.queue_free()
	_slick = Node3D.new()
	dog.add_child(_slick)
	_slick.top_level = true
	var t := _nearest(1.09)
	var center := dog.global_position+dog.visual_root.global_basis.x*.36
	if t:
		center = t.global_position
	elif not _open_ray(dog.global_position,center):
		center = dog.global_position
	_slick.global_position = Vector3(center.x,.024,center.z)
	_oval(_slick,Vector3(.53,.009,.38),Color("#bcb35483"))
	for i in 7:
		var angle := i*TAU/7.
		var edge := Vector3(cos(angle)*.44,.003,sin(angle)*.32)
		var dot := _oval(_slick,Vector3(.092,.007,.058),Color("#d4cc7e93"))
		dot.position = edge*(1.43 if i%3==0 else .94)
	_trail = Skating.new()
	_film = false
	if t:
		_slip(t,true)


func _slip(t: ThiefNovato,direct: bool) -> void:
	if t._has_loot:
		t.drop_loot()
	t.apply_trap_hit("detergente",{"moral_damage":18 if direct else 9,"slip_seconds":1.45,"slide_speed":3.4},_slick.global_position)
	_trail.record(t)
	if direct:
		_innocent = 3.
		_say("DOG_SPLASH")
	# Orientar el resbalón si hay una trampa alineada con la carrera.
	var best := 2.65
	var direction := t._slide_velocity.normalized()
	for trap: TrapBase in get_tree().get_nodes_in_group("floor_traps"):
		var diff := trap.global_position-t.global_position
		if trap.is_queued_for_deletion() or diff.length()>best or direction.dot(diff.normalized())<.55:
			continue
		if _open_ray(t.global_position,trap.global_position):
			t._slide_velocity = diff.normalized()*3.4
			best = diff.length()


func _tick_slick(dt: float) -> void:
	if not _trail.tick(dt):
		_clear_slick()
		return
	if _film:
		_slick.scale = Vector3.ONE*_trail.spread()
		if _trail.slide_next(_slick,.53) and _trail.count()>=3:
			_clear_slick()
		return
	_slick.scale = Vector3.ONE*maxf(.001,smoothstep(0.,.6,_trail.left)*smoothstep(0.,.3,Skating.WINDOW-_trail.left))
	for t: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		if _trail.has(t) or not _eligible(t) or t.global_position.distance_to(_slick.global_position)>.59:
			continue
		if Skating.clear_path(_slick,t):
			_slip(t,false)
			_film = _trail.can_linger()
			if not _film:
				_clear_slick()
			break


func _clear_slick() -> void:
	_slick.queue_free()
	_slick = null
	_trail = null


func nearby_link() -> Link:
	for node in get_tree().get_nodes_in_group("interactables"):
		if node is Link and not node.is_queued_for_deletion() and dog.global_position.distance_to(node.global_position)<node.interact_radius:
			return node
	return null


func radio_in_reach() -> bool:
	return has_radio() and _radio.global_position.distance_to(dog.global_position)<1.25 and _open_ray(dog.global_position,_radio.global_position)


func use() -> void:
	var link := nearby_link()
	if link:
		var down := InputRouter.is_sneaking_input("tiimo")
		var end: Vector3 = link.exits[link.floor_id-1] if down and link.has_lower_exit() else link.destination
		if not dog.may_enter(end):
			_say("DOG_BASEMENT")
			return
		_stairs = link
		_travel = 0.
		_stairs.start_trip(dog,down)
		return
	var tino := dog._find_twin("constantino")
	if _carrying:
		_carrying = false
		_radio.global_position = dog.global_position+Vector3.UP*.07
		_radio.global_rotation = Vector3(0,dog.visual_root.global_rotation.y,PI*.5)
		_say("DOG_DROP")
	elif not courier.pouch and radio_in_reach():
		_carrying = true
	elif courier.use():
		return
	elif tino and tino._branch_a>=3 and not tino.is_captured and not tino.is_being_carried and tino.global_position.distance_to(dog.global_position)<1.65 and _open_ray(dog.global_position,tino.global_position):
		if not has_radio():
			_build_radio()
		_carrying = true
		_say("DOG_FETCH")
	else:
		_say("DOG_NEAR_TINO" if tino and tino._branch_a>=3 else "DOG_STAIRS")


func on_stairs(dt: float) -> bool:
	if not is_instance_valid(_stairs):
		return false
	_travel += dt/(.58 if _stairs.chute else 1.13)
	_stairs.advance_trip(dog,minf(1.,_travel))
	dog.velocity = Vector3.ZERO
	if _travel>=1.:
		_stairs.end_dog_trip(dog,true)
		_stairs = null
	dog._update_tiimo_skeleton_anim(dt,dt*2.1)
	return true


func has_radio() -> bool:
	return is_instance_valid(_radio) and not _radio.is_queued_for_deletion()


func transmit() -> Vector3:
	_blink = 1.
	return dog.global_position if _carrying else _radio.global_position


func _build_radio() -> void:
	_radio = Node3D.new()
	dog.add_child(_radio)
	_radio.top_level = true
	_oval(_radio,Vector3(.068,.13,.048),Color("#182132"))
	_oval(_radio,Vector3(.057,.084,.017),Color("#ed9e42")).position.z = .036
	for i in 4:
		_oval(_radio,Vector3(.035,.004,.005),Color("#573131")).position = Vector3(0,i*.015-.04,.053)
	_oval(_radio,Vector3(.009,.09,.01),Color("#273648")).position = Vector3(-.036,.161,0)
	var led := _oval(_radio,Vector3(.019,.013,.009),Color("#87ffdc"))
	led.name = "LED"
	led.position = Vector3(0,.052,.052)
