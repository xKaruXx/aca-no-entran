extends Node
## Conexión de Gemelos. Una pista y un segundo encargo opcional por defensa.
## La pista y la muestra viajan por separado del inventario y del cuaderno de pausa.
enum Step { IDLE, DRAWING, SEARCH, RETURN, DONE, HANDOFF }
const ORDERS := {2:"alarma", 3:"harina", 4:"bloques", 5:"red", 6:"detergente"}
const EXTRA := {2:"bolitas", 3:"detergente", 4:"pilas", 5:"alarma", 6:"bloques"}
const Lift := preload("res://scripts/world/team_lift.gd")
const DRAW_TIME := 1.65
const REACH := 2.25
var step := Step.IDLE
var material := ""
var sample := ""
var seconds := 0.
var message := ""
var message_time := 0.
var earned := 0
var maxi: BaseCharacter
var tino: BaseCharacter
var together := false
var nearby: InteractiveContainer
var delivered := 0
var _missed := false
var lift: Lift
var lift_actor: BaseCharacter
var lift_ready := false
var _paper_view: SubViewport
var _drawing: MeshInstance3D
var handoff := preload("res://scripts/world/twin_handoff.gd").new()


func _ready() -> void:
	add_to_group("twin_request")
	add_child(handoff)
	handoff.finished.connect(_finish_handoff)
	EventBus.phase_changed.connect(_phase)


func _phase(phase: String) -> void:
	if phase != GameState.PHASE_SIEGE:
		_reset()


func _reset(new_round := true) -> void:
	if step==Step.HANDOFF:
		handoff.cancel_use(tino)
	if step == Step.DRAWING and is_instance_valid(maxi) and maxi._channel_type == "materials":
		maxi._cancel_hyperfocus()
	if is_instance_valid(tino) and tino._busy_item is InteractiveContainer and tino._busy_item._sample_owner == tino:
		tino.cancel_timed_action()
	step = Step.IDLE
	if new_round:
		delivered = 0
		_missed = false
		material = ORDERS.get(GameState.act, "")
	seconds = 0.
	sample = ""
	message_time = 0.
	earned = 0
	together = false
	nearby = null
	lift = null
	lift_actor = null
	lift_ready = false
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		if twin.character_id == InputRouter.CHAR_MAXIMO:
			maxi = twin
		else:
			tino = twin


func enabled() -> bool:
	return not material.is_empty() and GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE] and not GameState.is_notebook_open and not GameState.tutorial_active and is_instance_valid(maxi) and is_instance_valid(tino)


func _free(actor: BaseCharacter) -> bool:
	return not (actor.is_hidden or actor.is_captured or actor.is_being_carried or actor.is_paralyzed or actor.is_carrying_chair or actor.is_busy or actor.hide_motion or actor.jump.flight or actor.jump.windup > 0. or actor.is_hyperfocused and actor._channel_type != "materials")


func _can_share() -> bool:
	if not _free(maxi) or not _free(tino) or maxi.global_position.distance_to(tino.global_position) > REACH:
		return false
	var eye := Vector3.UP*1.12
	var ray := PhysicsRayQueryParameters3D.create(maxi.global_position+eye,tino.global_position+eye,1,[maxi.get_rid(),tino.get_rid()])
	var space := maxi.get_world_3d().direct_space_state
	if not space.intersect_ray(ray).is_empty():
		return false
	if step==Step.RETURN:
		# Pueden verse por encima de una mesa sin poder pasar la lata.
		ray.from = maxi.global_position+Vector3.UP*.68
		ray.to = tino.global_position+Vector3.UP*.68
		return space.intersect_ray(ray).is_empty()
	return true


func _other(actor: BaseCharacter) -> BaseCharacter:
	return tino if actor==maxi else maxi


func _lift_for(actor: BaseCharacter) -> Lift:
	if not actor.is_controlled:
		return null
	for shelf: Lift in get_tree().get_nodes_in_group("team_lifts"):
		if shelf.in_reach(actor):
			return shelf
	return null


func _update_lift() -> void:
	lift = null
	lift_actor = null
	lift_ready = false
	for shelf: Lift in get_tree().get_nodes_in_group("team_lifts"):
		if shelf.caller:
			lift = shelf
			lift_actor = _other(shelf.caller) if InputRouter.coop_mode==InputRouter.MODE_2P_LOCAL else shelf.caller
			lift_ready = shelf.in_reach(lift_actor)
			return
	for actor in [maxi,tino]:
		lift = _lift_for(actor)
		if lift:
			lift_actor = actor
			return


func _extra_material() -> String:
	# Sólo pedir muestras realmente disponibles en esta planta de la casa.
	var supplies := {}
	for item in get_tree().get_nodes_in_group("interactables"):
		if item is InteractiveContainer:
			supplies[item.reward_trap_id] = true
	for id in [EXTRA[GameState.act],"bolitas","detergente"]:
		if supplies.has(id) and id!=material:
			return id
	return ""


func can_repeat() -> bool:
	return step==Step.DONE and delivered==1 and message_time<=0.


func _container() -> InteractiveContainer:
	var nearest: InteractiveContainer
	var best := INF
	var eye := Vector3.UP*1.1
	for item in get_tree().get_nodes_in_group("interactables"):
		if not item is InteractiveContainer or not item.can_sample(tino):
			continue
		var d := tino.global_position.distance_to(item.global_position)
		if d > item.interact_radius or d >= best:
			continue
		# El origen de algunos tiradores queda unos centímetros dentro
		# del frente del propio mueble. Apuntá al borde que da al jugador.
		var front: Vector3 = item.global_position.move_toward(tino.global_position,minf(.10,d*.5))
		var ray := PhysicsRayQueryParameters3D.create(tino.global_position+eye,front+eye,1,[tino.get_rid()])
		if tino.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			best = d
			nearest = item
	return nearest


func _turn(actor: BaseCharacter, other: BaseCharacter, weight: float) -> void:
	var diff := other.global_position - actor.global_position
	if actor.visual_root and diff.length_squared() > .01:
		actor.visual_root.rotation.y = lerp_angle(actor.visual_root.rotation.y,atan2(-diff.x,-diff.z),weight)


func _prepare_page() -> void:
	if not maxi._notebook_prop or DisplayServer.get_name() == "headless":
		return
	if not is_instance_valid(_drawing):
		_paper_view = SubViewport.new()
		_paper_view.disable_3d = true
		_paper_view.transparent_bg = true
		_paper_view.size = Vector2i(216,216)
		_paper_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		maxi._notebook_prop.add_child(_paper_view)
		var page := preload("res://scripts/ui/twin_doodle.gd").new()
		page.scale = Vector2(3.,3.)
		page.position = Vector2(6,7)
		_paper_view.add_child(page)
		var paper := StandardMaterial3D.new()
		paper.albedo_texture = _paper_view.get_texture()
		paper.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		paper.roughness = .95
		var surface := PlaneMesh.new()
		surface.size = Vector2(.13,.125)
		_drawing = MeshInstance3D.new()
		_drawing.mesh = surface
		_drawing.position.y = .019
		# El lado superior de la hoja queda hacia Tino al levantarla.
		_drawing.rotation.y = PI
		_drawing.material_override = paper
		maxi._notebook_prop.add_child(_drawing)
	_drawing.visible = true
	_paper_view.get_child(0).render(material,1.)
	_paper_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _physics_process(delta: float) -> void:
	if is_instance_valid(_drawing):
		_drawing.visible = step == Step.DRAWING and maxi._channel_timer < .85
	if not enabled():
		return
	var previous := message_time
	message_time = maxf(0.,message_time-delta)
	if message=="TWINS_MISS" and previous>2.1 and message_time<=2.1 and step==Step.SEARCH and _free(tino):
		tino._face.say(tr("TWINS_MISS").get_slice(" / ",1),1.14)
		tino._smile_time = 1.12
	if step in [Step.IDLE,Step.DONE]:
		_update_lift()
	together = _can_share() if step != Step.SEARCH else false
	nearby = _container() if step == Step.SEARCH and _free(tino) else null
	if step == Step.DRAWING:
		if not together or maxi._channel_type != "materials":
			if maxi._channel_type == "materials":
				maxi._cancel_hyperfocus()
			step = Step.IDLE
			_say("TWINS_STAY")
		else:
			_turn(maxi,tino,minf(1.,delta*9.))
			# En solitario el compañero mira el cuaderno. Una persona con
			# el mando de Tino conserva su dirección y su haz de luz.
			if not tino.is_controlled and InputRouter.tiimo_owner.is_empty() and tino.velocity.length()<.2:
				_turn(tino,maxi,minf(1.,delta*8.))
	elif step == Step.SEARCH or step == Step.RETURN:
		seconds = maxf(0.,seconds-delta)
		if seconds <= 0.:
			_missed = true
			_spend_bonus(false)
			_reset(false)
			_say("TWINS_LATE")


func handle(actor: BaseCharacter) -> bool:
	if not enabled() or not _free(actor):
		return false
	if step in [Step.IDLE,Step.DONE]:
		var shelf := _lift_for(actor)
		# Una sola invitación para la dupla, incluso si ambos pulsan a la vez
		# en ambientes distintos. La primera reserva se libera al alejarse.
		if is_instance_valid(lift) and lift.caller and lift!=shelf:
			return false
		if shelf:
			shelf.invite(actor,_other(actor))
			_update_lift()
			return true
	if (step == Step.IDLE or can_repeat()) and actor == maxi and _can_share():
		if can_repeat():
			var extra := _extra_material()
			if extra.is_empty():
				return false
			material = extra
			earned = 0
		step = Step.DRAWING
		message_time = 0.
		_prepare_page()
		maxi._start_hyperfocus("materials", DRAW_TIME, null)
		return true
	if actor != tino:
		return false
	if step == Step.SEARCH:
		var box := _container()
		if box == null:
			return false
		if tino.begin_timed_action(box.get_use_seconds(tino),tino._busy_clip_for(box),"TWINS_CHECK",func():
			if step == Step.SEARCH and is_instance_valid(box) and box.can_sample(tino):
				sample = box.reward_trap_id
				step = Step.RETURN
				message_time = 0.):
			box.begin_sample(tino)
			tino._busy_item = box
			return true
	elif step == Step.RETURN and _can_share():
		if handoff.start(tino,maxi,sample,sample==material):
			step = Step.HANDOFF
			return true
	return false


func _finish_handoff(completed: bool) -> void:
	if step!=Step.HANDOFF:
		return
	if not completed:
		step = Step.RETURN
		return
	var correct := sample == material
	sample = ""
	if delivered==0:
		_spend_bonus(correct)
	if correct:
		if not _missed:
			GameState.album.connection(delivered)
		_missed = false
		step = Step.DONE
		maxi._smile_time = .76
		tino._smile_time = 1.05
		delivered += 1
		maxi.spare_parts += 2 if delivered==1 else 1
		EventBus.inventory_changed.emit(maxi.character_id)
		_say("TWINS_EXTRA" if delivered>1 else ("TWINS_WIN" if earned > 0 else "TWINS_PARTS"))
	else:
		_missed = true
		step = Step.SEARCH
		maxi._face.say(tr("TWINS_MISS").get_slice(" / ",0),1.03)
		_say("TWINS_MISS")


func finish_drawing() -> void:
	if step != Step.DRAWING or not enabled() or not _can_share():
		return
	step = Step.SEARCH
	seconds = 40. + GameState.act*5.
	if InputRouter.coop_mode == InputRouter.MODE_1P:
		InputRouter.set_active_character(InputRouter.CHAR_CONSTANTINO)


func _spend_bonus(correct: bool) -> void:
	var bit := 1 << (GameState.act-1)
	if GameState.used_drawing_bonuses & bit:
		return
	GameState.used_drawing_bonuses |= bit
	if correct:
		earned = GameState.add_exp("conexion_de_gemelos")
		var half := floori(earned*.5)
		GameState.twin_exp.maximo += half
		GameState.twin_exp.constantino += earned-half
	else:
		GameState.save_campaign()


func _say(key: String) -> void:
	message = key
	message_time = 3.4
